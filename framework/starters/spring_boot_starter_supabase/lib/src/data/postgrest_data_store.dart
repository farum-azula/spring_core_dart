import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_criteria.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_insert.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_query.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_query_text.dart';
import 'package:spring_boot_starter_supabase/src/http/json_answer.dart';
import 'package:spring_boot_starter_supabase/src/http/supabase_http.dart';
import 'package:spring_boot_starter_supabase/src/supabase_exception.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// One change of a row as Realtime reports it: the columns as they are
/// now (`record`; `null` for a delete) and as they were (`oldRecord`;
/// only the key unless the table's replica identity is full).
typedef PostgrestRowChange = ({
  RowChangeKind kind,
  Map<String, Object?>? record,
  Map<String, Object?>? oldRecord,
});

/// Where the changes of a table come from (Realtime): every change of
/// [table] of [schema] the caller may see.
typedef PostgrestChanges = Stream<PostgrestRowChange> Function({
  required String schema,
  required String table,
});

/// The data store over the project's REST API (PostgREST), named
/// `supabase`: the store of the repositories when `spring.supabase.db.url`
/// is not set.
///
/// Every call is one HTTP request made as the current user
/// (`SupabaseCredentials`), so the database applies its row-level
/// security. What follows from one request per call:
///
/// - **No transactions and no locks** ([capabilities]): a repository with
///   `@Transactional`, `@Lock` or a SQL `@Query` on this store fails when
///   the application starts, with the reason. For work that must be
///   atomic, write a database function and call it with `@Procedure`, or set
///   `spring.supabase.db.url` and use SQL.
/// - **Aggregates with `@MappedCollection` are read, not written**. A read
///   is still one request: the children come embedded in their root
///   through the foreign key of their table
///   (`select=*,lines:order_lines!order_id(*)`), under the name of the
///   property, a list in the order of its key column. One level of
///   children, as on the SQL path. A write of such an aggregate is
///   refused with the reason: a root and its children are written
///   together, in a transaction, which one request per call cannot give.
/// - `@Version` works: an update names the version it read, and no row
///   updated is an `OptimisticLockingFailureException`.
/// - A successful answer that is not rows (a body that is not JSON, no
///   body, JSON of another shape: a page that answered in place of the
///   REST API, a body cut short) is a `DataRetrievalFailureException`,
///   never "no row": a find does not return null for it, nor an update
///   say someone else changed the row.
/// - A derived find that returns a class of the application instead of
///   the entity (a DTO projection, [findProjected]) asks only for what
///   the class takes: its columns, and the children of a collection it
///   holds with what a child's class takes
///   (`select=name,instruments:instruments!section_id(name)`).
/// - **`@PostgrestQuery`** ([runStoreQuery]) reads with the API's own
///   query string, `:name` for the method's arguments: the columns, the
///   rows of other tables embedded through their foreign keys, filters a
///   derived query has no word for; with a `Pageable` parameter in its
///   window, a `Page` counted on the same filters ([countStoreQuery]).
///   It also counts, tells whether a row matches, and deletes or (with
///   `@PostgrestUpdate`) changes the rows its filters match in one request,
///   never every row of a table.
/// - **`@PostgrestInsert`** ([runStoreQuery]) inserts many rows in one
///   request (one statement: all or none), skipping the rows whose key is
///   already there or merging them into those rows
///   (`on_conflict=`, `Prefer: resolution=...`); the answer is the rows
///   written.
///
/// **Changes of rows** ([changes], behind `watchBy…` and `changesBy…`)
/// come from Realtime, as one subscription to the whole table, without a
/// filter of Realtime, whatever the criteria: a subscription with a
/// filter gets no delete at all and no update that takes a row out of
/// the filter, so a watched query would keep rows that are gone. The
/// criteria are applied on this side ([filtersChanges] is false for
/// them, `CriteriaMatcher.concerns`), with what a change carries:
///
/// - an insert, and an update whose new row matches, concern the criteria;
/// - an update whose new row does not match concerns them too, since the
///   row may have matched before: Realtime sends only the key of the old
///   row. With `alter table … replica identity full` it sends the whole
///   old row (`RowChange.previous`), and only the updates of rows that
///   matched before or match now are left;
/// - a delete carries only the id (`RowChange.id`; `row` is null, and
///   `previous` too without `replica identity full`), so every delete of
///   the table concerns every criteria. Realtime does not apply
///   row-level security to deletes: the ids of rows the user could not
///   read arrive as well.
///
/// The cost: every change of the table the user may read travels to this
/// client, and a watched query runs again (once per burst of changes)
/// after updates and deletes of rows it never held. All the streams of
/// one table share one channel.
///
/// Errors are the data starter's exceptions: the database's own code is
/// translated as on the SQL path (`23505` is a `DuplicateKeyException`,
/// `42501` a `PermissionDeniedDataAccessException`, ...).
final class PostgrestDataStore
    implements
        FunctionDataStore,
        ChangeStreamDataStore,
        RowReadingDataStore,
        ScrollingStoreQueryDataStore,
        ProjectingDataStore {
  /// A store over [http]; [schema] is the schema asked for (the API's
  /// default when `null`), `changes` where the changes of rows come from
  /// (none: the store has no `changes`), [namingStrategy] what names the
  /// columns of the children of a `@MappedCollection`.
  PostgrestDataStore({
    required this.http,
    required this.converter,
    this.schema,
    this._changes,
    this.name = storeName,
    this.maxRows = 1000,
    this.namingStrategy = const NamingStrategy(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _query = PostgrestCriteria(converter);

  /// The name `@UseStore` selects this store by.
  static const storeName = 'supabase';

  /// The project.
  final SupabaseHttp http;

  /// What turns rows into entities and back.
  final EntityConverter converter;

  /// The schema of the tables; the API's default (`public`) when `null`.
  final String? schema;

  /// The most rows the API returns in one answer
  /// (`spring.supabase.db.max-rows`): an answer that long is read on.
  final int maxRows;

  /// Names the columns of a `@MappedCollection`'s children that hold the
  /// root's id and the key, as on the SQL path (the application's
  /// `NamingStrategy` bean).
  final NamingStrategy namingStrategy;

  final PostgrestChanges? _changes;
  final DateTime Function() _clock;
  final PostgrestCriteria _query;

  // The collections of children of each entity, found once.
  final _collections =
      Map<PersistentEntity<Object>, List<_Collection>>.identity();

  // Each `@PostgrestQuery` and `@PostgrestInsert` method, read once.
  final _storeMethods = Map<StoreQueryMethod, _StoreMethod>.identity();

  @override
  final String name;

  @override
  DataStoreCapabilities get capabilities =>
      DataStoreCapabilities(functions: true, changes: _changes != null);

  /// The values of the API's rows are JSON, which the entity converter
  /// reads as they are.
  @override
  ColumnValueReader get valueReader => const _JsonValues();

  // ---------------------------------------------------------------- write

  @override
  Future<T> insert<T extends Object>(
    PersistentEntity<T> entity,
    T instance,
  ) async {
    _noAggregateWrite(entity);
    final rows = await _rows(
      HttpMethod.post,
      entity,
      json: _json(_insertedRow(entity, instance)),
      representation: true,
    );
    if (rows.isEmpty) {
      throw PermissionDeniedDataAccessException(
        'The row was inserted into ${entity.tableName} but could not be '
        'read back: the policies of row-level security let the caller '
        'insert it and not select it',
      );
    }
    return converter.read<T>(entity, rows.first);
  }

  // The row of [instance] as an insert writes it: an id left null is the
  // database's to give (an identity column, a default), a version starts
  // at its first value.
  Map<String, Object?> _insertedRow(
    PersistentEntity<Object> entity,
    Object instance,
  ) {
    final row = converter.write(entity, instance);
    final id = entity.idProperty;
    if (id != null && row[id.columnName] == null) {
      row.remove(id.columnName);
    }
    if (entity.versionProperty case final version?) {
      row[version.columnName] = _firstVersion(version);
    }
    return row;
  }

  @override
  Future<T> update<T extends Object>(
    PersistentEntity<T> entity,
    T instance, {
    Object? expectedVersion,
  }) async {
    _noAggregateWrite(entity);
    final id = _idOf(entity, instance);
    final row = converter.write(entity, instance)
      ..remove(entity.idProperty!.columnName);
    final filters = [_idFilter(entity, id)];
    if (entity.versionProperty case final version?) {
      final expected = expectedVersion ?? converter.versionOf(entity, instance);
      filters.add(
        MapEntry(
          version.columnName,
          expected == null ? 'is.null' : 'eq.${_query.scalar(expected)}',
        ),
      );
      row[version.columnName] = _nextVersion(version, expected);
    }
    final rows = await _rows(
      HttpMethod.patch,
      entity,
      query: filters,
      json: _json(row),
      representation: true,
    );
    if (rows.isEmpty) {
      if (entity.hasVersion) {
        throw OptimisticLockingFailureException(
          'The ${entity.type} with id $id was changed or removed by '
          'someone else (or the caller may not update it)',
        );
      }
      throw IncorrectUpdateSemanticsDataAccessException(
        'No ${entity.type} with id $id to update (or the caller may not '
        'update it)',
      );
    }
    return converter.read<T>(entity, rows.first);
  }

  @override
  Future<bool> deleteById<T extends Object>(
    PersistentEntity<T> entity,
    Object id, {
    Object? expectedVersion,
  }) async {
    _noAggregateWrite(entity);
    final version = entity.versionProperty;
    final rows = await _rows(
      HttpMethod.delete,
      entity,
      query: [
        _idFilter(entity, id),
        if (version != null && expectedVersion != null)
          MapEntry(
            version.columnName,
            'eq.${_query.scalar(expectedVersion)}',
          ),
        _select(entity),
      ],
      representation: true,
    );
    if (rows.isEmpty && version != null && expectedVersion != null) {
      throw OptimisticLockingFailureException(
        'The ${entity.type} with id $id was changed or removed by '
        'someone else (or the caller may not delete it)',
      );
    }
    return rows.isNotEmpty;
  }

  @override
  Future<int> deleteWhere<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
  }) async {
    _noAggregateWrite(entity);
    final rows = await _rows(
      HttpMethod.delete,
      entity,
      query: [..._where(entity, criteria), _select(entity)],
      representation: true,
    );
    return rows.length;
  }

  @override
  Future<List<T>> deleteWhereAndReturn<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
  }) async {
    _noAggregateWrite(entity);
    final rows = await _rows(
      HttpMethod.delete,
      entity,
      query: _where(entity, criteria),
      representation: true,
    );
    return [for (final row in rows) converter.read<T>(entity, row)];
  }

  // ----------------------------------------------------------------- read

  @override
  Future<T?> findById<T extends Object>(
    PersistentEntity<T> entity,
    Object id, {
    LockMode? lock,
    Duration? lockTimeout,
    bool skipLocked = false,
  }) async {
    _noLock(lock);
    final rows = await _rows(
      HttpMethod.get,
      entity,
      query: [
        _idFilter(entity, id),
        ..._reading(entity),
        const MapEntry('limit', '1'),
      ],
    );
    return rows.isEmpty ? null : _read<T>(entity, rows.first);
  }

  @override
  Future<List<T>> findAllById<T extends Object>(
    PersistentEntity<T> entity,
    Iterable<Object> ids,
  ) async {
    final all = ids.toList();
    if (all.isEmpty) {
      return const [];
    }
    final idName = _id(entity).name;
    final rows = await _rows(
      HttpMethod.get,
      entity,
      query: [
        ..._query.filters(
          entity,
          Criteria(
            [
              OrPart([Part(idName, PartType.in_)]),
            ],
            [all],
          ),
        ),
        ..._reading(entity),
      ],
    );
    return [for (final row in rows) _read<T>(entity, row)];
  }

  @override
  Future<List<T>> find<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
    Sort sort = Sort.unsorted,
    int? offset,
    int? limit,
    bool distinct = false,
    LockMode? lock,
    Duration? lockTimeout,
    bool skipLocked = false,
  }) async {
    _noLock(lock);
    _noDistinct(distinct);
    final rows = await _readOn(
      entity,
      [..._query.filters(entity, criteria), ..._reading(entity)],
      order: _orderOf(entity, sort, offset, limit),
      first: offset != null && offset > 0 ? offset : 0,
      limit: limit,
    );
    return [for (final row in rows) _read<T>(entity, row)];
  }

  /// The rows of [entity] with only what [projection] reads (a derived find
  /// that returns a DTO): `select=` names its columns under the names of
  /// their properties (`createdAt:created_at`) and embeds the collections
  /// of children it takes with what it reads of a child
  /// (`instruments:instruments!section_id(name)`), a list in the order of
  /// its key; a map's children come by key.
  @override
  Future<List<Map<String, Object?>>> findProjected<T extends Object>(
    PersistentEntity<T> entity,
    EntityProjection projection, {
    Criteria? criteria,
    Sort sort = Sort.unsorted,
    int? offset,
    int? limit,
    bool distinct = false,
  }) async {
    _noDistinct(distinct);
    final rows = await _readOn(
      entity,
      [..._query.filters(entity, criteria), ..._projecting(entity, projection)],
      order: _orderOf(entity, sort, offset, limit),
      first: offset != null && offset > 0 ? offset : 0,
      limit: limit,
    );
    final maps = [
      for (final collection in _children(entity))
        if (collection.isMap &&
            projection.children.containsKey(collection.property))
          collection,
    ];
    if (maps.isEmpty) {
      return rows;
    }
    return [
      for (final row in rows)
        {
          ...row,
          for (final collection in maps)
            collection.property.name: _byKey(
              entity,
              collection,
              row[collection.property.name],
            ),
        },
    ];
  }

  /// The aggregates of [entity] in [rows], with their children: those the
  /// rows carry embedded under the names of the properties (a read of this
  /// store, a `@PostgrestQuery` that embeds them), and the others read
  /// for all the rows at once, one request per collection, as the SQL path
  /// does for a `@Query`. The rows need the id then.
  @override
  Future<List<T>> readAggregates<T extends Object>(
    PersistentEntity<T> entity,
    List<JdbcRow> rows,
  ) async {
    final maps = [for (final row in rows) row.toMap()];
    final missing = [
      for (final collection in _children(entity))
        if (maps.isNotEmpty &&
            !maps.first.containsKey(collection.property.name))
          collection,
    ];
    if (missing.isNotEmpty) {
      final id = _id(entity).columnName;
      if (!maps.first.containsKey(id)) {
        throw MappingException(
          'The rows have no column $id (the id of ${entity.type}), and its '
          'children cannot be read without it (columns: '
          '${maps.first.keys.join(', ')})',
        );
      }
      final ids = [
        for (final row in maps)
          if (row[id] != null) row[id],
      ];
      for (final collection in missing) {
        final byRoot = await _loadChildren(collection, ids);
        for (final row in maps) {
          row[collection.property.name] = byRoot[row[id]] ?? const [];
        }
      }
    }
    return [for (final row in maps) _read<T>(entity, row)];
  }

  @override
  Future<int> count<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
  }) {
    return _counted(entity, [
      ..._query.filters(entity, criteria),
      _select(entity),
    ]);
  }

  // The number of rows of [entity] the parameters [query] match.
  Future<int> _counted(
    PersistentEntity<Object> entity,
    List<MapEntry<String, String>> query,
  ) async {
    // A GET of no row, not a HEAD: the count is in the same header, and
    // a connection is not closed under the next call, as some servers
    // and proxies do after answering a HEAD.
    final response = await _send(
      HttpMethod.get,
      entity,
      query: [...query, const MapEntry('limit', '0')],
      prefer: 'count=exact',
    );
    return _totalOf(response, entity.tableName);
  }

  // The total of Content-Range in [response], asked with `count=exact`:
  // `0-24/3573`, `*/0` for no row, `*/2` for the rows a write changed.
  static int _totalOf(HttpResponse response, String table) {
    final range = response.headers[HttpHeaders.contentRangeHeader] ?? '';
    final total = int.tryParse(range.substring(range.indexOf('/') + 1));
    if (total == null) {
      throw DataAccessResourceFailureException(
        'The count of $table did not come back (Content-Range: "$range")',
      );
    }
    return total;
  }

  @override
  Future<bool> exists<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
  }) async {
    final rows = await _rows(
      HttpMethod.get,
      entity,
      query: [
        ..._query.filters(entity, criteria),
        _select(entity),
        const MapEntry('limit', '1'),
      ],
    );
    return rows.isNotEmpty;
  }

  // The order of a read: [sort], else the id when a window is asked, as a
  // window of rows needs an order to be the same twice.
  String? _orderOf(
    PersistentEntity<Object> entity,
    Sort sort,
    int? offset,
    int? limit,
  ) =>
      _query.order(entity, sort) ??
      ((offset != null && offset > 0) || limit != null
          ? entity.idProperty?.columnName
          : null);

  static void _noDistinct(bool distinct) {
    if (distinct) {
      throw InvalidDataAccessApiUsageException(
        "Distinct cannot be asked of the database's REST API: use a "
        'database function with @Procedure, or the SQL path '
        '(spring.supabase.db.url)',
      );
    }
  }

  // ------------------------------------------------------------ functions

  @override
  Future<List<Map<String, Object?>>> callFunction(
    String name,
    Map<String, Object?> arguments,
  ) async {
    if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(name)) {
      throw InvalidDataAccessApiUsageException(
        '"$name" is not the name of a database function',
      );
    }
    final response = _checked(
      await _guard(
        () => http.send(
          SupabaseService.rest,
          HttpMethod.post,
          '/rpc/$name',
          headers: {'Content-Profile': ?schema},
          json: _json(arguments),
        ),
      ),
      'function $name',
    );
    // A function of no result answers no body or null, one of a scalar
    // type its value: each is a result. A body that is not JSON is not.
    return switch (_answer(response, 'function $name')) {
      null => const [],
      final Map<String, Object?> row => [row],
      final List<Object?> list => [
        for (final item in list)
          if (item is Map<String, Object?>) item else {name: item},
      ],
      final scalar => [
        {name: scalar},
      ],
    };
  }

  // --------------------------------------------------------- store queries

  /// Whether [method] is a `@PostgrestQuery` or a `@PostgrestInsert`.
  @override
  bool runsStoreQuery(StoreQueryMethod method) =>
      _StoreMethod.runs(method.annotation);

  /// The mistakes of the `@PostgrestQuery` [method] and of its
  /// `@PostgrestUpdate`, as the build finds them (it is the backstop of a
  /// method the build did not check): those of the texts (a bracket not
  /// closed, a parameter without a value, a `:name` in `select` or where
  /// no value goes, a `#{...}` other than `#{#entityName}`, a `:name` that
  /// names no parameter, a parameter neither text uses), and those of
  /// what the method does: a write without a filter, `count`, `exists`
  /// and `delete` together, a result its kind cannot give, a window
  /// beside a `Pageable`, a change of a column the entity lacks, of an
  /// entity with `@Version` or of an aggregate.
  ///
  /// For a `@PostgrestInsert`: an `onConflict` column the entity lacks or
  /// names twice, a merge without `onConflict`, a merge into an entity
  /// with `@Version`, `@CreatedDate` or `@CreatedBy`, or whose id is
  /// always set while the merge is on other columns, an insert of an
  /// aggregate, a `@PostgrestUpdate` beside it.
  @override
  List<String> storeQueryProblems(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  ) => _storeMethodOf(method).problemsOf(where, method, entity);

  /// The SpEL of the `:#{...}` places of the `@PostgrestQuery` [method],
  /// in its order, then those of its `@PostgrestUpdate`; none for a
  /// `@PostgrestInsert`.
  @override
  List<String> storeQueryExpressions(StoreQueryMethod method) =>
      _storeMethodOf(method).expressions;

  /// Runs the `@PostgrestQuery` [method] on the table of [entity], with
  /// the [arguments] in place of their `:name`, the values of the
  /// [expressions] in place of their `:#{...}` and the table in place of
  /// `#{#entityName}`:
  ///
  /// - a read gives its rows, in the order and the window of the text or
  ///   of the `Pageable` ([window]), the argument of a `Limit` parameter
  ///   as its `limit=`; an answer cut at [maxRows] is read on, up to the
  ///   window's `limit`;
  /// - a count gives one row, `{count: n}`, and a test of existence
  ///   `{exists: bool}`;
  /// - a write (`DELETE`, or `PATCH` with the `@PostgrestUpdate`) gives
  ///   nothing for a method that returns nothing, `{count: n}` for one
  ///   that returns the number of rows changed, else the rows.
  ///
  /// A `@PostgrestInsert` inserts the entities of the argument it names
  /// (`StoreQueryMethod.inserts`; the repository put them through the
  /// steps of an insert) in one `POST` of a JSON array: `on_conflict=` its
  /// columns, `columns=` those of the rows, and
  /// `Prefer: return=representation, resolution=ignore-duplicates` (or
  /// `merge-duplicates`) `, missing=default`, so a row without an id gets
  /// the column's default. It gives the rows written: the new ones, and
  /// for a merge the merged ones too.
  @override
  Future<List<Map<String, Object?>>> runStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
    StoreQueryWindow? window,
  }) => _storeMethodOf(method).run(
    this,
    method,
    entity,
    arguments,
    expressions: expressions,
    window: window,
  );

  /// The rows the filters of the `@PostgrestQuery` [method] match, without
  /// its window: the total of a `Page`, counted as [count] counts
  /// (`Prefer: count=exact` on a read of no row), the text's `select`
  /// kept, as an embedded resource with `!inner` filters the rows.
  @override
  Future<int> countStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
  }) => _storeMethodOf(method).count(
    this,
    method,
    entity,
    arguments,
    expressions: expressions,
  );

  /// The order and the size of the windows of the `@PostgrestQuery`
  /// [method] that returns a `Window`: the `order=` of its text (in the
  /// properties of [entity]) and its `limit=`, which may be a parameter
  /// (`limit=:size`) or the method's `Limit`. A method that takes a
  /// `Pageable` gets its order and size from the page instead, without
  /// asking. The repository adds the id to the order; the
  /// window's own order, `limit`, `offset` and the keyset `or=(...)` then
  /// replace the text's ([runStoreQuery]), and a `select=` that names its
  /// columns gets those of the keys.
  @override
  StoreQueryScroll storeQueryScroll(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
  }) => switch (_storeMethodOf(method)) {
    final _StoreQuery query => _scrollOf(
      query
          ._callOf(method, entity, arguments, expressions)
          .filters(this, query),
      entity,
      where: '${method.name} (@${method.annotationName})',
    ),
    _ => throw InvalidDataAccessApiUsageException(
      '${method.name} (@${method.annotationName}) is not scrolled: only a '
      '@PostgrestQuery returns a Window',
    ),
  };

  _StoreMethod _storeMethodOf(StoreQueryMethod method) =>
      _storeMethods.putIfAbsent(method, () => _StoreMethod.of(method));

  // The query parameters of a read of [entity] with [filters] (those of a
  // text) and the window of [window]: the window of the text, or the
  // Pageable's order and window.
  Future<List<Map<String, Object?>>> _readStoreQuery(
    PersistentEntity<Object> entity,
    List<MapEntry<String, String>> filters,
    StoreQueryWindow? window, {
    required String where,
  }) {
    final query = <MapEntry<String, String>>[];
    String? order;
    int? offset;
    int? limit;
    int number(String key, String value) =>
        int.tryParse(value) ??
        (throw InvalidDataAccessApiUsageException(
          '$where: $key is "$value", not a number of rows',
        ));
    for (final parameter in filters) {
      switch (parameter.key) {
        case 'order':
          order = parameter.value;
        case 'offset':
          offset = number('offset', parameter.value);
        case 'limit':
          limit = number('limit', parameter.value);
        default:
          query.add(parameter);
      }
    }
    if (window != null) {
      order = _orderOf(entity, window.sort, window.offset, window.limit);
      offset = window.offset;
      limit = window.limit;
      if (window.keyset case final keyset?) {
        query.add(_query.after(entity, keyset));
      }
    }
    return _readOn(
      entity,
      _selectingKeys(query, window?.keys ?? const []),
      order: order,
      first: offset ?? 0,
      limit: limit,
    );
  }

  // [query] with the columns of [keys] in its `select`, under their own
  // names, when it names its columns and leaves one out: the positions of
  // a window are made of them.
  static List<MapEntry<String, String>> _selectingKeys(
    List<MapEntry<String, String>> query,
    List<PersistentProperty> keys,
  ) {
    final index = query.indexWhere((parameter) => parameter.key == 'select');
    if (keys.isEmpty || index < 0) {
      return query;
    }
    final select = query[index].value;
    final items = _topLevelItems(select);
    if (items.contains('*')) {
      return query;
    }
    final missing = [
      for (final key in keys)
        if (!items.contains(key.columnName)) key.columnName,
    ];
    if (missing.isEmpty) {
      return query;
    }
    return [
      ...query.take(index),
      MapEntry('select', [select, ...missing].join(',')),
      ...query.skip(index + 1),
    ];
  }

  // The items of a `select`, split at the commas outside parentheses and
  // quotes, trimmed: `title`, `createdAt:created_at`, `lines(*)`.
  static Set<String> _topLevelItems(String select) {
    final items = <String>{};
    var depth = 0;
    var quoted = false;
    var start = 0;
    for (var index = 0; index < select.length; index++) {
      final char = select[index];
      if (char == '"') {
        quoted = !quoted;
      } else if (!quoted && char == '(') {
        depth++;
      } else if (!quoted && char == ')') {
        depth--;
      } else if (!quoted && depth == 0 && char == ',') {
        items.add(select.substring(start, index).trim());
        start = index + 1;
      }
    }
    items.add(select.substring(start).trim());
    return items;
  }

  // The order and the size of the windows of the scrolled [method]: the
  // `order` and the `limit` of its text, bound to [arguments].
  StoreQueryScroll _scrollOf(
    List<MapEntry<String, String>> filters,
    PersistentEntity<Object> entity, {
    required String where,
  }) {
    var sort = Sort.unsorted;
    int? size;
    for (final parameter in filters) {
      switch (parameter.key) {
        case 'order':
          sort = _sortOf(parameter.value, entity, where: where);
        case 'limit':
          size =
              int.tryParse(parameter.value) ??
              (throw InvalidDataAccessApiUsageException(
                '$where: limit is "${parameter.value}", not a number of rows',
              ));
      }
    }
    return StoreQueryScroll(sort: sort, size: size);
  }

  // The `order` of a text (`created_at.desc.nullslast,id`) in the
  // properties of [entity].
  static Sort _sortOf(
    String order,
    PersistentEntity<Object> entity, {
    required String where,
  }) {
    final orders = <SortOrder>[];
    for (final item in order.split(',')) {
      final [column, ...words] = item.trim().split('.');
      final property = entity.columns
          .where((p) => p.columnName == column)
          .firstOrNull;
      if (property == null) {
        throw InvalidDataAccessApiUsageException(
          '$where: a Window is ordered by $column, which is no column of '
          '${entity.type}: its position is made of the properties the rows '
          'are ordered by',
        );
      }
      orders.add(
        SortOrder(
          property.name,
          direction: words.contains('desc') ? Direction.desc : Direction.asc,
          nullHandling: words.contains('nullsfirst')
              ? NullHandling.nullsFirst
              : words.contains('nullslast')
              ? NullHandling.nullsLast
              : NullHandling.native,
        ),
      );
    }
    return Sort.byOrders(orders);
  }

  // [query] without its order and window: what a count reads.
  static List<MapEntry<String, String>> _withoutWindow(
    List<MapEntry<String, String>> query,
  ) => [
    for (final parameter in query)
      if (!const {'order', 'offset', 'limit'}.contains(parameter.key))
        parameter,
  ];

  // A JSON value of the change of [column] of [entity], [value] written as
  // `save` writes the property of the column.
  Object? _changedValue(
    PersistentEntity<Object> entity,
    String column,
    Object? value,
  ) {
    final property = entity.columns
        .where((p) => p.columnName == column)
        .firstOrNull;
    if (property == null) {
      return _json(converter.toColumnValue(value));
    }
    return _propertyValue(entity, property, value);
  }

  Object? _propertyValue(
    PersistentEntity<Object> entity,
    PersistentProperty property,
    Object? value,
  ) => _json(
    property.isJson
        ? converter.toJsonTree(
            value,
            property.type,
            where: '${entity.type}.${property.name}',
          )
        : converter.toColumnValue(value),
  );

  // The change [patch] (the argument of a `@PostgrestUpdate(':patch')`)
  // of the rows of [entity]: each readable property of its class as the
  // column of the entity's property of the same name, a null left out
  // when `@JsonInclude` on the property or the class says so.
  Map<String, Object?> _patchOf(
    PersistentEntity<Object> entity,
    Object? patch, {
    required String where,
  }) {
    if (patch == null) {
      throw InvalidDataAccessApiUsageException(
        '$where: the change is null: pass the object whose properties are '
        'the new values',
      );
    }
    final introspection =
        converter.introspector.forType(patch.runtimeType) ??
        (throw InvalidDataAccessApiUsageException(
          '$where: ${patch.runtimeType} is not described, so its properties '
          'cannot be read: the build describes the class of a parameter it '
          'sees in @PostgrestUpdate; pass an instance of that class, or '
          'mark the class @Introspected()',
        ));
    final classInclusion = _inclusionOf(introspection.annotations);
    final change = <String, Object?>{};
    for (final property in introspection.properties) {
      if (!property.isReadable) {
        continue;
      }
      final target = entity.properties
          .where((p) => p.name == property.name && !p.isMappedCollection)
          .firstOrNull;
      if (target == null) {
        throw InvalidDataAccessApiUsageException(
          '$where: ${patch.runtimeType}.${property.name} is no column of '
          '${entity.type}: the properties of a change are properties of the '
          'entity, by name',
        );
      }
      final value = property.getValue(patch);
      final inclusion =
          _inclusionOf(property.annotations) ??
          classInclusion ??
          JsonInclusion.always;
      if (!_includes(inclusion, value)) {
        continue;
      }
      change[target.columnName] = _propertyValue(entity, target, value);
    }
    if (change.isEmpty) {
      throw InvalidDataAccessApiUsageException(
        '$where: the change sets no column (every property of '
        '${patch.runtimeType} is left out): there is nothing to change',
      );
    }
    return change;
  }

  static JsonInclusion? _inclusionOf(Iterable<Object> annotations) =>
      annotations.whereType<JsonInclude>().firstOrNull?.value;

  // Whether [inclusion] writes [value], as the ObjectMapper decides.
  static bool _includes(JsonInclusion inclusion, Object? value) =>
      switch (inclusion) {
        JsonInclusion.always => true,
        JsonInclusion.nonNull || JsonInclusion.nonAbsent => value != null,
        JsonInclusion.nonEmpty => !_isEmpty(value),
        JsonInclusion.nonDefault =>
          !_isEmpty(value) && value != 0 && value != false,
      };

  static bool _isEmpty(Object? value) => switch (value) {
    null => true,
    final String text => text.isEmpty,
    final Iterable<Object?> items => items.isEmpty,
    final Map<Object?, Object?> map => map.isEmpty,
    _ => false,
  };

  // -------------------------------------------------------------- changes

  /// False for any criteria: Realtime is not asked to filter (see the
  /// class), the caller narrows the changes itself.
  @override
  bool filtersChanges<T extends Object>(
    PersistentEntity<T> entity,
    Criteria criteria,
  ) => criteria.isEmpty;

  /// Every change of the rows of [entity]'s table the user may see,
  /// whatever the [criteria] (see the class for why Realtime's filter is
  /// not used): `row` for an insert and an update, `previous` only when
  /// the table has `replica identity full`, and for a delete the `id`
  /// alone.
  @override
  Stream<RowChange<T>> changes<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
  }) {
    final source = _changes;
    if (source == null) {
      throw InvalidDataAccessApiUsageException(
        'The $name store has no changes of rows: Realtime is not available',
      );
    }
    final id = entity.idProperty;
    T? read(Map<String, Object?>? row, {required bool whole}) {
      if (row == null) {
        return null;
      }
      // An old record is only the key unless the table's replica identity
      // is full: then it is no entity.
      if (!whole &&
          !entity.columns.every((p) => row.containsKey(p.columnName))) {
        return null;
      }
      return converter.read<T>(entity, row);
    }

    return source(schema: schema ?? 'public', table: entity.tableName).map((
      change,
    ) {
      final key = id == null
          ? null
          : (change.record ?? change.oldRecord)?[id.columnName];
      return RowChange<T>(
        change.kind,
        row: read(change.record, whole: true),
        previous: read(change.oldRecord, whole: false),
        id: key == null ? null : converter.fromColumnValue(key, id!.type),
      );
    });
  }

  // -------------------------------------------------------------- helpers

  PersistentProperty _id(PersistentEntity<Object> entity) =>
      entity.idProperty ??
      (throw InvalidDataAccessApiUsageException(
        '${entity.type} has no @Id property',
      ));

  Object _idOf(PersistentEntity<Object> entity, Object instance) {
    _id(entity);
    return converter.idOf(entity, instance) ??
        (throw InvalidDataAccessApiUsageException(
          'The ${entity.type} to update has no id',
        ));
  }

  MapEntry<String, String> _idFilter(
    PersistentEntity<Object> entity,
    Object id,
  ) => MapEntry(_id(entity).columnName, 'eq.${_query.scalar(id)}');

  // Only the key comes back where the rows themselves are not needed.
  MapEntry<String, String> _select(PersistentEntity<Object> entity) =>
      MapEntry('select', entity.idProperty?.columnName ?? '*');

  // The rows of a criteria; every row when there is none. The database of
  // a project refuses an UPDATE or a DELETE without a WHERE, so "every
  // row" is written as a condition every row meets.
  List<MapEntry<String, String>> _where(
    PersistentEntity<Object> entity,
    Criteria? criteria,
  ) {
    final filters = _query.filters(entity, criteria);
    return filters.isNotEmpty
        ? filters
        : [MapEntry(_id(entity).columnName, 'not.is.null')];
  }

  Object _firstVersion(PersistentProperty version) =>
      version.type.type == DateTime ? _clock().toUtc() : 1;

  Object _nextVersion(PersistentProperty version, Object? current) =>
      switch (current) {
        final int number => number + 1,
        _ => version.type.type == DateTime ? _clock().toUtc() : 1,
      };

  static void _noLock(LockMode? lock) {
    if (lock != null) {
      throw InvalidDataAccessApiUsageException(
        "A lock cannot be taken through the database's REST API (every "
        'call is a transaction of its own): use a database function with '
        '@Procedure, or the SQL path (spring.supabase.db.url)',
      );
    }
  }

  static void _noAggregateWrite(PersistentEntity<Object> entity) {
    if (entity.properties.any((property) => property.isMappedCollection)) {
      throw InvalidDataAccessApiUsageException(
        '${entity.type} has a @MappedCollection: a root and its children '
        'are written together, in a transaction, and every call of the '
        "database's REST API is a transaction of its own. Write the "
        'aggregate in one database function called with @Procedure, keep '
        'the children as an entity with a repository of its own, or use '
        'the SQL path (spring.supabase.db.url)',
      );
    }
  }

  // The collections of children of [entity]: one level, as on the SQL
  // path.
  List<_Collection> _children(PersistentEntity<Object> entity) =>
      _collections.putIfAbsent(
        entity,
        () => [
          for (final property in entity.properties)
            if (property.isMappedCollection)
              _Collection.of(entity, property, namingStrategy),
        ],
      );

  // What a read of [entity] asks for besides its filters: every column,
  // the children embedded under the names of their properties and the
  // lists in the order of their keys. Nothing for an entity without
  // children: every column is the API's default.
  List<MapEntry<String, String>> _reading(PersistentEntity<Object> entity) {
    final children = _children(entity);
    if (children.isEmpty) {
      return const [];
    }
    return [
      MapEntry('select', ['*', for (final c in children) c.embedded].join(',')),
      for (final collection in children)
        if (collection.ordering case final order?)
          MapEntry('${collection.property.name}.order', order),
    ];
  }

  // What a read of [entity] for [projection] asks for: its columns under
  // the names of their properties, the collections of children it takes
  // embedded with what it reads of a child (every column for the child
  // itself; the key too for a map), the lists in the order of their keys.
  List<MapEntry<String, String>> _projecting(
    PersistentEntity<Object> entity,
    EntityProjection projection,
  ) {
    String columns(
      Iterable<PersistentProperty> properties, {
      String? keyColumn,
    }) => [
      for (final property in properties)
        if (property.name == property.columnName)
          property.columnName
        else
          '${property.name}:${property.columnName}',
      ?keyColumn,
    ].join(',');

    final children = [
      for (final collection in _children(entity))
        if (projection.children.containsKey(collection.property)) collection,
    ];
    final select = [
      if (projection.properties.isNotEmpty) columns(projection.properties),
      for (final collection in children)
        collection.embeddedWith(
          switch (projection.children[collection.property]) {
            null => '*',
            final child => columns(
              child.properties,
              keyColumn: collection.isMap ? collection.keyColumn : null,
            ),
          },
        ),
    ];
    return [
      MapEntry('select', select.isEmpty ? '*' : select.join(',')),
      for (final collection in children)
        if (collection.ordering case final order?)
          MapEntry('${collection.property.name}.order', order),
    ];
  }

  // The children of a map ([collection]) in [value], the rows the API
  // embedded, by key as the map's type has it.
  Map<Object?, Map<String, Object?>> _byKey(
    PersistentEntity<Object> root,
    _Collection collection,
    Object? value,
  ) {
    final where = '${root.type}.${collection.property.name}';
    final keyColumn = collection.keyColumn!;
    final keyType = (collection.property.type as MapType<Object?, Object?>).key;
    return {
      for (final item in value is List<Object?> ? value : const <Object?>[])
        if (item is Map<String, Object?>)
          (item[keyColumn] == null
                  ? null
                  : converter.fromColumnValue(
                      item[keyColumn],
                      keyType,
                      where: '$where key',
                    )):
              item,
    };
  }

  // The aggregate of [entity] in [row], with the children [row] carries
  // under the names of the properties.
  T _read<T extends Object>(
    PersistentEntity<T> entity,
    Map<String, Object?> row,
  ) {
    final children = _children(entity);
    if (children.isEmpty) {
      return converter.read<T>(entity, row);
    }
    return converter.read<T>(
      entity,
      row,
      children: {
        for (final collection in children)
          collection.property.name: _childrenIn(
            entity,
            collection,
            row[collection.property.name],
          ),
      },
    );
  }

  // The children of one root as its collection holds them: a list in the
  // order of its key column, a map by key, a set; [value] is what the API
  // embedded (or what [_loadChildren] read).
  Object _childrenIn(
    PersistentEntity<Object> root,
    _Collection collection,
    Object? value,
  ) {
    final where = '${root.type}.${collection.property.name}';
    final rows = switch (value) {
      null => const <Map<String, Object?>>[],
      final List<Object?> list => [
        for (final item in list)
          if (item is Map<String, Object?>)
            item
          else
            throw MappingException(
              '$where: the REST API gave $item, not the row of a child',
            ),
      ],
      _ => throw MappingException(
        '$where: the REST API gave $value, not the rows of the children '
        '(an embedded resource under the name of the property)',
      ),
    };
    final keyColumn = collection.keyColumn;
    if (keyColumn == null) {
      return [
        for (final row in rows) converter.read<Object>(collection.entity, row),
      ];
    }
    if (rows.isNotEmpty && !rows.first.containsKey(keyColumn)) {
      throw MappingException(
        '$where: the rows of the children have no column $keyColumn (the '
        '${collection.isMap ? 'key' : 'position'} of a child)',
      );
    }
    final keyType = collection.isMap
        ? (collection.property.type as MapType<Object?, Object?>).key
        : null;
    final keyed = [
      for (final row in rows)
        (
          keyType == null || row[keyColumn] == null
              ? row[keyColumn]
              : converter.fromColumnValue(
                  row[keyColumn],
                  keyType,
                  where: '$where key',
                ),
          converter.read<Object>(collection.entity, row),
        ),
    ];
    if (collection.isMap) {
      return {for (final (key, child) in keyed) key: child};
    }
    keyed.sort((a, b) => _comparePositions(a.$1, b.$1));
    return [for (final (_, child) in keyed) child];
  }

  // The children of the roots [rootIds] in [collection], by root id as
  // the API gives it: one request per chunk of ids.
  Future<Map<Object?, List<Map<String, Object?>>>> _loadChildren(
    _Collection collection,
    List<Object?> rootIds,
  ) async {
    final byRoot = <Object?, List<Map<String, Object?>>>{};
    final distinct = rootIds.toSet().toList();
    for (var start = 0; start < distinct.length; start += _idsPerRequest) {
      final chunk = distinct.sublist(
        start,
        start + _idsPerRequest > distinct.length
            ? distinct.length
            : start + _idsPerRequest,
      );
      final rows = await _rows(
        HttpMethod.get,
        collection.entity,
        query: [
          MapEntry(collection.reverseColumn, 'in.${_query.list(chunk)}'),
          if (collection.ordering case final order?) MapEntry('order', order),
        ],
      );
      for (final row in rows) {
        (byRoot[row[collection.reverseColumn]] ??= []).add(row);
      }
    }
    return byRoot;
  }

  // How many ids one request of [_loadChildren] names: its URL stays
  // short.
  static const _idsPerRequest = 100;

  // Positions as the API gives them (numbers), nulls last.
  static int _comparePositions(Object? a, Object? b) => switch ((a, b)) {
    (final num x, final num y) => x.compareTo(y),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
    _ => '$a'.compareTo('$b'),
  };

  // The rows of [query] from the [first] on, at most [limit] of them, in
  // [order]. The API cuts an answer at its "Max rows" and says nothing:
  // one that long, when more was asked for, is read again in windows, in
  // an order that is the same in each of them (the id last).
  Future<List<Map<String, Object?>>> _readOn(
    PersistentEntity<Object> entity,
    List<MapEntry<String, String>> query, {
    String? order,
    int first = 0,
    int? limit,
  }) async {
    Future<List<Map<String, Object?>>> window(
      String? order,
      int offset,
      int? limit,
    ) => _rows(
      HttpMethod.get,
      entity,
      query: [
        ...query,
        if (order != null) MapEntry('order', order),
        if (offset > 0) MapEntry('offset', '$offset'),
        if (limit != null) MapEntry('limit', '$limit'),
      ],
    );

    var rows = await window(order, first, limit);
    if (maxRows <= 0 ||
        rows.length < maxRows ||
        (limit != null && rows.length >= limit)) {
      return rows;
    }
    final id = entity.idProperty?.columnName;
    if (id == null) {
      throw InvalidDataAccessApiUsageException(
        'The ${entity.type} has no id, and the REST API returned '
        '${rows.length} rows, as many as it returns at most '
        '(spring.supabase.db.max-rows): the rest cannot be read in a '
        'stable order. Ask for a window (a limit), or use the SQL path '
        '(spring.supabase.db.url)',
      );
    }
    final stable = order == null
        ? id
        : order.split(',').any((o) => o.split('.').first == id)
        ? order
        : '$order,$id';
    if (stable != order) {
      rows = await window(stable, first, limit);
    }
    while (rows.length >= maxRows && (limit == null || rows.length < limit)) {
      final next = await window(
        stable,
        first + rows.length,
        limit == null ? null : limit - rows.length,
      );
      rows.addAll(next);
      if (next.length < maxRows) {
        break;
      }
    }
    return rows;
  }

  Future<List<Map<String, Object?>>> _rows(
    HttpMethod method,
    PersistentEntity<Object> entity, {
    List<MapEntry<String, String>> query = const [],
    Object? json,
    bool representation = false,
  }) async {
    final response = await _send(
      method,
      entity,
      query: query,
      json: json,
      prefer: representation ? 'return=representation' : null,
    );
    return _rowsOf(response, entity.tableName);
  }

  Future<HttpResponse> _send(
    HttpMethod method,
    PersistentEntity<Object> entity, {
    List<MapEntry<String, String>> query = const [],
    Object? json,
    String? prefer,
  }) async {
    final tableSchema = entity.schema ?? schema;
    final reads = method == HttpMethod.get || method == HttpMethod.head;
    return _checked(
      await _guard(
        () => http.send(
          SupabaseService.rest,
          method,
          '/${Uri.encodeComponent(entity.tableName)}',
          query: query,
          headers: {
            (reads ? 'Accept-Profile' : 'Content-Profile'): ?tableSchema,
            'Prefer': ?prefer,
          },
          json: json,
        ),
      ),
      entity.tableName,
    );
  }

  static Future<HttpResponse> _guard(
    Future<HttpResponse> Function() call,
  ) async {
    try {
      return await call();
    } on SupabaseUnavailableException catch (error) {
      if (error.isTimeout) {
        throw QueryTimeoutException(error.message, cause: error);
      }
      throw DataAccessResourceFailureException(error.message, cause: error);
    }
  }

  // The body of an error as JSON, null when it is not: an error is read
  // leniently, for its message.
  static Object? _decode(HttpResponse response) {
    if (response.bodyBytes.isEmpty) {
      return null;
    }
    try {
      return jsonDecode(response.bodyText);
    } on FormatException {
      return null;
    }
  }

  // The JSON of a successful answer, null for an empty body. A body that is
  // not JSON is no answer of PostgREST, never "nothing".
  static Object? _answer(HttpResponse response, String what) => jsonAnswer(
    response,
    (answered) => throw _unreadable(response, what, answered),
  );

  // The rows of a successful answer: PostgREST answers rows as a JSON array
  // of objects, or one object. Anything else, an empty body included, is
  // not an answer of it: read as "no row", a find would say the row is not
  // there, an insert that the row is hidden from its caller, an update
  // that someone else changed it.
  static List<Map<String, Object?>> _rowsOf(
    HttpResponse response,
    String what,
  ) {
    if (response.bodyBytes.isEmpty) {
      throw _unreadable(response, what, 'no body where it gives rows');
    }
    return switch (_answer(response, what)) {
      final List<Object?> list => [
        for (final row in list)
          if (row is Map<String, Object?>)
            row
          else
            throw _unreadable(
              response,
              what,
              'an array holding ${jsonKind(row)} where it gives rows',
            ),
      ],
      final Map<String, Object?> row => [row],
      final other => throw _unreadable(
        response,
        what,
        '${jsonKind(other)} where it gives rows',
      ),
    };
  }

  // The failure of a successful answer that cannot be read. The message
  // names what the body is, never what it holds: a body cut short may hold
  // rows, and messages end up in logs.
  static DataRetrievalFailureException _unreadable(
    HttpResponse response,
    String what,
    String answered,
  ) => DataRetrievalFailureException(
    unreadableAnswer(
      what,
      response,
      answered,
      service: 'the REST API',
      server: 'PostgREST',
    ),
  );

  // The response when it succeeded, else the data starter's exception of
  // its failure.
  static HttpResponse _checked(HttpResponse response, String what) {
    if (response.isSuccess) {
      return response;
    }
    final status = response.statusCode.value;
    final body = switch (_decode(response)) {
      final Map<String, Object?> map => map,
      _ => const <String, Object?>{},
    };
    final code = switch (body['code']) {
      final String text when text.isNotEmpty => text,
      _ => null,
    };
    final said = [
      for (final key in const ['message', 'details', 'hint'])
        if (body[key] case final String text when text.isNotEmpty) text,
    ].join('; ');
    final message =
        '$what: ${said.isEmpty ? 'the REST API answered $status' : said}'
        '${code == null ? '' : ' [$code]'}';
    if (code != null && RegExp(r'^[0-9A-Z]{5}$').hasMatch(code)) {
      // The database's own code: the same exception as on the SQL path.
      throw const PostgresDialect().translate(
        SqlError(message, sqlState: code),
      );
    }
    throw switch ((code, status)) {
      // The token: expired, not accepted, no role.
      ('PGRST301' || 'PGRST302' || 'PGRST303', _) ||
      (_, 401 || 403) => PermissionDeniedDataAccessException(message),
      // A write that would change more rows than its max-affected.
      ('PGRST124', _) => IncorrectUpdateSemanticsDataAccessException(message),
      // A table, a column or a function the API does not know.
      ('PGRST200' || 'PGRST202' || 'PGRST204' || 'PGRST205', _) ||
      (_, 404) => InvalidDataAccessResourceUsageException(message),
      (_, 409) => DataIntegrityViolationException(message),
      (_, >= 500) => DataAccessResourceFailureException(message),
      // The request itself: a filter, an order or a body it cannot read.
      _ => InvalidDataAccessApiUsageException(message),
    };
  }

  // A row or the arguments of a function as JSON.
  static Object? _json(Object? value) => switch (value) {
    null || num() || bool() || String() => value,
    final DateTime time => time.toUtc().toIso8601String(),
    final Enum value => value.name,
    final BigInt number => '$number',
    final Duration duration => '${duration.inMicroseconds} microseconds',
    final Uint8List bytes =>
      '\\x${[for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0')].join()}',
    final Map<Object?, Object?> map => {
      for (final entry in map.entries) '${entry.key}': _json(entry.value),
    },
    final Iterable<Object?> list => [for (final item in list) _json(item)],
    _ => '$value',
  };
}

