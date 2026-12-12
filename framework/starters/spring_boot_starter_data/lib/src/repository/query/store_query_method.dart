import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/exceptions.dart';
import 'package:spring_boot_starter_data/src/mapping/entity_converter.dart';
import 'package:spring_boot_starter_data/src/mapping/mapping_context.dart';
import 'package:spring_boot_starter_data/src/mapping/persistent_entity.dart';
import 'package:spring_boot_starter_data/src/repository/page.dart';
import 'package:spring_boot_starter_data/src/repository/query/query_method.dart';
import 'package:spring_boot_starter_data/src/repository/query/query_result_mapper.dart';
import 'package:spring_boot_starter_data/src/repository/query/result_shaper.dart';
import 'package:spring_boot_starter_data/src/repository/query/scroll_query.dart';
import 'package:spring_boot_starter_data/src/repository/scroll.dart';
import 'package:spring_boot_starter_data/src/store/data_store.dart';
import 'package:spring_boot_starter_data/src/store/function_data_store.dart';
import 'package:spring_boot_starter_data/src/store/store_query_data_store.dart';

/// What the run time needs to know of a method annotated with a store's
/// own query annotation (one that carries `@QueryAnnotation`): the
/// annotation, the store that runs it, the parameters, the shape of the
/// result.
///
/// The build writes one for each such method of a repository and hands
/// them to `RepositoryFactory.operations` as its `storeQueries`; the
/// generated method calls `RepositoryOperations.storeQuery` (or
/// `storeQueryStream`) with it.
///
/// ```dart
/// // For: @PostgrestQuery('select=*&tag=eq.:tag')
/// //      Future<List<Note>> byTag(String tag);
/// static const _byTag = StoreQueryMethod(
///   r'byTag',
///   PostgrestQuery(r'select=*&tag=eq.:tag'),
///   store: r'supabase',
///   annotationName: r'PostgrestQuery',
///   parameters: [r'tag'],
///   element: ClassType<Note>(),
/// );
///
/// // For: @PostgrestQuery('tag=eq.:tag')
/// //      Future<Page<Note>> byTagPaged(String tag, Pageable page);
/// static const _byTagPaged = StoreQueryMethod(
///   r'byTagPaged',
///   PostgrestQuery(r'tag=eq.:tag'),
///   store: r'supabase',
///   annotationName: r'PostgrestQuery',
///   parameters: [r'tag', r'page'],
///   shape: QueryShape.page,
///   element: ClassType<Note>(),
///   pageable: r'page',
/// );
///
/// // For: @PostgrestQuery('select=*&tag=eq.:#{#tag.name}')
/// //      Future<List<Note>> byKind(Tag tag);
/// static final _byKind = StoreQueryMethod(
///   r'byKind',
///   const PostgrestQuery(r'select=*&tag=eq.:#{#tag.name}'),
///   store: r'supabase',
///   annotationName: r'PostgrestQuery',
///   parameters: const [r'tag'],
///   element: const ClassType<Note>(),
///   expressions: [(input) => (input.arguments[0] as Tag).name],
/// );
/// ```
///
/// Spring (Java): the `QueryMethod` a store module's `RepositoryQuery` is
/// made from.
final class StoreQueryMethod {
  /// The method [name] annotated with [annotation], which the store
  /// [store] runs; [annotationName] names the annotation's class in
  /// messages.
  ///
  /// [parameters] are the names of the method's parameters, in order.
  /// [shape] is the shape of the result (`list`, `set`, `stream` or
  /// `single`) and [element] the type of what one row becomes (the type
  /// itself for a single result); a method that returns nothing
  /// (`Future<void>`) has no [element]. [expressions] are those of the
  /// text's `:#{...}` places the build compiled (functions of
  /// `QueryExpressionContext.input`, or written by hand); when one throws,
  /// the interpreter evaluates the text, and its value or its error is
  /// the answer. [extensionIds] are the ids of the
  /// `EvaluationContextExtension`s they read. [parts] are the store's
  /// annotations that complete [annotation] on the method
  /// (`@QueryAnnotationPart`), [pageable] the name of the parameter that
  /// is a `Pageable`, [scrollPosition] the one that is a `ScrollPosition`,
  /// [limit] the one that is a `Limit`.
  const StoreQueryMethod(
    this.name,
    this.annotation, {
    required this.store,
    required this.annotationName,
    this.parameters = const [],
    this.shape = QueryShape.list,
    this.element,
    this.expressions = const [],
    this.extensionIds = const {},
    this.parts = const [],
    this.pageable,
    this.scrollPosition,
    this.limit,
    this.inserts,
  });

