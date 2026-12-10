import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_criteria.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_query.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_query_text.dart';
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
///   derived query has no word for.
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
        StoreQueryDataStore,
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

  // The text of each `@PostgrestQuery` method, read once.
  final _texts = Map<StoreQueryMethod, PostgrestQueryText>.identity();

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
    final row = converter.write(entity, instance);
    final id = entity.idProperty;
    if (id != null && row[id.columnName] == null) {
      // The database generates it (an identity column, a default).
      row.remove(id.columnName);
    }
    if (entity.versionProperty case final version?) {
      row[version.columnName] = _firstVersion(version);
    }
    final rows = await _rows(
      HttpMethod.post,
      entity,
      json: _json(row),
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
  }) async {
    // A GET of no row, not a HEAD: the count is in the same header, and
    // a connection is not closed under the next call, as some servers
    // and proxies do after answering a HEAD.
    final response = await _send(
      HttpMethod.get,
      entity,
      query: [
        ..._query.filters(entity, criteria),
        _select(entity),
        const MapEntry('limit', '0'),
      ],
      prefer: 'count=exact',
    );
    // `0-24/3573`, or `*/0` for no row.
    final range = response.headers[HttpHeaders.contentRangeHeader] ?? '';
    final total = int.tryParse(range.substring(range.indexOf('/') + 1));
    if (total == null) {
      throw DataAccessResourceFailureException(
        'The count of ${entity.tableName} did not come back '
        '(Content-Range: "$range")',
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

  /// Whether [method] is a `@PostgrestQuery`.
  @override
  bool runsStoreQuery(StoreQueryMethod method) =>
      method.annotation is PostgrestQuery;

  /// The mistakes of the text of the `@PostgrestQuery` [method]: its own
  /// (a bracket not closed, a parameter without a value, a `:name` in
  /// `select` or where no value goes, a `#{...}` other than
  /// `#{#entityName}`), a `:name` that names no parameter, a parameter it
  /// leaves out.
  @override
  List<String> storeQueryProblems(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  ) => _textOf(
    method,
  ).problemsFor('$where: @${method.annotationName}', method.parameters);

  /// The SpEL of the `:#{...}` places of the text of the `@PostgrestQuery`
  /// [method], in its order.
  @override
  List<String> storeQueryExpressions(StoreQueryMethod method) =>
      _textOf(method).expressions;

  /// The rows the text of the `@PostgrestQuery` [method] reads from the
  /// table of [entity], with the [arguments] in place of their `:name`,
  /// the values of the [expressions] in place of their `:#{...}` and the
  /// table in place of `#{#entityName}`; an answer cut at [maxRows] is
  /// read on, up to the text's `limit`.
  @override
  Future<List<Map<String, Object?>>> runStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
  }) {
    final where = '${method.name} (@${method.annotationName})';
    final query = <MapEntry<String, String>>[];
    String? order;
    int? offset;
    int? limit;
    int number(String key, String value) =>
        int.tryParse(value) ??
        (throw InvalidDataAccessApiUsageException(
          '$where: $key is "$value", not a number of rows',
        ));
    for (final parameter in _textOf(method).bind(
      arguments,
      _query,
      where: where,
      entityName: entity.tableName,
      expressions: expressions,
    )) {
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
    return _readOn(
      entity,
      query,
      order: order,
      first: offset ?? 0,
      limit: limit,
    );
  }

  PostgrestQueryText _textOf(StoreQueryMethod method) => _texts.putIfAbsent(
    method,
    () => PostgrestQueryText.parse((method.annotation as PostgrestQuery).value),
  );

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
  static Object? _answer(HttpResponse response, String what) {
    if (response.bodyBytes.isEmpty) {
      return null;
    }
    try {
      return jsonDecode(response.bodyText);
    } on FormatException {
      final type = response.headers.contentType ?? 'no Content-Type';
      throw _unreadable(
        response,
        what,
        'a body that is not JSON ($type, ${response.bodyBytes.length} bytes)',
      );
    }
  }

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
              'an array holding ${_kindOf(row)} where it gives rows',
            ),
      ],
      final Map<String, Object?> row => [row],
      final other => throw _unreadable(
        response,
        what,
        '${_kindOf(other)} where it gives rows',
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
    '$what: the REST API answered ${response.statusCode.value} with '
    '$answered, which is no answer of PostgREST: a page that answered in '
    "its place (is spring.supabase.url the project's URL? a proxy "
    'between?) or a body cut short',
  );

  static String _kindOf(Object? json) => switch (json) {
    null => 'null',
    bool() => 'true or false',
    num() => 'a number',
    String() => 'a string',
    List() => 'an array',
    _ => 'an object',
  };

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