// A collection of children of an entity (a `@MappedCollection`), with the
// columns of the children's table that tie a child to its root.
final class _Collection {
  _Collection._(this.property, this.entity, this.reverseColumn, this.keyColumn);

  // The collection [property] of [root], its columns named by [naming] as
  // on the SQL path.
  factory _Collection.of(
    PersistentEntity<Object> root,
    PersistentProperty property,
    NamingStrategy naming,
  ) {
    final child = property.childEntity!;
    if (child.properties.any((p) => p.isMappedCollection)) {
      throw InvalidDataAccessApiUsageException(
        '${root.type}.${property.name}: the children ${child.type} have a '
        'collection of their own; the REST store reads one level of '
        'children, as the SQL path does',
      );
    }
    final keyed =
        property.type is MapType<Object?, Object?> ||
        property.type is ListType<Object?>;
    return _Collection._(
      property,
      child,
      naming.reverseColumnName(root.tableName, property.mappedCollection),
      keyed
          ? naming.keyColumnName(root.tableName, property.mappedCollection)
          : null,
    );
  }

  // The property of the root.
  final PersistentProperty property;

  // The children.
  final PersistentEntity<Object> entity;

  // The column of the children's table holding the root's id.
  final String reverseColumn;

  // The column holding a child's position (a list) or key (a map); null
  // for a set.
  final String? keyColumn;