  /// The name of the method.
  final String name;

  /// The store's annotation, as the method carries it.
  final Object annotation;

  /// The name of the store that runs it (`@QueryAnnotation`'s).
  final String store;

  /// The name of the annotation's class, for messages: `PostgrestQuery`.
  final String annotationName;

  /// The names of the parameters, in order.
  final List<String> parameters;

  /// The shape of the result.
  final QueryShape shape;

  /// The type of what one row becomes; null for a method that returns
  /// nothing.
  final TypeInfo<Object?>? element;

  /// One for each `:#{...}` place of the text, in its order
  /// (`StoreQueryDataStore.storeQueryExpressions`): the expression the
  /// build compiled to a function, or null for one the starter interprets;
  /// empty when the build compiled none.
  final List<CompiledExpressionFunction?> expressions;

  /// The ids of the `EvaluationContextExtension`s [expressions] read: the
  /// startup checks fail the start of an application that has none of one
  /// of them.
  final Set<String> extensionIds;

  /// The store's annotations that complete [annotation] on the method, in
  /// the order the method carries them: the Supabase starter's
  /// `@PostgrestUpdate`, the change of the rows of its `@PostgrestQuery`.
  final List<Object> parts;

  /// The name of the parameter that is a `Pageable` (one of [parameters]),
  /// null for none: its order and window are added to the query
  /// (`StoreQueryWindow`), a `Page` counts the rows of the query without
  /// them (`StoreQueryDataStore.countStoreQuery`), a `Slice` reads one row
  /// more. It is no argument of the text.
  final String? pageable;

  /// The name of the parameter that is a `ScrollPosition` (one of
  /// [parameters]) of a method that returns a `Window` ([QueryShape.window]),
  /// null for none: the window is read at it, in the order and of the size
  /// of the text (`ScrollingStoreQueryDataStore`), or of the [pageable]
  /// beside it. It is no argument of the text.
  ///
  /// A method that returns a `Window` and takes a [pageable] but no
  /// `ScrollPosition` reads its window at the page's offset
  /// (`Pageable.toScrollPosition`), of the page's size and in its order,
  /// as Spring Data does.
  final String? scrollPosition;

  /// The name of the parameter that is a `Limit` (one of [parameters]),
  /// null for none: the most rows the query reads, which the store adds to
  /// its text as it would a limit of its own (the `limit=` of the
  /// Supabase starter's `@PostgrestQuery`; a `null` or
  /// `Limit.unlimited()` adds none), and so the size of the windows of a
  /// `Window`. It is no argument of the text, and never stands beside a
  /// [pageable], which has a size of its own.
  final String? limit;

  /// The name of the parameter whose aggregates the method inserts (one
  /// of [parameters]: one aggregate, or an `Iterable` of them); null for a
  /// method that runs a query of rows.
  ///
  /// The repository runs the steps of an insert on each aggregate before
  /// the store gets them (the `BeforeConvert` event and callbacks, the
  /// auditing, the `BeforeSave` event, the id of a `@Sequence`, the
  /// `BeforeSave` callbacks), the store writes them all in one request
  /// and answers the rows it wrote, which may be fewer (a row already
  /// there is skipped), and each of those becomes an aggregate with the
  /// `AfterSave` event and callbacks. No aggregate is no request. The
  /// method returns nothing, the aggregates written (`List<T>`, or `T?`
  /// for one: null when it was not written), how many were written
  /// (`int`) or whether any was (`bool`).
  final String? inserts;

  @override
  String toString() => 'StoreQueryMethod($name)';
}

/// Runs a repository method's store query: the store's own text, given to
/// the store with the method's arguments by the names of its parameters,
/// its rows read as the rows of a `@Query` are (the same
/// [QueryResultMapper]).
///
/// What depends on the run time is checked when the repository is created
/// ([compile]) and reported with its other problems: the repository's
/// store runs the annotation, the store finds nothing wrong with the
/// method, the result can be built from rows, a `Page` or a `Slice` has a
/// `Pageable` parameter, the expressions the build did not compile parse.
///
/// A `Pageable` parameter ([StoreQueryMethod.pageable]) gives the store
/// the order and the window of its rows ([StoreQueryWindow]); a `Page`
/// asks the store for the count of the rows without them as well, a
/// `Slice` for one row more than its size, as the derived finds do. A
/// `Window` is read at a `ScrollPosition` parameter, or at the offset of
/// the `Pageable` (of its size, in its order); a `Limit` parameter is the
/// store's to add to its text ([StoreQueryMethod.limit]).
///
/// The `:#{...}` expressions of the text are evaluated here, at each call,
/// as those of a `@Query` are: the method's arguments are `#p0`, `#a0` and
/// `#name`, `#entityName` is the entity's table as the store names it,
/// `@name` is a bean; the store gets their values in the order of its
/// places.
///
/// A method that inserts ([StoreQueryMethod.inserts]) gives the store its
/// aggregates, after the repository's steps of an insert, and reads the
/// rows the store answers as the aggregates written ([insert]); what it
/// returns of them is [inserted].
///
/// Spring (Java): a store module's `RepositoryQuery`
/// (`StringBasedMongoQuery` for the `@Query` of Spring Data MongoDB).
final class StoreQuery {
  StoreQuery._(
    this._where,
    this._store,
    this._entity,
    this._method,
    this._result,
    this._translateError,
    this._expressions,
    this._converter, [
    this._aggregates,
    this._insertResult,
  ]);

  static final _parser = SpelExpressionParser();