  bool get isMap => property.type is MapType<Object?, Object?>;

  // The children embedded in a read of the root, under the name of the
  // property, through the foreign key of [reverseColumn]:
  // `lines:order_lines!order_id(*)`.
  String get embedded => embeddedWith('*');

  // The same with the [columns] of a child: `lines:order_lines!order_id(…)`.
  String embeddedWith(String columns) =>
      '${property.name}:${entity.tableName}!$reverseColumn($columns)';

  // The order of a list's children, by position; null for a map and a set.
  String? get ordering => keyColumn != null && !isMap ? '$keyColumn.asc' : null;
}

// The values of the REST API's rows: JSON, which the entity converter
// reads as it is.
final class _JsonValues implements ColumnValueReader {
  const _JsonValues();

  @override
  Object? fromDatabase(Object? value, TypeInfo<Object?> type) => value;
}

// A method of the store's own annotations, read once: what the store
// does for it.
sealed class _StoreMethod {
  const _StoreMethod();

  // Whether [annotation] is one of the store's.
  static bool runs(Object annotation) =>
      annotation is PostgrestQuery || annotation is PostgrestInsert;

  // The method [method], by its annotation.
  static _StoreMethod of(StoreQueryMethod method) =>
      switch (method.annotation) {
        final PostgrestInsert insert => _StoreInsert(insert),
        _ => _StoreQuery.of(method),
      };