  /// Compiles the store query of [method] on [entity] for [store], or
  /// returns null after adding to [problems] every mistake found.
  ///
  /// [translateError] wraps what a stream fails with in a
  /// `DataAccessException`; [introspector] and [mappingContext] describe
  /// the classes the rows become; [beanFactory], [environment] and
  /// [extensions] are what the text's expressions read (`@clock`,
  /// `@environment`, Spring Security's `principal`). [aggregate] is the
  /// type of [entity], which the rows of a method that inserts become.
  static StoreQuery? compile({
    required String typeName,
    required StoreQueryMethod method,
    required PersistentEntity<Object> entity,
    required DataStore store,
    required EntityConverter converter,
    required DataAccessException Function(Object error) translateError,
    required List<String> problems,
    Introspector? introspector,
    RelationalMappingContext? mappingContext,
    BeanFactory? beanFactory,
    Environment? environment,
    List<EvaluationContextExtension> extensions = const [],
    TypeInfo<Object?>? aggregate,
  }) {
    final where = '$typeName.${method.name}';
    if (store is! StoreQueryDataStore || !store.runsStoreQuery(method)) {
      problems.add(
        '$where: @${method.annotationName} is a query of the ${method.store} '
        'store, and $typeName is on the ${store.name} store: put the '
        "repository on that store (@UseStore('${method.store}')), or write "
        'the query for this one (@Query, a derived query)',
      );
      return null;
    }
    final before = problems.length;
    if ((method.shape == QueryShape.page || method.shape == QueryShape.slice) &&
        method.pageable == null) {
      problems.add(
        '$where: @${method.annotationName} returns a ${method.shape.name} '
        'without a Pageable parameter: add one, or return a List and give '
        'the query its window',
      );
    }
    if (method.pageable case final pageable?
        when !method.parameters.contains(pageable)) {
      problems.add(
        "$where: the Pageable parameter '$pageable' is no parameter of the "
        'method',
      );
    }
    _scrollProblems(where, method, store, problems);
    final reader = switch (store) {
      final RowReadingDataStore reading => reading.valueReader,
      _ => null,
    };
    final result = QueryResultMapper.of(
      where: where,
      element: method.element,
      entity: entity,
      converter: converter,
      introspector: introspector ?? converter.introspector,
      problems: problems,
      reader: reader,
      mappingContext: mappingContext,
    );
    if (method.shape == QueryShape.window &&
        result.kind == QueryResultKind.scalar) {
      problems.add(
        '$where: a Window of ${method.element} reads one column, and the '
        'positions of a window need the columns of its keys too: return a '
        'Window of ${entity.introspection.className}, or of a class of '
        'yours that takes the columns',
      );
    }
    final insertResult = method.inserts == null
        ? null
        : _InsertResult.of(where, method, entity, problems);
    final aggregates = insertResult == null
        ? null
        : QueryResultMapper.of(
            where: where,
            element: aggregate ?? method.element,
            entity: entity,
            converter: converter,
            introspector: introspector ?? converter.introspector,
            problems: problems,
            reader: reader,
            mappingContext: mappingContext,
          );
    problems.addAll(store.storeQueryProblems(where, method, entity));
    if (problems.length > before) {
      return null;
    }
    final sources = store.storeQueryExpressions(method);
    final compiled = method.expressions;
    if (compiled.isNotEmpty && compiled.length != sources.length) {
      problems.add(
        '$where: the method has ${compiled.length} compiled expression(s) '
        'for ${sources.length} `:#{...}` place(s)',
      );
      return null;
    }
    final expressions = <_Expression>[];
    for (final (index, source) in sources.indexed) {
      if (index < compiled.length && compiled[index] != null) {
        expressions.add(_Expression(source, compiled: compiled[index]));
        continue;
      }
      try {
        expressions.add(
          _Expression(source, parsed: _parser.parseExpression(source)),
        );
      } on Object catch (error) {
        problems.add('$where: the expression :#{$source} is invalid: $error');
      }
    }
    if (problems.length > before) {
      return null;
    }
    return StoreQuery._(
      where,
      store,
      entity,
      method,
      result,
      translateError,
      _Expressions(
        expressions,
        QueryExpressionContext(
          entityName: entity.tableName,
          methodName: method.name,
          beanFactory: beanFactory,
          environment: environment,
          extensions: extensions,
        ),
        introspector ?? converter.introspector,
      ),
      converter,
      aggregates,
      insertResult,
    );
  }

  // Adds to [problems] what is wrong with the scroll and the limit of
  // [method]: a Window with neither a ScrollPosition nor a Pageable, a
  // ScrollPosition for another result, a Limit beside a Pageable, a store
  // that cannot scroll its queries.
  static void _scrollProblems(
    String where,
    StoreQueryMethod method,
    DataStore store,
    List<String> problems,
  ) {
    final position = method.scrollPosition;
    final pageable = method.pageable;
    final window = method.shape == QueryShape.window;
    if (window && position == null && pageable == null) {
      problems.add(
        '$where: @${method.annotationName} returns a Window without a '
        'ScrollPosition or a Pageable parameter: add one '
        '(ScrollPosition.keyset() reads the first window, a Pageable the '
        'window of a page), or return a List',
      );
    }
    if (method.limit case final limit?) {
      if (!method.parameters.contains(limit)) {
        problems.add(
          "$where: the Limit parameter '$limit' is no parameter of the "
          'method',
        );
      }
      if (pageable != null) {
        problems.add(
          "$where: the Limit '$limit' and the Pageable '$pageable' both "
          'cut the rows, and a Pageable already has a size: remove the '
          'Limit, or the Pageable',
        );
      }
    }
    if (window && store is! ScrollingStoreQueryDataStore) {
      problems.add(
        '$where: the ${store.name} store cannot scroll the rows of its '
        'queries: return a List (with a window of the text), or use a '
        'derived query (findFirst20ByOrderByCreatedAtDesc)',
      );
    }
    if (position == null) {
      return;
    }
    if (!window) {
      problems.add(
        "$where: the ScrollPosition parameter '$position' scrolls a "
        'Window, and the method returns '
        '${method.element == null ? 'nothing' : 'a ${method.shape.name}'}: '
        'return a Window, or remove the parameter',
      );
    }
    if (!method.parameters.contains(position)) {
      problems.add(
        "$where: the ScrollPosition parameter '$position' is no parameter "
        'of the method',
      );
    }
  }