  // The SpEL of its `:#{...}` places, in order.
  List<String> get expressions;

  // What [method] (named [where]) does wrong on [entity].
  List<String> problemsOf(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  );

  Future<List<Map<String, Object?>>> run(
    PostgrestDataStore store,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    required List<Object?> expressions,
    required StoreQueryWindow? window,
  });

  Future<int> count(
    PostgrestDataStore store,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    required List<Object?> expressions,
  });
}

// A `@PostgrestQuery` method read once: its text, its `@PostgrestUpdate`
// and what it does with the rows of its text ([operation]).
final class _StoreQuery extends _StoreMethod {
  _StoreQuery._(
    this.annotation,
    this.text,
    this.update,
    this.operation,
    this._kinds,
    this._updates,
  );

  factory _StoreQuery.of(StoreQueryMethod method) {
    final annotation = method.annotation as PostgrestQuery;
    final updates = [
      for (final part in method.parts)
        if (part is PostgrestUpdate) part,
    ];
    // Each is a kind of its own; more than one is a problem.
    final kinds = <_Operation>[
      if (annotation.count) const _Count(),
      if (annotation.exists) const _Exists(),
      if (annotation.delete) const _Delete(),
      if (updates.isNotEmpty) const _Update(),
    ];
    return _StoreQuery._(
      annotation,
      PostgrestQueryText.parse(annotation.value),
      updates.isEmpty ? null : PostgrestUpdateText.parse(updates.first.value),
      kinds.firstOrNull ?? const _Read(),
      kinds,
      updates.length,
    );
  }

  final PostgrestQuery annotation;
  final PostgrestQueryText text;
  final PostgrestUpdateText? update;
  final _Operation operation;
  final List<_Operation> _kinds;
  final int _updates;

  // The SpEL of the filters, then those of the change.
  @override
  List<String> get expressions => [
    ...text.expressions,
    ...?update?.expressions,
  ];

  @override
  List<String> problemsOf(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  ) {
    final parameters = [
      for (final name in method.parameters)
        if (name != method.pageable &&
            name != method.scrollPosition &&
            name != method.limit)
          name,
    ];
    final update = this.update;
    return [
      ...text.problemsFor(
        '$where: @${method.annotationName}',
        parameters,
        usedElsewhere: update?.usedOf(parameters) ?? const {},
      ),
      ...?update?.problemsFor('$where: @PostgrestUpdate', parameters),
      ...problems(where, method, entity),
    ];
  }

  @override
  Future<List<Map<String, Object?>>> run(
    PostgrestDataStore store,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    required List<Object?> expressions,
    required StoreQueryWindow? window,
  }) => operation.run(
    store,
    this,
    _callOf(method, entity, arguments, expressions),
    window,
  );

  @override
  Future<int> count(
    PostgrestDataStore store,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    required List<Object?> expressions,
  }) => store._counted(
    entity,
    PostgrestDataStore._withoutWindow(
      _callOf(method, entity, arguments, expressions).filters(store, this),
    ),
  );

  _StoreQueryCall _callOf(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments,
    List<Object?> expressions,
  ) => _StoreQueryCall(
    method,
    entity,
    where: '${method.name} (@${method.annotationName})',
    arguments: arguments,
    expressions: expressions,
    filterExpressions: text.expressions.length,
  );

  // What the method does wrong, beyond the mistakes of its texts.
  List<String> problems(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  ) {
    final problems = <String>[];
    void problem(String reason) => problems.add('$where: $reason');
    if (_kinds.length > 1) {
      problem(
        '${_kinds.map((k) => k.name).join(' and ')} on one method: a '
        '@PostgrestQuery reads, counts (count: true), tells whether a row '
        'matches (exists: true), deletes (delete: true) or changes '
        '(@PostgrestUpdate), one of them; keep one',
      );
    }
    if (_updates > 1) {
      problem(
        '$_updates @PostgrestUpdate on one method: it makes one change; '
        'keep one',
      );
    }
    operation.check(_Check(where, method, entity, this), problems.add);
    return problems;
  }
}