  final String _where;
  final StoreQueryDataStore _store;
  final PersistentEntity<Object> _entity;
  final StoreQueryMethod _method;
  final QueryResultMapper _result;
  final DataAccessException Function(Object error) _translateError;
  final _Expressions _expressions;
  final EntityConverter _converter;
  final QueryResultMapper? _aggregates;
  final _InsertResult? _insertResult;

  /// Whether the method inserts the aggregates of a parameter
  /// ([StoreQueryMethod.inserts]): it is run with [insert].
  bool get inserts => _insertResult != null;

  /// Gives the store the aggregates of the method's [arguments] to insert
  /// (the repository put them through the steps of an insert), and reads
  /// the rows it answers, those it wrote, as aggregates of the entity.
  Future<List<Object?>> insert(List<Object?> arguments) async {
    final aggregates =
        _aggregates ??
        (throw StateError('$_where inserts nothing: call it as a query'));
    return await aggregates.readRows(
      await _query(arguments),
      _entity,
      _store,
    );
  }

  /// What the method returns of the aggregates [written]: nothing, them,
  /// the one of them (null for none), how many, or whether any.
  Object? inserted(List<Object?> written) =>
      (_insertResult ?? (throw StateError('$_where inserts nothing'))).resultOf(
        written,
        _result.shaper,
      );

  /// Whether the method returns a `Stream` (its [call] returns the stream
  /// itself, not a `Future`).
  bool get isStream => _method.shape == QueryShape.stream;

  /// Runs the query with the method's [arguments]: a `Future` of the
  /// result, or for a `Stream` method the stream (which runs the query
  /// when listened to).
  Object? call(List<Object?> arguments) {
    if (isStream) {
      return _result.shaper.streamOf(_stream(arguments));
    }
    return _run(arguments);
  }

  Stream<Object?> _stream(List<Object?> arguments) async* {
    try {
      yield* Stream<Object?>.fromIterable(
        await _rows(arguments, _windowOf(_pageableOf(arguments))),
      );
    } on DataAccessException {
      rethrow;
    } on Exception catch (error, stackTrace) {
      Error.throwWithStackTrace(_translateError(error), stackTrace);
    }
  }

  Future<Object?> _run(List<Object?> arguments) async {
    if (_method.element == null) {
      await _query(arguments);
      return null;
    }
    final pageable = _pageableOf(arguments);
    return switch (_method.shape) {
      QueryShape.page when pageable != null => _page(arguments, pageable),
      QueryShape.slice when pageable != null => _slice(arguments, pageable),
      QueryShape.window => _window(arguments),
      _ => _result.shaped(
        _method.shape,
        await _rows(arguments, _windowOf(pageable)),
      ),
    };
  }

  // The window at the method's ScrollPosition (or at the offset of its
  // Pageable): the store gives the order and the size of its text, or the
  // Pageable gives them, and reads the rows after the position with one
  // more (see ScrollQuery).
  Future<Object?> _window(List<Object?> arguments) async {
    final store = _store as ScrollingStoreQueryDataStore;
    final byName = _argumentsByName(arguments);
    final pageable = _pageableOf(arguments);
    final name = _method.scrollPosition;
    final position = switch (byName[name]) {
      final ScrollPosition position => position,
      _ when name == null && pageable != null && pageable.isPaged =>
        pageable.toScrollPosition(),
      _ => throw InvalidDataAccessApiUsageException(
        name == null
            ? '$_where: an unpaged Pageable has no offset to read a Window '
                  'at: pass a PageRequest (PageRequest.of(0, 20) reads the '
                  'first window), or take a ScrollPosition'
            : "$_where: the ScrollPosition '$name' is null: pass "
                  'ScrollPosition.keyset() (or ScrollPosition.offset()) for '
                  'the first window',
      ),
    };
    final expressions = _expressions.values(arguments, _method, where: _where);
    final scroll = pageable == null
        ? store.storeQueryScroll(
            _method,
            _entity,
            byName,
            expressions: expressions,
          )
        : StoreQueryScroll(
            sort: pageable.sort,
            size: pageable.isPaged ? pageable.pageSize : null,
          );
    final query = ScrollQuery.of(
      where: _where,
      entity: _entity,
      position: position,
      sort: scroll.sort,
      size: scroll.size,
      converter: _converter,
    );
    final rows = await store.runStoreQuery(
      _method,
      _entity,
      byName,
      expressions: expressions,
      window: StoreQueryWindow(
        sort: query.sort,
        offset: query.offset,
        limit: query.limit,
        keyset: query.keyset,
        keys: query.keyProperties,
      ),
    );
    final items = await _result.readRows(rows, _entity, _store);
    final window = query.window(
      items,
      (index) => query.keysOfRow(
        rows[index],
        (property) => property.columnName,
        _converter,
      ),
    );
    return _result.shaper.window(
      window.content,
      window.positionAt,
      window.hasNext,
    );
  }