// What the checks of an operation look at.
final class _Check {
  _Check(this.where, this.method, this.entity, this.query);

  // The method, `Todos.unpin`.
  final String where;
  final StoreQueryMethod method;
  final PersistentEntity<Object> entity;
  final _StoreQuery query;

  // The method and its annotation: `Todos.unpin: @PostgrestQuery`.
  String get at => '$where: @${method.annotationName}';

  // The text's order and window, in the order of the text.
  List<String> get windowKeys => [
    for (final key in query.text.keys)
      if (const {'order', 'limit', 'offset'}.contains(key)) key,
  ];

  bool get returnsNothing => method.element == null;

  bool returnsOne(Type type) =>
      method.shape == QueryShape.single && method.element?.type == type;

  bool get returnsRows => method.shape == QueryShape.list;

  // Whether the rows are read into something else than the entity: a DTO
  // or a simple type.
  bool get readsDto =>
      returnsRows &&
      method.element != null &&
      method.element!.type != entity.type;

  // Adds to [problem] a `maxAffected` of a method that writes nothing.
  void noMaxAffected(void Function(String) problem) {
    if (query.annotation.maxAffected != null) {
      problem(
        '$at: maxAffected bounds a write (delete: true, or a '
        '@PostgrestUpdate), and this method ${query.operation.verb}: '
        'remove it',
      );
    }
  }
}

// The call of a `@PostgrestQuery` method: the arguments of its places,
// the values of its expressions.
final class _StoreQueryCall {
  _StoreQueryCall(
    this.method,
    this.entity, {
    required this.where,
    required this.arguments,
    required this.expressions,
    required this.filterExpressions,
  });

  final StoreQueryMethod method;
  final PersistentEntity<Object> entity;

  // The method in messages: `unpin (@PostgrestQuery)`.
  final String where;
  final Map<String, Object?> arguments;
  final List<Object?> expressions;

  // How many of [expressions] are the text's; the others the change's.
  final int filterExpressions;

  // The values of the text's expressions; the others are the change's.
  List<Object?> get _filterValues => expressions.length > filterExpressions
      ? expressions.sublist(0, filterExpressions)
      : expressions;

  // The query parameters of the text with the arguments in their places,
  // and the `limit` of the method's Limit.
  List<MapEntry<String, String>> filters(
    PostgrestDataStore store,
    _StoreQuery query,
  ) => [
    ...query.text.bind(
      arguments,
      store._query,
      where: where,
      entityName: entity.tableName,
      expressions: _filterValues,
    ),
    ?_limit,
  ];

  // `limit=<max>` of the argument of the method's Limit parameter; none
  // for a method without one, a null argument or `Limit.unlimited()`.
  MapEntry<String, String>? get _limit {
    final limit = switch (method.limit) {
      final name? => arguments[name],
      null => null,
    };
    if (limit is! Limit || limit.isUnlimited) {
      return null;
    }
    final max = limit.max;
    if (max < 0) {
      throw InvalidDataAccessApiUsageException(
        '$where: a Limit of $max rows: a limit is zero or more '
        '(Limit.unlimited() reads every row)',
      );
    }
    return MapEntry('limit', '$max');
  }

  // The places of the text whose value is an empty collection.
  List<String> emptyCollections(_StoreQuery query) =>
      query.text.emptyCollections(arguments, _filterValues);

  // The JSON object of the change [update]: its columns, or the object of
  // its one parameter.
  Map<String, Object?> change(
    PostgrestDataStore store,
    PostgrestUpdateText update,
  ) {
    if (update.object case final name?) {
      return store._patchOf(entity, arguments[name], where: where);
    }
    return update.bind(
      arguments,
      convert: (column, value) => store._changedValue(entity, column, value),
      expressions: expressions.length > filterExpressions
          ? expressions.sublist(filterExpressions)
          : const [],
    );
  }
}

// What a `@PostgrestQuery` does with the rows of its text: reads them,
// counts them, tells whether one exists, deletes or changes them.
sealed class _Operation {
  const _Operation();

  // Its name in messages: `count`, `delete`.
  String get name;

  // What the method does, after "this method": `reads`, `counts`.
  String get verb;

  // Adds to [problem] what [check]'s method does wrong for this kind.
  void check(_Check check, void Function(String) problem);

  Future<List<Map<String, Object?>>> run(
    PostgrestDataStore store,
    _StoreQuery query,
    _StoreQueryCall call,
    StoreQueryWindow? window,
  );
}

// A read: the rows, in the order and the window of the text or of the
// Pageable.
final class _Read extends _Operation {
  const _Read();

  @override
  String get name => 'a read';

  @override
  String get verb => 'reads';

  @override
  void check(_Check check, void Function(String) problem) {
    check.noMaxAffected(problem);
    if (check.method.limit case final limit?
        when check.query.text.keys.contains('limit')) {
      problem(
        "${check.at} has limit beside the Limit parameter '$limit', which "
        'says how many rows to read: remove limit from the text, or the '
        'Limit',
      );
    }
    if (check.method.scrollPosition case final position?
        when check.method.pageable == null) {
      final keys = check.query.text.keys;
      if (keys.contains('offset')) {
        problem(
          '${check.at} has offset beside the ScrollPosition parameter '
          "'$position', which says where the window starts: remove offset "
          'from the text',
        );
      }
      if (!keys.contains('order')) {
        problem(
          '${check.at} returns a Window and has no order: a keyset position '
          'continues after the sort keys of the last row, and an offset one '
          'needs the same order every time. Add order= to the text '
          '(order=created_at.desc, or order=id for the order of the ids)',
        );
      }
    }
    final pageable = check.method.pageable;
    if (pageable == null) {
      return;
    }
    for (final key in check.windowKeys) {
      problem(
        "${check.at} has $key beside the Pageable parameter '$pageable', "
        'which gives the order and the window: remove $key from the text, '
        'or the Pageable',
      );
    }
  }

  @override
  Future<List<Map<String, Object?>>> run(
    PostgrestDataStore store,
    _StoreQuery query,
    _StoreQueryCall call,
    StoreQueryWindow? window,
  ) => store._readStoreQuery(
    call.entity,
    call.filters(store, query),
    window,
    where: call.where,
  );
}

// Checks shared by a count and a test of existence: one result of
// [result], no window, no Pageable, no bound.
void _checkOneAnswer(
  _Check check,
  void Function(String) problem, {
  required String flag,
  required Type result,
  required String gives,
}) {
  check.noMaxAffected(problem);
  if (!check.returnsOne(result)) {
    problem(
      '${check.at}: $flag gives $gives: the method returns '
      'Future<$result>',
    );
  }
  if (check.windowKeys.isNotEmpty) {
    problem(
      '${check.at}: $flag reads every row the filters match: no order, '
      'limit or offset (it has ${check.windowKeys.join(', ')})',
    );
  }
  if (check.method.pageable case final pageable?) {
    problem(
      "${check.at}: $flag takes no Pageable ('$pageable'): it reads every "
      'row the filters match',
    );
  }
  if (check.method.limit case final limit?) {
    problem(
      "${check.at}: $flag takes no Limit ('$limit'): it reads every row "
      'the filters match',
    );
  }
}

// The query parameters of [filters] that read [entity] without needing
// rows: the text's select, else the id.
List<MapEntry<String, String>> _selecting(
  PostgrestDataStore store,
  PersistentEntity<Object> entity,
  List<MapEntry<String, String>> filters,
) => [
  ...filters,
  if (!filters.any((parameter) => parameter.key == 'select'))
    store._select(entity),
];

// `count: true`: the number of rows the filters match.
final class _Count extends _Operation {
  const _Count();

  @override
  String get name => 'count';

  @override
  String get verb => 'counts';

  @override
  void check(_Check check, void Function(String) problem) => _checkOneAnswer(
    check,
    problem,
    flag: 'count: true',
    result: int,
    gives: 'the number of rows the filters match',
  );

  @override
  Future<List<Map<String, Object?>>> run(
    PostgrestDataStore store,
    _StoreQuery query,
    _StoreQueryCall call,
    StoreQueryWindow? window,
  ) async => [
    {
      'count': await store._counted(
        call.entity,
        _selecting(store, call.entity, call.filters(store, query)),
      ),
    },
  ];
}

// `exists: true`: whether a row matches the filters.
final class _Exists extends _Operation {
  const _Exists();

  @override
  String get name => 'exists';

  @override
  String get verb => 'tells whether a row matches';

  @override
  void check(_Check check, void Function(String) problem) => _checkOneAnswer(
    check,
    problem,
    flag: 'exists: true',
    result: bool,
    gives: 'whether a row matches the filters',
  );

  @override
  Future<List<Map<String, Object?>>> run(
    PostgrestDataStore store,
    _StoreQuery query,
    _StoreQueryCall call,
    StoreQueryWindow? window,
  ) async {
    final rows = await store._rows(
      HttpMethod.get,
      call.entity,
      query: [
        ..._selecting(store, call.entity, call.filters(store, query)),
        const MapEntry('limit', '1'),
      ],
    );
    return [
      {'exists': rows.isNotEmpty},
    ];
  }
}

// What a write returns, by the method's type, and the preference that
// asks the REST API for it.
enum _WriteResult {
  // `Future<void>`: nothing.
  nothing('return=minimal'),

  // `Future<int>`: the number of rows changed, in Content-Range.
  count('return=minimal, count=exact'),

  // `Future<List<T>>`: the rows.
  rows('return=representation');

  _WriteResult(this.prefer);

  final String prefer;

  static _WriteResult of(StoreQueryMethod method) => method.element == null
      ? nothing
      : method.shape == QueryShape.single
      ? count
      : rows;
}

// A write: a DELETE or a PATCH of the rows the filters match.
sealed class _Write extends _Operation {
  const _Write();

  HttpMethod get httpMethod;

  // What it does to a row, after "it would": `delete`, `change`.
  String get act;

  // The body of the request; null for none.
  Object? body(
    PostgrestDataStore store,
    _StoreQuery query,
    _StoreQueryCall call,
  );

  @override
  void check(_Check check, void Function(String) problem) {
    final at = check.at;
    final keys = check.query.text.keys;
    final maxAffected = check.query.annotation.maxAffected;
    if (check.query.text.filters.isEmpty) {
      problem(
        '$at: $name needs a filter, and the text has none: it would $act '
        'every row of the table. Write the filter of the rows to $act '
        '(id=eq.:id)',
      );
    }
    // PostgREST (16.5, as Supabase runs it) leaves order and limit out of
    // a write, so a "limited" write would change every row the filters
    // match.
    if (check.windowKeys.isNotEmpty) {
      problem(
        '$at: a write takes no order, limit or offset (it has '
        '${check.windowKeys.join(', ')}): the REST API leaves them out of a '
        'DELETE or a PATCH and would $act every row the filters match. '
        'Narrow the filters, or bound the write with maxAffected: n, which '
        'fails and changes nothing when more rows match',
      );
    }
    if (keys.contains('select') && !check.readsDto) {
      problem(
        '$at: select in a write reads the rows it returns into a class of '
        'yours: return Future<List<T>> of that class, or remove select (the '
        'entity comes back whole)',
      );
    }
    if (check.method.pageable case final pageable?) {
      problem(
        "$at: a write takes no Pageable ('$pageable'): it changes every row "
        'its filters match (maxAffected bounds how many)',
      );
    }
    if (check.method.limit case final limit?) {
      problem(
        "$at: a write takes no Limit ('$limit'): it changes every row its "
        'filters match (maxAffected bounds how many)',
      );
    }
    if (!check.returnsNothing && !check.returnsOne(int) && !check.returnsRows) {
      problem(
        '$at: a write returns Future<void> (nothing), Future<int> (the '
        'number of rows changed) or Future<List<T>> (the rows)',
      );
    }
    if (maxAffected != null && maxAffected < 1) {
      problem('$at: maxAffected is $maxAffected: a bound is one row or more');
    }
  }

  @override
  Future<List<Map<String, Object?>>> run(
    PostgrestDataStore store,
    _StoreQuery query,
    _StoreQueryCall call,
    StoreQueryWindow? window,
  ) async {
    // A filter of no row in a write is a caller's mistake, refused before
    // a request rather than sent (`in.()`).
    final empty = call.emptyCollections(query);
    if (empty.isNotEmpty) {
      throw InvalidDataAccessApiUsageException(
        '${call.where}: the value of ${empty.join(', ')} is empty, so the '
        'filter would match no row: a write of no row is refused rather than '
        'sent; check the collection before the call',
      );
    }
    final result = _WriteResult.of(call.method);
    final maxAffected = query.annotation.maxAffected;
    final response = await store._send(
      httpMethod,
      call.entity,
      query: call.filters(store, query),
      json: body(store, query, call),
      prefer: [
        result.prefer,
        if (maxAffected != null) 'handling=strict, max-affected=$maxAffected',
      ].join(', '),
    );
    final table = call.entity.tableName;
    return switch (result) {
      _WriteResult.nothing => const [],
      _WriteResult.count => [
        {'count': PostgrestDataStore._totalOf(response, table)},
      ],
      _WriteResult.rows => PostgrestDataStore._rowsOf(response, table),
    };
  }
}

// `delete: true`: a DELETE of the rows the filters match.
final class _Delete extends _Write {
  const _Delete();

  @override
  String get name => 'delete';

  @override
  String get verb => 'deletes';

  @override
  String get act => 'delete';

  @override
  HttpMethod get httpMethod => HttpMethod.delete;

  @override
  Object? body(
    PostgrestDataStore store,
    _StoreQuery query,
    _StoreQueryCall call,
  ) => null;

  @override
  void check(_Check check, void Function(String) problem) {
    super.check(check, problem);
    if (check.entity.properties.any((p) => p.isMappedCollection)) {
      problem(
        '${check.at}: ${check.entity.type} has a @MappedCollection: '
        'a root and its children are deleted together, in a transaction, '
        "and every call of the database's REST API is a transaction of its "
        'own. Delete the aggregate in one database function called with '
        '@Procedure, or use the SQL path (spring.supabase.db.url)',
      );
    }
  }
}