  // The page of [pageable]: its rows, and the count of every row the query
  // matches when it is paged.
  Future<Object?> _page(List<Object?> arguments, Pageable pageable) async {
    final content = await _rows(arguments, _windowOf(pageable));
    final total = pageable.isPaged
        ? await _store.countStoreQuery(
            _method,
            _entity,
            _argumentsByName(arguments),
            expressions: _expressions.values(arguments, _method, where: _where),
          )
        : content.length;
    return _result.shaper.page(content, pageable, total);
  }

  // The window of [pageable], read with one row more to know whether
  // another window follows.
  Future<Object?> _slice(List<Object?> arguments, Pageable pageable) async {
    if (pageable.isUnpaged) {
      final rows = await _rows(arguments, _windowOf(pageable));
      return _result.shaper.slice(rows, pageable, false);
    }
    final size = pageable.pageSize;
    final rows = await _rows(
      arguments,
      StoreQueryWindow(
        sort: pageable.sort,
        offset: pageable.offset,
        limit: size + 1,
      ),
    );
    final hasNext = rows.length > size;
    return _result.shaper.slice(
      hasNext ? rows.sublist(0, size) : rows,
      pageable,
      hasNext,
    );
  }

  // The argument of the Pageable parameter; null for a method without one.
  // A null argument reads unpaged, as `Pageable.unpaged()`.
  Pageable? _pageableOf(List<Object?> arguments) {
    final name = _method.pageable;
    if (name == null) {
      return null;
    }
    final index = _method.parameters.indexOf(name);
    final argument = index >= 0 && index < arguments.length
        ? arguments[index]
        : null;
    return argument is Pageable ? argument : const Pageable.unpaged();
  }

  // The order and the window of [pageable]; none for a method without one.
  static StoreQueryWindow? _windowOf(Pageable? pageable) {
    if (pageable == null) {
      return null;
    }
    if (pageable.isUnpaged) {
      return StoreQueryWindow(sort: pageable.sort);
    }
    return StoreQueryWindow(
      sort: pageable.sort,
      offset: pageable.offset,
      limit: pageable.pageSize,
    );
  }

  Map<String, Object?> _argumentsByName(List<Object?> arguments) {
    final names = _method.parameters;
    if (arguments.length != names.length) {
      throw InvalidDataAccessApiUsageException(
        '$_where: ${arguments.length} argument(s) for ${names.length} '
        'parameter(s)',
      );
    }
    return {for (final (index, name) in names.indexed) name: arguments[index]};
  }

  Future<List<Map<String, Object?>>> _query(
    List<Object?> arguments, [
    StoreQueryWindow? window,
  ]) => _store.runStoreQuery(
    _method,
    _entity,
    _argumentsByName(arguments),
    expressions: _expressions.values(arguments, _method, where: _where),
    window: window,
  );

  // What each row of the query's result becomes.
  Future<List<Object?>> _rows(
    List<Object?> arguments, [
    StoreQueryWindow? window,
  ]) async =>
      await _result.readRows(await _query(arguments, window), _entity, _store);

  @override
  String toString() => 'StoreQuery($_where)';
}