// `@PostgrestUpdate`: a PATCH of the rows the filters match.
final class _Update extends _Write {
  const _Update();

  @override
  String get name => '@PostgrestUpdate';

  @override
  String get verb => 'changes';

  @override
  String get act => 'change';

  @override
  HttpMethod get httpMethod => HttpMethod.patch;

  @override
  Object? body(
    PostgrestDataStore store,
    _StoreQuery query,
    _StoreQueryCall call,
  ) => call.change(store, query.update!);

  @override
  void check(_Check check, void Function(String) problem) {
    super.check(check, problem);
    final entity = check.entity;
    final name = '${entity.type}';
    final columns = [for (final p in entity.columns) p.columnName];
    if (entity.versionProperty case final version?) {
      problem(
        '${check.where}: @PostgrestUpdate changes $name, which has @Version '
        '(${version.name}): the change cannot say version = version + 1, so '
        'the optimistic lock would be bypassed. Change it with save, or in '
        'a database function called with @Procedure',
      );
    }
    for (final column in check.query.update?.columns ?? const <String>[]) {
      if (columns.contains(column)) {
        continue;
      }
      if (entity.properties.any(
        (p) => p.isMappedCollection && p.name == column,
      )) {
        problem(
          '${check.where}: @PostgrestUpdate sets $column, a '
          '@MappedCollection of $name: a change through the REST API '
          "changes only the root's columns; change the children in a "
          'database function called with @Procedure',
        );
        continue;
      }
      problem(
        '${check.where}: @PostgrestUpdate sets the column $column, which '
        '$name has no property for (its columns: ${columns.join(', ')})',
      );
    }
  }
}

// A `@PostgrestInsert` method: one `POST` of the rows of its entities,
// skipping or merging those whose key is already there.
final class _StoreInsert extends _StoreMethod {
  const _StoreInsert(this.annotation);

  final PostgrestInsert annotation;

  bool get _merges => annotation.duplicates == Duplicates.merge;

  @override
  List<String> get expressions => const [];

  @override
  List<String> problemsOf(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  ) => _insertProblems(
    '$where: @PostgrestInsert',
    annotation,
    entity,
    parts: [for (final part in method.parts) '${part.runtimeType}'],
  );

  @override
  Future<List<Map<String, Object?>>> run(
    PostgrestDataStore store,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    required List<Object?> expressions,
    required StoreQueryWindow? window,
  }) async {
    final where = '${method.name} (@PostgrestInsert)';
    final problems = _insertProblems(where, annotation, entity);
    if (problems.isNotEmpty) {
      throw InvalidDataAccessApiUsageException(problems.join('; '));
    }
    final given = arguments[method.inserts];
    final instances = given is Iterable<Object?> ? given.toList() : [given];
    if (instances.isEmpty) {
      return const [];
    }
    final rows = [
      for (final instance in instances)
        store._insertedRow(
          entity,
          instance ??
              (throw InvalidDataAccessApiUsageException(
                '$where: a null among the rows to insert',
              )),
        ),
    ];
    if (_merges) {
      _checkMerge(where, entity, rows);
    }
    // The columns of the rows, in the entity's order: a row without one of
    // them (an id the database gives) gets the column's default.
    final columns = [
      for (final property in entity.columns)
        if (rows.any((row) => row.containsKey(property.columnName)))
          property.columnName,
    ];
    final onConflict = annotation.onConflict;
    try {
      final response = await store._send(
        HttpMethod.post,
        entity,
        query: [
          if (onConflict.isNotEmpty)
            MapEntry('on_conflict', onConflict.join(',')),
          MapEntry('columns', columns.join(',')),
        ],
        json: PostgrestDataStore._json(rows),
        prefer:
            'return=representation, '
            'resolution=${_merges ? 'merge' : 'ignore'}-duplicates, '
            'missing=default',
      );
      return PostgrestDataStore._rowsOf(response, entity.tableName);
    } on PermissionDeniedDataAccessException catch (error) {
      if (!_merges) {
        rethrow;
      }
      throw PermissionDeniedDataAccessException(
        '${error.message} (@PostgrestInsert merges: a row already there is '
        'updated, so the caller needs the grant of update on '
        '${entity.tableName} and a policy of update that lets it change '
        'that row; to leave the rows already there as they are, use '
        'Duplicates.ignore)',
        cause: error,
      );
    }
  }

  // A merge sends every column of its rows into the rows already there:
  // never an id on another key, never one key twice.
  void _checkMerge(
    String where,
    PersistentEntity<Object> entity,
    List<Map<String, Object?>> rows,
  ) {
    final onConflict = annotation.onConflict;
    final id = entity.idProperty?.columnName;
    if (id != null && !onConflict.contains(id)) {
      for (final (index, row) in rows.indexed) {
        if (row.containsKey(id)) {
          throw InvalidDataAccessApiUsageException(
            '$where: the row at $index has an id ($id), and a merge on '
            '${onConflict.join(', ')} sets every column it sends: the row '
            'already there would take that id. Leave the id null for the '
            "database to give, or merge on the id (onConflict: ['$id'])",
          );
        }
      }
    }
    final first = <String, int>{};
    for (final (index, row) in rows.indexed) {
      final key = jsonEncode([
        for (final column in onConflict) PostgrestDataStore._json(row[column]),
      ]);
      if (first[key] case final earlier?) {
        throw InvalidDataAccessApiUsageException(
          '$where: the rows at $earlier and $index have the same '
          '${onConflict.join(', ')}: a merge cannot change one row twice '
          'in one request; send one of them',
        );
      }
      first[key] = index;
    }
  }

  @override
  Future<int> count(
    PostgrestDataStore store,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    required List<Object?> expressions,
  }) => throw InvalidDataAccessApiUsageException(
    '${method.name} (@PostgrestInsert) inserts: it has no rows to count',
  );
}

// What the `@PostgrestInsert` [annotation] gets wrong on [entity], each a
// sentence after [at] (`Readings.insertNew: @PostgrestInsert`): an
// `onConflict` column the entity does not have (with the property's
// column when it names a property) or names twice, a merge without
// `onConflict`, a merge into an entity with `@Version`, `@CreatedDate`
// or `@CreatedBy`, or whose id is always set while the merge is on other
// columns, an insert of an aggregate root, and the annotations [parts]
// beside it (`@PostgrestUpdate`). The build says the same.
List<String> _insertProblems(
  String at,
  PostgrestInsert annotation,
  PersistentEntity<Object> entity, {
  List<String> parts = const [],
}) {
  final problems = <String>[];
  void problem(String reason) => problems.add('$at $reason');
  final name = '${entity.type}';
  final onConflict = annotation.onConflict;
  final columns = [for (final p in entity.columns) p.columnName];
  for (final part in parts) {
    problem(
      'inserts rows, and @$part changes the rows of a @PostgrestQuery: '
      'remove @$part',
    );
  }
  if (entity.properties.any((p) => p.isMappedCollection)) {
    problem(
      'inserts $name, which has a @MappedCollection: a root and its '
      'children are written together, in a transaction, and every call of '
      "the database's REST API is a transaction of its own. Write the "
      'aggregate in one database function called with @Procedure, or use '
      'the SQL path (spring.supabase.db.url)',
    );
  }
  final seen = <String>{};
  for (final column in onConflict) {
    if (!seen.add(column)) {
      problem('names the column $column twice in onConflict');
      continue;
    }
    if (columns.contains(column)) {
      continue;
    }
    final property = entity.columns.where((p) => p.name == column).firstOrNull;
    problem(
      property != null
          ? 'names $column in onConflict, the property of the column '
                '${property.columnName}: onConflict names columns, as the '
                'REST API does (its columns: ${columns.join(', ')})'
          : 'names the column $column in onConflict, which $name has no '
                'property for (its columns: ${columns.join(', ')})',
    );
  }
  if (annotation.duplicates == Duplicates.merge) {
    problems.addAll(_mergeProblems(at, annotation, entity));
  }
  return problems;
}

// What a merge of [annotation] into [entity] gets wrong.
List<String> _mergeProblems(
  String at,
  PostgrestInsert annotation,
  PersistentEntity<Object> entity,
) {
  final name = '${entity.type}';
  final onConflict = annotation.onConflict;
  final created = [
    for (final property in entity.columns)
      if (_creation[property.audit] case final annotation?)
        '@$annotation (${property.name})',
  ];
  final id = entity.idProperty;
  final problems = <String>[];
  void problem(String reason) => problems.add('$at $reason');
  if (onConflict.isEmpty) {
    problem(
      'merges without onConflict: name the columns a row already there is '
      "found by (onConflict: ['id']), those of a unique constraint or of the "
      'primary key',
    );
  }
  if (entity.versionProperty case final version?) {
    problem(
      'merges into $name, which has @Version (${version.name}): the merge '
      'cannot say version = version + 1, so the optimistic lock would be '
      'bypassed. Skip the rows already there (Duplicates.ignore), or change '
      'them with save',
    );
  }
  if (created.isNotEmpty) {
    problem(
      'merges into $name, which has ${created.join(' and ')}: a merge sets '
      'every column it sends, so a row already there would lose when and by '
      'whom it was created. Skip the rows already there (Duplicates.ignore), '
      'or change them with save or @PostgrestUpdate',
    );
  }
  if (id != null &&
      onConflict.isNotEmpty &&
      !onConflict.contains(id.columnName) &&
      !id.type.nullable) {
    problem(
      'merges on ${onConflict.join(', ')}, and the id of $name (${id.name}) '
      'is always set: a merge sets every column it sends, so the row '
      "already there would take the new row's id. Merge on the id "
      "(onConflict: ['${id.columnName}']), or make the id nullable for the "
      'database to give it',
    );
  }
  return problems;
}

// The annotations of the audit kinds a merge would overwrite.
const Map<AuditKind, String> _creation = {
  AuditKind.createdDate: 'CreatedDate',
  AuditKind.createdBy: 'CreatedBy',
};