// What a method that inserts returns of the aggregates it wrote, by its
// type.
enum _InsertResult {
  // `Future<void>`.
  nothing,

  // `Future<List<T>>`: those written.
  aggregates,

  // `Future<T?>`: the one written, null when it was not.
  one,

  // `Future<int>`: how many were written.
  count,

  // `Future<bool>`: whether any was written.
  any;

  // The result of [method] on [entity]; null, with the problem added to
  // [problems], for a type that is none of them or a method that cannot
  // insert.
  static _InsertResult? of(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    List<String> problems,
  ) {
    final before = problems.length;
    final annotation = '@${method.annotationName}';
    final inserts = method.inserts!;
    if (!method.parameters.contains(inserts)) {
      problems.add(
        "$where: $annotation inserts the parameter '$inserts', which is no "
        'parameter of the method (its parameters: '
        '${method.parameters.join(', ')})',
      );
    }
    if (method.pageable case final pageable?) {
      problems.add(
        "$where: $annotation inserts and takes no Pageable ('$pageable')",
      );
    }
    final element = method.element;
    final result = switch ((method.shape, element)) {
      (_, null) => nothing,
      (QueryShape.list, final type?) when type.type == entity.type =>
        aggregates,
      (QueryShape.single, final type?)
          when type.type == entity.type && type.nullable =>
        one,
      (QueryShape.single, final type?) when type.type == int => count,
      (QueryShape.single, final type?) when type.type == bool => any,
      _ => null,
    };
    if (result == null) {
      final name = entity.introspection.className;
      problems.add(
        '$where: $annotation inserts, and returns Future<void> (nothing), '
        'Future<List<$name>> (the rows written), Future<$name?> (the row '
        'written, null when it was not), Future<int> (how many were '
        'written) or Future<bool> (whether any was)',
      );
    }
    return problems.length > before ? null : result;
  }

  Object? resultOf(List<Object?> written, ResultShaper shaper) =>
      switch (this) {
        nothing => null,
        aggregates => shaper.list(written),
        one => written.firstOrNull,
        count => written.length,
        any => written.isNotEmpty,
      };
}

// The `:#{...}` expressions of a store query, evaluated at each call.
final class _Expressions {
  _Expressions(this._expressions, this._context, this._introspector);

  final List<_Expression> _expressions;
  final QueryExpressionContext _context;
  final Introspector _introspector;

  // Their values for a call of [method] with [arguments], in the order of
  // the text; what one fails with is reported for [where].
  List<Object?> values(
    List<Object?> arguments,
    StoreQueryMethod method, {
    required String where,
  }) {
    if (_expressions.isEmpty) {
      return const [];
    }
    SpelInput? input;
    EvaluationContext? interpreted;
    // Made once: for the properties of a value whose type the build did not
    // know, and for the interpreter.
    EvaluationContext interpreter() =>
        interpreted ??= _context.evaluationContext(
          arguments,
          parameters: method.parameters,
          introspector: _introspector,
        );
    return [
      for (final expression in _expressions)
        expression.value(
          () => input ??= _context.input(
            arguments,
            properties: SpelInput.readingThrough(interpreter),
          ),
          interpreter,
          where: where,
        ),
    ];
  }
}

// One expression: compiled by the build, or parsed when the repository was
// created. A compiled one that fails is parsed then, and the interpreter's
// value or error is the answer, as in Spring's mixed compiler mode.
final class _Expression {
  _Expression(this.source, {this.compiled, this.parsed});

  final String source;
  final CompiledExpressionFunction? compiled;
  Expression? parsed;

  Object? value(
    SpelInput Function() input,
    EvaluationContext Function() interpreted, {
    required String where,
  }) {
    try {
      if (compiled case final compiled?) {
        try {
          return compiled(input());
        } on Object {
          // The interpreter's answer, below.
        }
      }
      return (parsed ??= StoreQuery._parser.parseExpression(
        source,
      )).getValue(interpreted());
    } on Object catch (error) {
      throw InvalidDataAccessApiUsageException(
        '$where: the expression :#{$source} failed: $error',
      );
    }
  }
}
