import 'dart:async';
import 'dart:math' as math;

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/annotations.dart';
import 'package:spring_boot_starter_data/src/exceptions.dart';
import 'package:spring_boot_starter_data/src/indefinite_article.dart';
import 'package:spring_boot_starter_data/src/log_values.dart';
import 'package:spring_boot_starter_data/src/mapping/auditing.dart';
import 'package:spring_boot_starter_data/src/mapping/entity_callbacks.dart';
import 'package:spring_boot_starter_data/src/mapping/entity_converter.dart';
import 'package:spring_boot_starter_data/src/mapping/mapping_context.dart';
import 'package:spring_boot_starter_data/src/mapping/persistent_entity.dart';
import 'package:spring_boot_starter_data/src/mapping/relational_events.dart';
import 'package:spring_boot_starter_data/src/query/part_tree.dart';
import 'package:spring_boot_starter_data/src/repository/limit.dart';
import 'package:spring_boot_starter_data/src/repository/page.dart';
import 'package:spring_boot_starter_data/src/repository/query/dto_projection.dart';
import 'package:spring_boot_starter_data/src/repository/query/procedure_method.dart';
import 'package:spring_boot_starter_data/src/repository/query/query_method.dart';
import 'package:spring_boot_starter_data/src/repository/query/scroll_query.dart';
import 'package:spring_boot_starter_data/src/repository/query/store_query_method.dart';
import 'package:spring_boot_starter_data/src/repository/query/string_based_jdbc_query.dart';
import 'package:spring_boot_starter_data/src/repository/scroll.dart';
import 'package:spring_boot_starter_data/src/repository/sort.dart';
import 'package:spring_boot_starter_data/src/store/criteria_matcher.dart';
import 'package:spring_boot_starter_data/src/store/data_store.dart';
import 'package:spring_boot_starter_data/src/store/data_store_capabilities.dart';
import 'package:spring_boot_starter_data/src/store/function_data_store.dart';
import 'package:spring_boot_starter_data/src/store/jdbc/jdbc_data_store.dart';
import 'package:spring_boot_starter_data/src/store/projecting_data_store.dart';
import 'package:spring_boot_starter_data/src/store/row_change.dart';
import 'package:spring_boot_starter_data/src/transaction/platform_transaction_manager.dart';
import 'package:spring_boot_starter_data/src/transaction/transaction_definition.dart';
import 'package:spring_boot_starter_data/src/transaction/transaction_exceptions.dart';
import 'package:spring_boot_starter_data/src/transaction/transaction_synchronization_manager.dart';
import 'package:spring_boot_starter_data/src/transaction/transaction_template.dart';

/// The engine behind one repository interface: the generated class calls
/// it for every method, and it runs the call on the [store].
///
/// The build has already parsed and checked the method names. A derived
/// query arrives as a constant [PartTree] with the method's arguments; the
/// CRUD methods are the ones of `SimpleRepository`; a `@Query` method is
/// compiled when the operations are created (see `RepositoryFactory`),
/// with the other mistakes found at startup (the store, the data source,
/// the entity, the `@Query` texts), all listed in one `StateError`:
///
/// - `@Query` needs a store that runs SQL and is refused with the
///   in-memory store; `@Procedure` needs a store with database functions;
/// - what the other methods need of the store (their `StoreRequirement`
/// instances:
///   locks for `@Lock`, transactions for `@Transactional`, changes for a
///   stream of them) must be among its `DataStoreCapabilities`;
/// - the entity needs an `@Id` property.
///
/// A call then does what its method says. [save] inserts a new entity (by
/// `IsNewStrategy`: no version or version 0, else no id) and updates the
/// others, after auditing it when an [AuditingHandler] is given, and
/// returns what the store returns: the instance with its id and version
/// (a copy when they are `final`). The derived queries ([list], [set],
/// [one], [single], [stream], [page], [slice], [window], [countBy],
/// [existsBy], [deleteBy], [deleteByReturning]) turn the tree into a
/// `Criteria` for the store, with the name's `OrderBy` first and then the
/// `Sort` or the `Pageable`'s sort:
///
/// - [one] and [single]: the only result; no result is `null` for [one] and
///   an `EmptyResultDataAccessException` for [single]; more than one is an
///   `IncorrectResultSizeDataAccessException` (unless the name has `First`
///   or `Top`);
/// - [page]: the requested window and a count (limited by `Top`/`First`);
/// - [slice]: the window, read with one more row to know whether there is
///   a next one;
/// - [window]: the rows after a `ScrollPosition` (or from the offset of a
///   `Pageable`), read with one more row too; a keyset position adds the
///   id as the last key of the order.
///
/// `First`/`Top` and a `Pageable` combine as in Spring Data: the page's
/// window is cut at the limit of the name (`findTop3By(Pageable)` with a
/// page size of 2 gives pages of 2 and 1). A `Limit` cuts the result as
/// `First`/`Top` does, chosen by the caller: the first rows of a list,
/// the size of a window, a slice at offset 0 (the build refuses one
/// beside `First`/`Top` or a `Pageable`, as Spring Data does).
///
/// **Transactions.** The write methods ([save], [saveAll], `delete*`,
/// [deleteBy]) run in a `required` transaction of the repository's store,
/// as Spring's `SimpleJdbcRepository` is `@Transactional`: [saveAll] and an
/// aggregate with its children are atomic, and inside a transaction of the
/// caller (a `@Transactional` service, a `TransactionTemplate`) they join
/// it. The read methods run in the caller's transaction when there is one,
/// else on their own. Without a [transactionManager] nothing is wrapped.
///
/// **Locks.** A derived find (and [findById]) given a `Lock` reads with the
/// lock, the timeout and `skipLocked` of the annotation; the store locks
/// the rows until the transaction ends. Called without a transaction of
/// that store it throws an `IllegalTransactionStateException`, and never
/// runs unlocked; on a store without locks it is refused
/// (`InvalidDataAccessApiUsageException`).
///
/// **Functions.** [procedure] and [procedureStream] call the database function
/// of a `@Procedure` method through a `FunctionDataStore`, in the caller's
/// transaction when there is one, and read its rows as a `@Query`'s.
///
/// **Store queries.** [storeQuery] and [storeQueryStream] run the text of a
/// store's own query annotation (one that carries `@QueryAnnotation`, such
/// as the Supabase starter's `@PostgrestQuery`) through the
/// `StoreQueryDataStore` that runs it, and read its rows as a `@Query`'s.
///
/// **Changes.** On a `ChangeStreamDataStore`, [changes] is the stream of
/// the committed changes that concern a derived query (the criteria the
/// store cannot apply are applied here), and [watch] the query's result,
/// emitted when the stream is listened to and again after every such
/// change.
///
/// **The aggregate's life.** A save runs Spring Data JDBC's steps: whether
/// the aggregate is new is decided first ([isNewStrategy], or the entity's
/// `Persistable.isNew`); then a `BeforeConvertEvent` and the
/// `BeforeConvertCallback`s (the auditing among them, at order 100); then a
/// `BeforeSaveEvent`, the id of a `@Sequence` when the aggregate is new and
/// its id null, and the `BeforeSaveCallback`s; the write; an
/// `AfterSaveEvent` and the `AfterSaveCallback`s. A delete of an instance
/// publishes a `BeforeDeleteEvent` and runs the `BeforeDeleteCallback`s,
/// then an `AfterDeleteEvent` and the `AfterDeleteCallback`s; a delete by
/// id publishes the two events with the id only. Every aggregate read
/// publishes an `AfterConvertEvent` and runs the `AfterConvertCallback`s.
/// [deleteAll] and the derived deletes ([deleteBy]) run one statement and
/// publish nothing, as Spring Data JDBC's `deleteAll(Class)`.
///
/// What the store throws (all `DataAccessException` instances) reaches the
/// caller unchanged; any other error is wrapped in one with the original as its
/// cause (`InvalidDataAccessApiUsageException` for a misuse such as an
/// entity without an id, `DataAccessResourceFailureException` otherwise).
///
/// The starter's `RepositoryFactory` creates one per repository bean;
/// applications never create or call it, they call the interface.
///
/// Spring (Java): `SimpleJdbcRepository` (the CRUD methods) and
/// `PartTreeJdbcQuery` (the derived ones), behind the proxy that
/// `RepositoryFactorySupport` creates.
final class RepositoryOperations<T extends Object, ID extends Object> {
  /// The operations of the interface [typeName], which stores the
  /// aggregates of [entity] in [store]; [queries] are its `@Query` methods,
  /// [functions] its `@Procedure` methods, [storeQueries] the methods with
  /// a query annotation of a store, and [requirements] what its other
  /// methods need of the store. [problems] are mistakes found before (such
  /// as an unknown store): they are reported with those of the queries,
  /// the functions and the requirements the store does not meet. Throws a
  /// [StateError] listing every problem.
  RepositoryOperations({
    required this.typeName,
    required this.entity,
    required this.converter,
    required this.store,
    this.transactionManager,
    this.auditing,
    this.isNewStrategy = const IsNewStrategy(),
    this.environment,
    this.beanFactory,
    this.extensions = const [],
    this.introspector,
    this.mappingContext,
    EntityCallbacks? callbacks,
    EntityLifecycleEventDelegate? events,
    List<QueryMethod> queries = const [],
    List<ProcedureMethod> functions = const [],
    List<StoreQueryMethod> storeQueries = const [],
    List<StoreRequirement> requirements = const [],
    List<String> problems = const [],
  }) : callbacks = callbacks ?? EntityCallbacks.none,
       events = events ?? EntityLifecycleEventDelegate.none,
       _log = SpringLog('spring.data.repository.$typeName') {
    final found = [...problems];
    if (entity.idProperty == null) {
      found.add(
        '${entity.introspection.className} has no @Id property: a '
        'repository stores aggregates by id',
      );
    }
    if (store case final EntityCheckingDataStore checking) {
      found.addAll(checking.mappingProblems(entity));
    }
    if (_sequence != null) {
      final problem = StoreRequirement.ofInterface(
        DataStoreCapability.sequences,
        usedBy:
            '@Sequence on ${entity.introspection.className}.'
            '${entity.idProperty!.name}',
      ).problemWith(typeName, store);
      if (problem != null) {
        found.add(problem);
      }
    }
    for (final requirement in requirements) {
      final problem = requirement.problemWith(typeName, store);
      if (problem != null && !found.contains(problem)) {
        found.add(problem);
      }
    }
    for (final method in queries) {
      final compiled = _compile(method, found);
      if (compiled != null) {
        _queries[method] = compiled;
      }
    }
    for (final method in functions) {
      final compiled = FunctionQuery.compile(
        typeName: typeName,
        method: method,
        entity: entity,
        store: store,
        converter: converter,
        translateError: _translate,
        problems: found,
        introspector: introspector,
        mappingContext: mappingContext,
      );
      if (compiled != null) {
        _functions[method] = compiled;
      }
    }
    for (final method in storeQueries) {
      final compiled = StoreQuery.compile(
        typeName: typeName,
        method: method,
        entity: entity,
        store: store,
        converter: converter,
        translateError: _translate,
        problems: found,
        introspector: introspector,
        mappingContext: mappingContext,
        beanFactory: beanFactory,
        environment: environment,
        extensions: extensions,
        aggregate: ClassType<T>(),
      );
      if (compiled != null) {
        _storeQueries[method] = compiled;
      }
    }
    if (found.isNotEmpty) {
      throw StateError(
        'Invalid repository $typeName:\n'
        '${found.map((p) => '  - $p').join('\n')}',
      );
    }
    _log.debug(
      'Created $typeName for ${entity.introspection.className} '
      '(${entity.tableName}) on the ${store.name} store: '
      '${_queries.length} @Query method(s), ${_functions.length} @Procedure '
      'method(s), ${_storeQueries.length} store query method(s)',
    );
  }

  /// The callbacks run at each step of an aggregate's life (see the class
  /// documentation).
  final EntityCallbacks callbacks;

  /// Publishes the events of an aggregate's life.
  final EntityLifecycleEventDelegate events;

  // The @Sequence of the id property, when it has one.
  late final Sequence? _sequence = entity.idProperty?.sequence;

  /// The name of the interface, such as `BookRepository`; the logger is
  /// `spring.data.repository.<typeName>`.
  final String typeName;

  /// The entity the repository stores.
  final PersistentEntity<T> entity;

  /// Reads the ids and versions of instances.
  final EntityConverter converter;

  /// Where the aggregates are kept.
  final DataStore store;

  /// Runs the write methods in transactions of [store]; `null` for none.
  final PlatformTransactionManager? transactionManager;

  /// Fills the audit properties on save; `null` when auditing is off.
  final AuditingHandler? auditing;

  /// Tells a new entity from one to update.
  final IsNewStrategy isNewStrategy;

  /// Resolves the `${property}` placeholders of a `@Query` and answers
  /// `@environment` in its SpEL; null for neither.
  final Environment? environment;

  /// Gives the SpEL of a `@Query` its `@bean` references; null for none.
  final BeanFactory? beanFactory;

  /// Give the SpEL of the queries names of their own (Spring Security's
  /// `principal`).
  final List<EvaluationContextExtension> extensions;

  /// Lets SpEL read the properties of `@Introspected` arguments and maps
  /// the DTOs of a `@Query` that are `@Introspected`; null for the store's.
  final Introspector? introspector;

  /// Describes the DTOs a `@Query` returns (the classes the build described
  /// as projections); null for none.
  final RelationalMappingContext? mappingContext;

  final SpringLog _log;

  // The compiled @Query methods, by the QueryMethod the generated class
  // passes.
  final _queries = Map<QueryMethod, StringBasedJdbcQuery>.identity();

  // The compiled @Procedure methods, by the ProcedureMethod the generated class
  // passes.
  final _functions = Map<ProcedureMethod, FunctionQuery>.identity();

  // The compiled store queries, by the StoreQueryMethod the generated class
  // passes.
  final _storeQueries = Map<StoreQueryMethod, StoreQuery>.identity();

  // The DTO projections of the derived finds, by the class, made on first
  // use.
  final _projections = Map<TypeInfo<Object?>, DtoProjection>.identity();

  // The conditions of a lookup by id.
  late final List<OrPart> _idPredicate = [
    OrPart([Part(entity.idProperty!.name)]),
  ];

  // ------------------------------------------------------------------ CRUD

  /// Inserts [instance] when it is new, else updates it; returns the saved
  /// instance, with the id and version the store gave.
  Future<T> save(T instance) {
    _called('save', const ['entity'], [instance]);
    return _write(() => _save(instance));
  }

  /// Saves each of [instances] as [save] does, atomically; returns them
  /// saved.
  Future<List<T>> saveAll(Iterable<T> instances) {
    _called('saveAll', const ['entities'], [instances]);
    return _write(() async {
      final saved = <T>[];
      for (final instance in instances) {
        saved.add(await _save(instance));
      }
      return saved;
    });
  }

  /// Inserts [instance] whatever its id and version say, with the steps of
  /// [save]; returns it inserted. For an aggregate whose id the
  /// application gives (an id made on a device) without a `@Version` or a
  /// `Persistable`.
  ///
  /// Spring (Java): `JdbcAggregateTemplate.insert`.
  Future<T> insert(T instance) {
    _called('insert', const ['entity'], [instance]);
    return _write(() => _store(instance, isNew: true));
  }

  /// Inserts each of [instances] as [insert] does, atomically.
  ///
  /// Spring (Java): `JdbcAggregateTemplate.insertAll`.
  Future<List<T>> insertAll(Iterable<T> instances) {
    _called('insertAll', const ['entities'], [instances]);
    return _write(() async {
      final inserted = <T>[];
      for (final instance in instances) {
        inserted.add(await _store(instance, isNew: true));
      }
      return inserted;
    });
  }

  /// Updates [instance] whatever its id and version say, with the steps of
  /// [save]; returns it updated. A row that is not there is an
  /// `IncorrectUpdateSemanticsDataAccessException`, a stale version an
  /// `OptimisticLockingFailureException`.
  ///
  /// Spring (Java): `JdbcAggregateTemplate.update`.
  Future<T> update(T instance) {
    _called('update', const ['entity'], [instance]);
    return _write(() => _store(instance, isNew: false));
  }

  /// Updates each of [instances] as [update] does, atomically.
  ///
  /// Spring (Java): `JdbcAggregateTemplate.updateAll`.
  Future<List<T>> updateAll(Iterable<T> instances) {
    _called('updateAll', const ['entities'], [instances]);
    return _write(() async {
      final updated = <T>[];
      for (final instance in instances) {
        updated.add(await _store(instance, isNew: false));
      }
      return updated;
    });
  }

  /// The aggregate with id [id], or null; read with [lock] when given.
  Future<T?> findById(ID id, {Lock? lock}) {
    _called('findById', const ['id'], [id]);
    return _guarded(() async {
      _requireLocks(lock, 'findById');
      final found = await store.findById<T>(
        entity,
        id,
        lock: lock?.value,
        lockTimeout: lock?.timeout,
        skipLocked: lock?.skipLocked ?? false,
      );
      return found == null ? null : await _afterConvert(found);
    });
  }

  /// Whether an aggregate with id [id] exists.
  Future<bool> existsById(ID id) {
    _called('existsById', const ['id'], [id]);
    return _guarded(() => store.exists<T>(entity, criteria: _byId(id)));
  }

  /// Every aggregate.
  Future<List<T>> findAll() {
    _called('findAll', const [], const []);
    return _guarded(
      () async => await _converted(await store.find<T>(entity)),
    );
  }

  /// The aggregates whose ids are among [ids].
  Future<List<T>> findAllById(Iterable<ID> ids) {
    _called('findAllById', const ['ids'], [ids]);
    return _guarded(
      () async => await _converted(await store.findAllById<T>(entity, ids)),
    );
  }

  /// The number of aggregates.
  Future<int> count() {
    _called('count', const [], const []);
    return _guarded(() => store.count<T>(entity));
  }

  /// Deletes the aggregate with id [id], with its children.
  Future<void> deleteById(ID id) {
    _called('deleteById', const ['id'], [id]);
    return _write(() => _deleteById(id));
  }

  /// Deletes [instance] with its children, checking its version.
  Future<void> delete(T instance) {
    _called('delete', const ['entity'], [instance]);
    return _write(() => _delete(instance));
  }

  /// Deletes the aggregates whose ids are among [ids].
  Future<void> deleteAllById(Iterable<ID> ids) {
    _called('deleteAllById', const ['ids'], [ids]);
    return _write(() async {
      for (final id in ids) {
        await _deleteById(id);
      }
    });
  }

  /// Deletes each of [instances] as [delete] does.
  Future<void> deleteAllOf(Iterable<T> instances) {
    _called('deleteAllOf', const ['entities'], [instances]);
    return _write(() async {
      for (final instance in instances) {
        await _delete(instance);
      }
    });
  }

  /// Deletes every aggregate.
  Future<void> deleteAll() {
    _called('deleteAll', const [], const []);
    return _write(() async {
      await store.deleteWhere<T>(entity);
    });
  }

  /// Every aggregate, ordered by [sort].
  Future<List<T>> findAllSorted(Sort sort) {
    _called('findAllSorted', const ['sort'], [sort]);
    return _guarded(() async {
      _refuseJson('findAllSorted', const [], sort);
      return await _converted(await store.find<T>(entity, sort: sort));
    });
  }

  /// One page of aggregates, as [pageable] asks; the page knows the total.
  Future<Page<T>> findAllPaged(Pageable pageable) {
    _called('findAllPaged', const ['pageable'], [pageable]);
    return _guarded(() async {
      _refuseJson('findAllPaged', const [], pageable.sort);
      final window = _Window.of(pageable, null);
      final content = await _converted(
        await store.find<T>(
          entity,
          sort: pageable.sort,
          offset: window.offset,
          limit: window.limit,
        ),
      );
      final total = pageable.isPaged
          ? await store.count<T>(entity)
          : content.length;
      return PageImpl<T>(content, pageable, total);
    });
  }

  // ------------------------------------------------------ derived queries
  //
  // Arguments: the values of the tree's parts, in order, without the Sort
  // and the Pageable, which are given by name.

  /// The matches of [tree] as a list, ordered by the tree's sort and then
  /// by [sort] (or the sort of [pageable]), cut to the window of
  /// [pageable] or to the first rows of [limit]; read with [lock] when
  /// given. A negative [limit] is an `InvalidDataAccessApiUsageException`.
  Future<List<T>> list(
    PartTree tree,
    List<Object?> arguments, {
    Sort? sort,
    Pageable? pageable,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
    );
    return _guarded(
      () => _rows(
        tree,
        arguments,
        sort: sort,
        pageable: pageable,
        limit: limit,
        lock: lock,
      ),
    );
  }

  /// The matches of [tree] as a set (as [list] reads them).
  Future<Set<T>> set(
    PartTree tree,
    List<Object?> arguments, {
    Sort? sort,
    Pageable? pageable,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
    );
    return _guarded(
      () async => (await _rows(
        tree,
        arguments,
        sort: sort,
        pageable: pageable,
        limit: limit,
        lock: lock,
      )).toSet(),
    );
  }

  /// The only match of [tree], or `null` when there is none; more than one
  /// is an `IncorrectResultSizeDataAccessException`, unless the name has
  /// `First` or `Top` (then the first). A [limit] cuts the rows read
  /// first: `Limit.of(1)` reads the first match.
  Future<T?> one(
    PartTree tree,
    List<Object?> arguments, {
    Sort? sort,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(tree, arguments, sort: sort, limit: limit);
    return _guarded(() async {
      final rows = await _rows(
        tree,
        arguments,
        sort: sort,
        limit: limit,
        lock: lock,
      );
      return rows.isEmpty ? null : _only<T>(tree, rows);
    });
  }

  /// The only match of [tree]: none is an
  /// `EmptyResultDataAccessException`, more than one an
  /// `IncorrectResultSizeDataAccessException` (as [one]).
  Future<T> single(
    PartTree tree,
    List<Object?> arguments, {
    Sort? sort,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(tree, arguments, sort: sort, limit: limit);
    return _guarded(() async {
      final rows = await _rows(
        tree,
        arguments,
        sort: sort,
        limit: limit,
        lock: lock,
      );
      if (rows.isEmpty) {
        throw EmptyResultDataAccessException(
          1,
          message:
              '$typeName.${tree.methodName}: no result, but the method '
              'returns a non-null ${entity.introspection.className} '
              '(return it as nullable to get null)',
        );
      }
      return _only<T>(tree, rows);
    });
  }

  /// The matches of [tree] as a stream, read when it is listened to.
  Stream<T> stream(
    PartTree tree,
    List<Object?> arguments, {
    Sort? sort,
    Pageable? pageable,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
    );
    return _emit(
      () => _guarded(
        () => _rows(
          tree,
          arguments,
          sort: sort,
          pageable: pageable,
          limit: limit,
          lock: lock,
        ),
      ),
    );
  }

  /// The page of [pageable] of the matches of [tree], with the total number
  /// of matches (limited by `Top`/`First`).
  Future<Page<T>> page(
    PartTree tree,
    List<Object?> arguments,
    Pageable pageable, {
    Lock? lock,
  }) {
    _calledTree(tree, arguments, pageable: pageable);
    return _guarded(() async {
      final criteria = Criteria(tree.predicate, arguments);
      final subject = tree.subject;
      final max = subject.maxResults;
      final window = _Window.of(pageable, max);
      final content = await _select(
        tree,
        criteria,
        window,
        _sortOf(tree, null, pageable),
        lock,
      );
      var total = content.length;
      if (pageable.isPaged) {
        total = subject.distinct
            ? (await store.find<T>(
                entity,
                criteria: criteria,
                distinct: true,
              )).length
            : await store.count<T>(entity, criteria: criteria);
        if (max != null && total > max) {
          total = max;
        }
      }
      return PageImpl<T>(content, pageable, total);
    });
  }

  /// The window of [pageable] of the matches of [tree], read with one more
  /// row to know whether a next window follows. Without a [pageable], the
  /// first window of [limit] matches in the order of [sort] (every match
  /// for none, or [Limit.unlimited]), as Spring Data makes a page of a
  /// `Limit`.
  Future<Slice<T>> slice(
    PartTree tree,
    List<Object?> arguments, {
    Pageable? pageable,
    Sort? sort,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
    );
    final paging = pageable ?? _pageableOf(tree, limit, sort);
    return _guarded(() async {
      final criteria = Criteria(tree.predicate, arguments);
      final max = tree.subject.maxResults;
      final window = _Window.of(paging, max);
      final size = window.size;
      final limit = window.limit;
      final canHaveMore =
          size != null &&
          limit != null &&
          limit == size &&
          (max == null || window.offset + limit < max);
      final rows = await _select(
        tree,
        criteria,
        window,
        _sortOf(tree, null, paging),
        lock,
        extraRows: canHaveMore ? 1 : 0,
      );
      final hasNext = canHaveMore && rows.length > limit;
      return SliceImpl<T>(
        hasNext ? rows.sublist(0, limit) : rows,
        paging,
        hasNext,
      );
    });
  }

  // ------------------------------------------- derived DTO projections
  //
  // A derived find whose method returns a class of the application instead
  // of the entity: the same query, each match as that class
  // ([DtoProjection]). A store that is a `ProjectingDataStore` reads only
  // what the class takes; another reads the aggregates whole.

  /// The matches of [tree] as a list of [projection] (as [list] reads
  /// them).
  Future<List<R>> listAs<R>(
    PartTree tree,
    List<Object?> arguments, {
    required TypeInfo<R> projection,
    Sort? sort,
    Pageable? pageable,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
    );
    return _guarded(
      () async => [
        for (final row in await _rowsAs(
          projection,
          tree,
          arguments,
          sort: sort,
          pageable: pageable,
          limit: limit,
          lock: lock,
        ))
          row as R,
      ],
    );
  }

  /// The matches of [tree] as a set of [projection] (as [set] reads them).
  Future<Set<R>> setAs<R>(
    PartTree tree,
    List<Object?> arguments, {
    required TypeInfo<R> projection,
    Sort? sort,
    Pageable? pageable,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
    );
    return _guarded(
      () async => {
        for (final row in await _rowsAs(
          projection,
          tree,
          arguments,
          sort: sort,
          pageable: pageable,
          limit: limit,
          lock: lock,
        ))
          row as R,
      },
    );
  }

  /// The only match of [tree] as [projection], or `null` when there is
  /// none (as [one]).
  Future<R?> oneAs<R>(
    PartTree tree,
    List<Object?> arguments, {
    required TypeInfo<R> projection,
    Sort? sort,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(tree, arguments, sort: sort, limit: limit);
    return _guarded(() async {
      final rows = await _rowsAs(
        projection,
        tree,
        arguments,
        sort: sort,
        limit: limit,
        lock: lock,
      );
      return rows.isEmpty ? null : _only(tree, rows) as R;
    });
  }

  /// The only match of [tree] as [projection] (as [single]).
  Future<R> singleAs<R>(
    PartTree tree,
    List<Object?> arguments, {
    required TypeInfo<R> projection,
    Sort? sort,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(tree, arguments, sort: sort, limit: limit);
    return _guarded(() async {
      final rows = await _rowsAs(
        projection,
        tree,
        arguments,
        sort: sort,
        limit: limit,
        lock: lock,
      );
      if (rows.isEmpty) {
        throw EmptyResultDataAccessException(
          1,
          message:
              '$typeName.${tree.methodName}: no result, but the method '
              'returns a non-null ${projection.type} (return it as nullable '
              'to get null)',
        );
      }
      return _only(tree, rows) as R;
    });
  }

  /// The matches of [tree] as a stream of [projection], read when it is
  /// listened to.
  Stream<R> streamAs<R>(
    PartTree tree,
    List<Object?> arguments, {
    required TypeInfo<R> projection,
    Sort? sort,
    Pageable? pageable,
    Limit? limit,
    Lock? lock,
  }) async* {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
    );
    final rows = await _guarded(
      () => _rowsAs(
        projection,
        tree,
        arguments,
        sort: sort,
        pageable: pageable,
        limit: limit,
        lock: lock,
      ),
    );
    for (final row in rows) {
      yield row as R;
    }
  }

  /// The page of [pageable] of the matches of [tree] as [projection], with
  /// the total number of matches (as [page]).
  Future<Page<R>> pageAs<R>(
    PartTree tree,
    List<Object?> arguments,
    Pageable pageable, {
    required TypeInfo<R> projection,
    Lock? lock,
  }) {
    _calledTree(tree, arguments, pageable: pageable);
    return _guarded(() async {
      final criteria = Criteria(tree.predicate, arguments);
      final subject = tree.subject;
      final max = subject.maxResults;
      final content = await _selectAs(
        _projection(projection, tree),
        tree,
        criteria,
        _Window.of(pageable, max),
        _sortOf(tree, null, pageable),
        lock,
      );
      var total = content.length;
      if (pageable.isPaged) {
        total = subject.distinct
            ? (await store.find<T>(
                entity,
                criteria: criteria,
                distinct: true,
              )).length
            : await store.count<T>(entity, criteria: criteria);
        if (max != null && total > max) {
          total = max;
        }
      }
      return PageImpl<R>(
        [for (final row in content) row as R],
        pageable,
        total,
      );
    });
  }

  /// The window of [pageable] (or of [limit]) of the matches of [tree] as
  /// [projection] (as [slice]).
  Future<Slice<R>> sliceAs<R>(
    PartTree tree,
    List<Object?> arguments, {
    required TypeInfo<R> projection,
    Pageable? pageable,
    Sort? sort,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
    );
    final paging = pageable ?? _pageableOf(tree, limit, sort);
    return _guarded(() async {
      final criteria = Criteria(tree.predicate, arguments);
      final max = tree.subject.maxResults;
      final window = _Window.of(paging, max);
      final size = window.size;
      final limit = window.limit;
      final canHaveMore =
          size != null &&
          limit != null &&
          limit == size &&
          (max == null || window.offset + limit < max);
      final rows = await _selectAs(
        _projection(projection, tree),
        tree,
        criteria,
        window,
        _sortOf(tree, null, paging),
        lock,
        extraRows: canHaveMore ? 1 : 0,
      );
      final hasNext = canHaveMore && rows.length > limit;
      return SliceImpl<R>(
        [for (final row in hasNext ? rows.sublist(0, limit) : rows) row as R],
        paging,
        hasNext,
      );
    });
  }

  // -------------------------------------------------------------- scrolling
  //
  // A derived find that returns a Window: the rows after a ScrollPosition
  // (or from the offset of a Pageable), as many as a Limit, the Pageable's
  // size or the name's First/Top, read with one more to know whether
  // another window follows (see ScrollQuery).

  /// The window at [position] of the matches of [tree], in the order of
  /// the tree's name and then [sort] (or the sort of [pageable]); read
  /// with [lock] when given.
  ///
  /// Where it starts, its size and its order come as Spring Data's
  /// `ParametersParameterAccessor` gives them:
  ///
  /// - the position is [position]; without one, the offset of a paged
  ///   [pageable] (`Pageable.toScrollPosition`: page 2 of 10 starts after
  ///   the item at index 19). Neither, or an unpaged `Pageable` without a
  ///   position, is an `InvalidDataAccessApiUsageException`;
  /// - the size is [limit] (every match for [Limit.unlimited]), else the
  ///   page size of [pageable], else the name's `First`/`Top`, else every
  ///   match after the position. With a `Pageable` and `First`/`Top`, the
  ///   name's limit is the most rows the windows of the pages reach, as it
  ///   is for a `Slice`; beside a [position], the smaller of the two is
  ///   the size;
  /// - the order is the name's `OrderBy`, then [sort] or the `Pageable`'s.
  ///
  /// A keyset position reads after the keys of the order with the id last
  /// (backward: before them); the keys must never be null. An offset
  /// position reads from the item after its offset.
  Future<Window<T>> window(
    PartTree tree,
    List<Object?> arguments, {
    ScrollPosition? position,
    Pageable? pageable,
    Sort? sort,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
      position: position,
    );
    return _guarded(() async {
      final scroll = _scrollOf(tree, position, pageable, sort, limit);
      final rows = await _select(
        tree,
        scroll.criteria(Criteria(tree.predicate, arguments)),
        _Window(scroll.offset, scroll.limit, scroll.size),
        scroll.sort,
        lock,
      );
      final window = scroll.window(
        rows,
        (index) => scroll.keysOfAggregate(rows[index]),
      );
      return Window<T>.from(
        window.content,
        window.positionAt,
        hasNext: window.hasNext,
      );
    });
  }

  /// The window of the matches of [tree] as [projection] (as [window]
  /// reads it). A store that is a `ProjectingDataStore` reads the keys of
  /// the order with the projection's columns, whether the class takes
  /// them or not: the positions need them.
  Future<Window<R>> windowAs<R>(
    PartTree tree,
    List<Object?> arguments, {
    required TypeInfo<R> projection,
    ScrollPosition? position,
    Pageable? pageable,
    Sort? sort,
    Limit? limit,
    Lock? lock,
  }) {
    _calledTree(
      tree,
      arguments,
      sort: sort,
      pageable: pageable,
      limit: limit,
      position: position,
    );
    return _guarded(() async {
      final scroll = _scrollOf(tree, position, pageable, sort, limit);
      final dto = _projection(projection, tree);
      final criteria = scroll.criteria(Criteria(tree.predicate, arguments));
      final List<Object?> items;
      final Map<String, Object?> Function(int index) keysOf;
      if (store case final ProjectingDataStore projecting
          when lock == null && scroll.limit != 0) {
        final shape = dto.shape;
        final rows = await projecting.findProjected<T>(
          entity,
          EntityProjection([
            ...shape.properties,
            for (final key in scroll.keyProperties)
              if (!shape.properties.contains(key)) key,
          ], children: shape.children),
          criteria: criteria,
          sort: scroll.sort,
          offset: scroll.offset,
          limit: scroll.limit,
          distinct: tree.subject.distinct,
        );
        items = dto.fromRows(rows, converter);
        keysOf = (index) => scroll.keysOfRow(
          rows[index],
          (property) => property.name,
          converter,
        );
      } else {
        final aggregates = await _select(
          tree,
          criteria,
          _Window(scroll.offset, scroll.limit, scroll.size),
          scroll.sort,
          lock,
        );
        items = [
          for (final aggregate in aggregates) dto.fromEntity(aggregate),
        ];
        keysOf = (index) => scroll.keysOfAggregate(aggregates[index]);
      }
      final window = scroll.window(items, keysOf);
      return Window<R>.from(
        [for (final item in window.content) item as R],
        window.positionAt,
        hasNext: window.hasNext,
      );
    });
  }

  // How the window of the method of [tree] is read: at [position], or at
  // the offset of a paged [pageable]; of the size of [limit], the
  // pageable or the name (see [window]).
  ScrollQuery _scrollOf(
    PartTree tree,
    ScrollPosition? position,
    Pageable? pageable,
    Sort? sort,
    Limit? limit,
  ) {
    final where = '$typeName.${tree.methodName}';
    final top = tree.subject.maxResults;
    final paged = pageable != null && pageable.isPaged;
    final start =
        position ??
        (paged
            ? pageable.toScrollPosition()
            : throw InvalidDataAccessApiUsageException(
                pageable == null
                    ? '$where: a Window is read at a ScrollPosition or at '
                          'the offset of a Pageable, and the call gives '
                          'neither'
                    : '$where: an unpaged Pageable has no offset to read a '
                          'Window at: pass a PageRequest (PageRequest.of(0, '
                          '20) reads the first window), or take a '
                          'ScrollPosition',
              ));
    final int? size;
    if (limit != null) {
      size = _maxOf(where, limit);
    } else if (paged) {
      size = position == null || top == null
          ? pageable.pageSize
          : math.min(pageable.pageSize, top);
    } else {
      size = top;
    }
    return ScrollQuery.of(
      where: where,
      entity: entity,
      position: start,
      sort: _sortOf(tree, sort, pageable),
      size: size,
      end: position == null && paged ? top : null,
      converter: converter,
    );
  }

  // The most rows [limit] reads (null for every row); a negative one is
  // refused, as no store reads fewer than none.
  static int? _maxOf(String where, Limit? limit) {
    if (limit == null || limit.isUnlimited) {
      return null;
    }
    final max = limit.max;
    if (max < 0) {
      throw InvalidDataAccessApiUsageException(
        '$where: a Limit of $max results: a limit is zero or more '
        '(Limit.unlimited() reads every result)',
      );
    }
    return max;
  }

  // The page Spring Data makes of a Limit for a method without a
  // Pageable: the first [limit] rows in the order of [sort], or every row
  // for none.
  Pageable _pageableOf(PartTree tree, Limit? limit, Sort? sort) {
    final max = _maxOf('$typeName.${tree.methodName}', limit);
    return max == null
        ? Pageable.unpaged(sort ?? Sort.unsorted)
        : PageRequest.of(0, max, sort ?? Sort.unsorted);
  }

  /// How many aggregates match [tree].
  Future<int> countBy(PartTree tree, List<Object?> arguments) {
    _calledTree(tree, arguments);
    return _guarded(
      () => store.count<T>(
        entity,
        criteria: Criteria(tree.predicate, arguments),
      ),
    );
  }

  /// Whether an aggregate matches [tree].
  Future<bool> existsBy(PartTree tree, List<Object?> arguments) {
    _calledTree(tree, arguments);
    return _guarded(
      () => store.exists<T>(
        entity,
        criteria: Criteria(tree.predicate, arguments),
      ),
    );
  }

  /// Deletes the aggregates that match [tree]; returns how many.
  Future<int> deleteBy(PartTree tree, List<Object?> arguments) {
    _calledTree(tree, arguments);
    return _write(
      () => store.deleteWhere<T>(
        entity,
        criteria: Criteria(tree.predicate, arguments),
      ),
    );
  }

  /// Deletes the aggregates that match [tree]; returns them, as they were
  /// stored.
  Future<List<T>> deleteByReturning(PartTree tree, List<Object?> arguments) {
    _calledTree(tree, arguments);
    return _write(
      () => store.deleteWhereAndReturn<T>(
        entity,
        criteria: Criteria(tree.predicate, arguments),
      ),
    );
  }

  // ------------------------------------------------------------- @Query

  /// Runs the `@Query` [method] (one of the `queries` given when the
  /// operations were created) with [arguments], in the order of its
  /// parameters; the result has the type the method returns.
  Future<R> query<R>(QueryMethod method, List<Object?> arguments) {
    final compiled = _compiled(method, arguments);
    if (compiled.isStream) {
      throw StateError(
        '$typeName.${method.name} returns a Stream: call queryStream',
      );
    }
    return _guarded<R>(
      () async => await _convertedResult(
        await Future<Object?>.sync(() => compiled.call(arguments)),
      ) as R,
    );
  }

  /// Runs the `@Query` [method] that returns a stream, read as the
  /// database sends the rows.
  Stream<E> queryStream<E>(QueryMethod method, List<Object?> arguments) {
    final compiled = _compiled(method, arguments);
    if (!compiled.isStream) {
      throw StateError(
        '$typeName.${method.name} returns a Future: call query',
      );
    }
    return _convertedStream(compiled.call(arguments)! as Stream<E>);
  }

  // [rows], each after _afterConvert when it is an aggregate; what a
  // callback or a listener throws reaches the listener as it is.
  Stream<E> _convertedStream<E>(Stream<E> rows) {
    if (!_needsAfterConvert) {
      return rows;
    }
    return rows
        .asyncMap((row) async => await _convertedResult(row) as E)
        .handleError(
          (Object error) {
            final failure = error as _LifecycleFailure;
            Error.throwWithStackTrace(failure.error, failure.stackTrace);
          },
          test: (error) => error is _LifecycleFailure,
        );
  }

  StringBasedJdbcQuery _compiled(QueryMethod method, List<Object?> arguments) {
    final compiled =
        _queries[method] ??
        (throw StateError(
          '$typeName.${method.name} was not given as a query when the '
          'operations were created',
        ));
    _called(method.name, method.parameters, arguments);
    return compiled;
  }

  StringBasedJdbcQuery? _compile(QueryMethod method, List<String> problems) {
    final where = '$typeName.${method.name}';
    final missing = StoreRequirement(
      method.name,
      DataStoreCapability.queries,
    ).problemWith(typeName, store);
    if (missing != null) {
      // Once, also when the build wrote the same requirement.
      if (!problems.contains(missing)) {
        problems.add(missing);
      }
      return null;
    }
    // The capability says the store runs SQL; the text is run by the JDBC
    // store's own template and dialect.
    if (store case final JdbcDataStore jdbc) {
      return StringBasedJdbcQuery.compile(
        typeName: typeName,
        method: method,
        entity: entity,
        store: jdbc,
        inTransaction: (body) => _inTransaction<Object?>(body),
        translateError: _translate,
        problems: problems,
        environment: environment,
        beanFactory: beanFactory,
        extensions: extensions,
        introspector: introspector,
        mappingContext: mappingContext,
      );
    }
    problems.add(
      '$where: @Query runs on the JDBC store; the ${store.name} store says '
      'it runs SQL but is no JdbcDataStore',
    );
    return null;
  }

  // --------------------------------------------------------------- @Procedure

  /// Calls the database function of the `@Procedure` [method] (one of the
  /// `functions` given when the operations were created) with
  /// [arguments], in the order of its parameters; the result has the type
  /// the method returns (`R` is `void` for a method that returns
  /// nothing).
  ///
  /// ```dart
  /// @override
  /// Future<List<Account>> over(int balance) =>
  ///     this.operations.procedure<List<Account>>(_over, [balance]);
  /// ```
  Future<R> procedure<R>(ProcedureMethod method, List<Object?> arguments) {
    final compiled = _function(method, arguments);
    if (compiled.isStream) {
      throw StateError(
        '$typeName.${method.name} returns a Stream: call procedureStream',
      );
    }
    return _guarded<R>(
      () async => await _convertedResult(
        await Future<Object?>.sync(() => compiled.call(arguments)),
      ) as R,
    );
  }

  /// Calls the database function of the `@Procedure` [method] that returns a
  /// stream: the function is called when the stream is listened to, and
  /// its rows are emitted one by one.
  ///
  /// ```dart
  /// @override
  /// Stream<Account> streamOver(int balance) =>
  ///     this.operations.procedureStream<Account>(_streamOver, [balance]);
  /// ```
  Stream<E> procedureStream<E>(
    ProcedureMethod method,
    List<Object?> arguments,
  ) {
    final compiled = _function(method, arguments);
    if (!compiled.isStream) {
      throw StateError(
        '$typeName.${method.name} returns a Future: call procedure',
      );
    }
    return _convertedStream(compiled.call(arguments)! as Stream<E>);
  }

  /// Runs the store query of [method] (a method with a store's own query
  /// annotation) with [arguments], in the order of its parameters; the
  /// result has the type the method returns (`R` is `void` for a method
  /// that returns nothing).
  ///
  /// ```dart
  /// @override
  /// Future<List<Note>> byTag(String tag) =>
  ///     this.operations.storeQuery<List<Note>>(_byTag, [tag]);
  /// ```
  ///
  /// A method that inserts ([StoreQueryMethod.inserts]) is a write: in a
  /// `required` transaction of the store, with the steps of [insert] on
  /// each aggregate it takes, before the store's one write of them all,
  /// and the `AfterSave` event and callbacks for each aggregate the store
  /// wrote. One that is given no aggregate sends nothing.
  ///
  /// ```dart
  /// @override
  /// Future<List<Reading>> insertNew(List<Reading> readings) =>
  ///     this.operations.storeQuery<List<Reading>>(_insertNew, [readings]);
  /// ```
  Future<R> storeQuery<R>(StoreQueryMethod method, List<Object?> arguments) {
    final compiled = _storeQuery(method, arguments);
    if (compiled.inserts) {
      return _write(
        () async => await _storeInsert(compiled, method, arguments) as R,
      );
    }
    if (compiled.isStream) {
      throw StateError(
        '$typeName.${method.name} returns a Stream: call storeQueryStream',
      );
    }
    return _guarded<R>(
      () async => await _convertedResult(
        await Future<Object?>.sync(() => compiled.call(arguments)),
      ) as R,
    );
  }

  /// Runs the store query of [method] that returns a stream: the query
  /// runs when the stream is listened to, and its rows are emitted one by
  /// one.
  ///
  /// ```dart
  /// @override
  /// Stream<Note> streamByTag(String tag) =>
  ///     this.operations.storeQueryStream<Note>(_streamByTag, [tag]);
  /// ```
  Stream<E> storeQueryStream<E>(
    StoreQueryMethod method,
    List<Object?> arguments,
  ) {
    final compiled = _storeQuery(method, arguments);
    if (!compiled.isStream) {
      throw StateError(
        '$typeName.${method.name} returns a Future: call storeQuery',
      );
    }
    return _convertedStream(compiled.call(arguments)! as Stream<E>);
  }

  // The aggregates of the parameter [method] inserts, each through the
  // steps of an insert, written by the store in one request; the result
  // the method returns of those written.
  Future<Object?> _storeInsert(
    StoreQuery compiled,
    StoreQueryMethod method,
    List<Object?> arguments,
  ) async {
    final index = method.parameters.indexOf(method.inserts!);
    final argument = arguments[index];
    final given = _aggregatesIn(argument, '$typeName.${method.name}', method);
    if (given.isEmpty) {
      return compiled.inserted(const []);
    }
    final prepared = [
      for (final aggregate in given) await _beforeWrite(aggregate, isNew: true),
    ];
    final written = await compiled.insert([
      for (final (position, value) in arguments.indexed)
        if (position != index)
          value
        else if (argument is T)
          prepared.single
        else
          prepared,
    ]);
    return compiled.inserted([
      for (final aggregate in written) await _afterWrite(aggregate! as T),
    ]);
  }

  // The aggregates of [argument], the parameter [method] inserts: one, or
  // an Iterable of them.
  List<T> _aggregatesIn(
    Object? argument,
    String where,
    StoreQueryMethod method,
  ) {
    final className = entity.introspection.className;
    String described(Object? value) =>
        value == null ? 'null' : IndefiniteArticle.before(value.runtimeType);
    return switch (argument) {
      final T aggregate => [aggregate],
      final Iterable<Object?> aggregates => [
        for (final aggregate in aggregates)
          if (aggregate is T)
            aggregate
          else
            throw InvalidDataAccessApiUsageException(
              '$where: ${method.inserts} holds ${described(aggregate)}, not '
              '${IndefiniteArticle.before(className)}',
            ),
      ],
      _ => throw InvalidDataAccessApiUsageException(
        '$where: ${method.inserts} is ${described(argument)}, not '
        '${IndefiniteArticle.before(className)} or an Iterable of them',
      ),
    };
  }

  StoreQuery _storeQuery(StoreQueryMethod method, List<Object?> arguments) {
    final compiled =
        _storeQueries[method] ??
        (throw StateError(
          '$typeName.${method.name} was not given as a store query when the '
          'operations were created',
        ));
    _called(method.name, method.parameters, arguments);
    return compiled;
  }

  FunctionQuery _function(ProcedureMethod method, List<Object?> arguments) {
    final compiled =
        _functions[method] ??
        (throw StateError(
          '$typeName.${method.name} was not given as a function when the '
          'operations were created',
        ));
    _called(method.name, method.parameters, arguments);
    return compiled;
  }

  // -------------------------------------------------------------- changes

  /// The committed changes of the rows that concern [tree] with
  /// [arguments] (a row that matches after the change or matched before
  /// it; every row for a tree without conditions), from the moment the
  /// stream is listened to until its subscription is cancelled, which
  /// stops the store's reporting. The subject of the tree (`find`,
  /// `First`, an `OrderBy`) does not matter: only its conditions do.
  ///
  /// The store filters as far as it can; what it cannot apply
  /// (`ChangeStreamDataStore.filtersChanges`) is applied here, with a
  /// [CriteriaMatcher]. Errors of the store are forwarded (as
  /// `DataAccessException` instances) and do not end the stream.
  ///
  /// Throws an `InvalidDataAccessApiUsageException` when the store reports
  /// no changes (a `StoreRequirement` of
  /// [DataStoreCapability.changes] finds it when the repository is
  /// created).
  ///
  /// ```dart
  /// @override
  /// Stream<RowChange<Book>> changesByShelf(String shelf) =>
  ///     this.operations.changes(_changesByShelf, [shelf]);
  /// ```
  Stream<RowChange<T>> changes(PartTree tree, List<Object?> arguments) {
    _calledTree(tree, arguments);
    final source = _changeSource(tree);
    return _guardedStream(() => _changes(source, tree, arguments));
  }

  /// The matches of [tree] as [list] reads them, emitted when the stream
  /// is listened to and again after every committed change that may
  /// concern them (see [changes]), by running the query again.
  ///
  /// - The queries never overlap: changes that arrive while one runs are
  ///   answered by exactly one more query after it, however many they
  ///   are, so the last list emitted is always read after the last
  ///   change.
  /// - A list is emitted after each query, also when it equals the one
  ///   before.
  /// - An error of a query or of the store's changes is forwarded and
  ///   does not end the stream: the next change queries again.
  /// - Cancelling the subscription stops the store's reporting; a paused
  ///   subscription queries nothing and catches up with one query when it
  ///   resumes. The stream has one listener.
  ///
  /// The queries run outside the transaction of the code that listens:
  /// listen outside a transaction, or expect the committed rows only.
  ///
  /// Throws an `InvalidDataAccessApiUsageException` when the store reports
  /// no changes.
  ///
  /// ```dart
  /// @override
  /// Stream<List<Book>> watchByShelf(String shelf, Sort sort) =>
  ///     this.operations.watch(_watchByShelf, [shelf], sort: sort);
  /// ```
  Stream<List<T>> watch(
    PartTree tree,
    List<Object?> arguments, {
    Sort? sort,
    Pageable? pageable,
  }) {
    _calledTree(tree, arguments, sort: sort, pageable: pageable);
    final source = _changeSource(tree);
    late final StreamController<List<T>> controller;
    StreamSubscription<RowChange<T>>? subscription;
    var querying = false;
    var stale = false;
    var cancelled = false;
    Future<void> refresh() async {
      if (querying) {
        stale = true;
        return;
      }
      querying = true;
      do {
        stale = false;
        try {
          // Outside the transaction of the code that listens, resumes or
          // commits: the committed rows, also after that transaction ended.
          final rows = await _guarded(
            () => TransactionSynchronizationManager.runInScope(() {
              TransactionSynchronizationManager.isolate();
              return _rows(tree, arguments, sort: sort, pageable: pageable);
            }),
          );
          if (!cancelled) {
            controller.add(rows);
          }
        } on Object catch (error, stackTrace) {
          if (!cancelled) {
            controller.addError(error, stackTrace);
          }
        }
      } while (stale && !cancelled && !controller.isPaused);
      querying = false;
    }

    controller = StreamController<List<T>>(
      onListen: () {
        // The changes first, so one that commits during the first query
        // is not lost.
        try {
          subscription = _changes(source, tree, arguments).listen(
            (_) => unawaited(refresh()),
            onError: (Object error, StackTrace stackTrace) =>
                controller.addError(_asDataAccess(error), stackTrace),
          );
        } on Object catch (error, stackTrace) {
          controller.addError(_asDataAccess(error), stackTrace);
        }
        unawaited(refresh());
      },
      onPause: () => subscription?.pause(),
      onResume: () {
        subscription?.resume();
        if (stale) {
          unawaited(refresh());
        }
      },
      onCancel: () {
        cancelled = true;
        return subscription?.cancel();
      },
    );
    return controller.stream;
  }

  // The store as a source of changes, or the misuse said clearly.
  ChangeStreamDataStore _changeSource(PartTree tree) {
    final store = this.store;
    if (store is ChangeStreamDataStore && store.capabilities.changes) {
      return store;
    }
    throw InvalidDataAccessApiUsageException(
      StoreRequirement(
            tree.methodName,
            DataStoreCapability.changes,
          ).problemWith(typeName, store) ??
          '$typeName.${tree.methodName}: the ${store.name} store says it '
              'reports changes but is no ChangeStreamDataStore',
    );
  }

  // The store's changes for the tree's conditions, filtered here when the
  // store did not apply all of them.
  Stream<RowChange<T>> _changes(
    ChangeStreamDataStore source,
    PartTree tree,
    List<Object?> arguments,
  ) {
    final criteria = Criteria(tree.predicate, arguments);
    if (criteria.isEmpty) {
      return source.changes<T>(entity);
    }
    final changes = source.changes<T>(entity, criteria: criteria);
    if (source.filtersChanges<T>(entity, criteria)) {
      return changes;
    }
    final matcher = CriteriaMatcher<T>(entity, criteria, converter: converter);
    return changes.where(matcher.concerns);
  }

  // The stream [open] gives, opened when it is listened to; what it fails
  // with (opening or later) is forwarded as a DataAccessException and
  // does not end it.
  Stream<E> _guardedStream<E>(Stream<E> Function() open) {
    late final StreamController<E> controller;
    StreamSubscription<E>? subscription;
    controller = StreamController<E>(
      onListen: () {
        try {
          subscription = open().listen(
            controller.add,
            onError: (Object error, StackTrace stackTrace) =>
                controller.addError(_asDataAccess(error), stackTrace),
            onDone: controller.close,
          );
        } on Object catch (error, stackTrace) {
          controller.addError(_asDataAccess(error), stackTrace);
          unawaited(controller.close());
        }
      },
      onPause: () => subscription?.pause(),
      onResume: () => subscription?.resume(),
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  Object _asDataAccess(Object error) => switch (error) {
    DataAccessException() || TransactionException() => error,
    _ => _translate(error),
  };

  // -------------------------------------------------------------- running

  // The rows of a derived find, in the window and the order its tree, sort
  // and pageable ask.
  Future<List<T>> _rows(
    PartTree tree,
    List<Object?> arguments, {
    Sort? sort,
    Pageable? pageable,
    Limit? limit,
    Lock? lock,
  }) => _select(
    tree,
    Criteria(tree.predicate, arguments),
    _windowOf(tree, pageable, limit),
    _sortOf(tree, sort, pageable),
    lock,
  );

  // The window a derived find reads: the one of [pageable] cut at the
  // name's First/Top, or the first rows [limit] allows (Spring Data makes
  // a page at offset 0 of a Limit).
  _Window _windowOf(PartTree tree, Pageable? pageable, Limit? limit) {
    final top = tree.subject.maxResults;
    if (limit == null) {
      return _Window.of(pageable, top);
    }
    final max = _maxOf('$typeName.${tree.methodName}', limit);
    return _Window(
      0,
      max == null || top == null ? max ?? top : math.min(max, top),
      null,
    );
  }

  // The rows of a derived find as [projection] (as [_rows] reads them).
  Future<List<Object?>> _rowsAs(
    TypeInfo<Object?> projection,
    PartTree tree,
    List<Object?> arguments, {
    Sort? sort,
    Pageable? pageable,
    Limit? limit,
    Lock? lock,
  }) => _selectAs(
    _projection(projection, tree),
    tree,
    Criteria(tree.predicate, arguments),
    _windowOf(tree, pageable, limit),
    _sortOf(tree, sort, pageable),
    lock,
  );

  // The projection of the entity into [type] for the method of [tree],
  // made once; its mistakes (a property of the class that names none of
  // the entity's, which the build checks) are an
  // `InvalidDataAccessApiUsageException`.
  DtoProjection _projection(TypeInfo<Object?> type, PartTree tree) =>
      _projections[type] ??= () {
        final problems = <String>[];
        final projection = DtoProjection.of(
          where: '$typeName.${tree.methodName}',
          type: type,
          entity: entity,
          converter: converter,
          introspector: introspector ?? converter.introspector,
          problems: problems,
          reader: switch (store) {
            final RowReadingDataStore reading => reading.valueReader,
            _ => null,
          },
          mappingContext: mappingContext,
        );
        if (projection == null) {
          throw InvalidDataAccessApiUsageException(problems.join('; '));
        }
        return projection;
      }();

  // The matches as [projection]: only what it takes, from a store that is a
  // `ProjectingDataStore` (when no lock is asked), else the aggregates
  // whole, each made into the class.
  Future<List<Object?>> _selectAs(
    DtoProjection projection,
    PartTree tree,
    Criteria criteria,
    _Window window,
    Sort sort,
    Lock? lock, {
    int extraRows = 0,
  }) async {
    if (store case final ProjectingDataStore projecting when lock == null) {
      final limit = window.limit;
      if (limit == 0) {
        return const [];
      }
      final rows = await projecting.findProjected<T>(
        entity,
        projection.shape,
        criteria: criteria,
        sort: sort,
        offset: window.offset,
        limit: limit == null ? null : limit + extraRows,
        distinct: tree.subject.distinct,
      );
      return projection.fromRows(rows, converter);
    }
    final aggregates = await _select(
      tree,
      criteria,
      window,
      sort,
      lock,
      extraRows: extraRows,
    );
    return [
      for (final aggregate in aggregates) projection.fromEntity(aggregate),
    ];
  }

  // The sort of the tree's name, then the Sort given, else the pageable's.
  Sort _sortOf(PartTree tree, Sort? sort, Pageable? pageable) =>
      tree.sort.and(sort ?? pageable?.sort ?? Sort.unsorted);

  Future<List<T>> _select(
    PartTree tree,
    Criteria criteria,
    _Window window,
    Sort sort,
    Lock? lock, {
    int extraRows = 0,
  }) {
    _requireLocks(lock, tree.methodName);
    final limit = window.limit;
    if (limit == 0) {
      return Future.syncValue(<T>[]);
    }
    return store
        .find<T>(
          entity,
          criteria: criteria,
          sort: sort,
          offset: window.offset,
          limit: limit == null ? null : limit + extraRows,
          distinct: tree.subject.distinct,
          lock: lock?.value,
          lockTimeout: lock?.timeout,
          skipLocked: lock?.skipLocked ?? false,
        )
        .then(_converted);
  }

  // A read with a lock never runs unlocked: on a store without locks it
  // is refused (the repository's requirements find it at startup when the
  // build wrote them).
  void _requireLocks(Lock? lock, String method) {
    if (lock == null) {
      return;
    }
    final problem = StoreRequirement(
      method,
      DataStoreCapability.locks,
    ).problemWith(typeName, store);
    if (problem != null) {
      throw InvalidDataAccessApiUsageException(problem);
    }
  }

  // The first row of a non-empty result that must have one row, unless the
  // name limits the results (First, Top).
  R _only<R>(PartTree tree, List<R> rows) {
    if (rows.length > 1 && tree.subject.maxResults == null) {
      throw IncorrectResultSizeDataAccessException(
        1,
        rows.length,
        message:
            '$typeName.${tree.methodName}: ${rows.length} results for a '
            'method that returns one (use First or Top, or return a List)',
      );
    }
    return rows.first;
  }

  // Emits [rows] when the stream is listened to.
  Stream<T> _emit(Future<List<T>> Function() rows) async* {
    yield* Stream<T>.fromIterable(await rows());
  }

  /// Runs [body], letting a `DataAccessException` through and wrapping
  /// any other error in one.
  Future<R> _guarded<R>(Future<R> Function() body) async {
    try {
      return await body();
    } on DataAccessException {
      rethrow;
    } on TransactionException {
      rethrow;
    } on _LifecycleFailure catch (failure) {
      // A callback's or a listener's own error reaches the caller as it
      // is (Spring translates only what it knows), after the rollback.
      Error.throwWithStackTrace(failure.error, failure.stackTrace);
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(_translate(error), stackTrace);
    }
  }

  // A write: atomic, and part of the caller's transaction when there is
  // one.
  Future<R> _write<R>(Future<R> Function() body) =>
      _guarded(() => _inTransaction(body));

  /// Runs [body] in a `required` transaction of the store: joins the
  /// caller's, or begins one that commits when [body] completes and rolls
  /// back when it fails.
  Future<R> _inTransaction<R>(Future<R> Function() body) {
    final manager = transactionManager;
    if (manager == null) {
      return body();
    }
    return runInTransaction<R>(
      manager,
      TransactionDefinition(name: '$typeName.write'),
      (_) => body(),
    );
  }

  DataAccessException _translate(Object error) {
    final message = '$typeName failed: $error';
    return switch (error) {
      ArgumentError() ||
      StateError() ||
      TypeError() ||
      UnsupportedError() ||
      FormatException() => InvalidDataAccessApiUsageException(
        message,
        cause: error,
      ),
      _ => DataAccessResourceFailureException(message, cause: error),
    };
  }

  Criteria _byId(ID id) => Criteria(_idPredicate, [id]);

  Future<T> _save(T instance) =>
      _store(instance, isNew: isNewStrategy.isNew(entity, instance));

  // The order of the auditing among the BeforeConvertCallbacks, Spring
  // Data's RelationalAuditingCallback's.
  static const _auditingOrder = 100;

  // The steps of a save (Spring Data JDBC's JdbcAggregateTemplate): whether
  // the aggregate is new was decided before any callback runs.
  Future<T> _store(T instance, {required bool isNew}) async {
    final aggregate = await _beforeWrite(instance, isNew: isNew);
    final saved = await (isNew
        ? store.insert<T>(entity, aggregate)
        : store.update<T>(entity, aggregate));
    return await _afterWrite(saved);
  }

  // The steps of a save before the write: the BeforeConvert event and
  // callbacks with the auditing among them, the BeforeSave event, the id of
  // a @Sequence for a new aggregate, the BeforeSave callbacks.
  Future<T> _beforeWrite(T instance, {required bool isNew}) async {
    var aggregate = instance;
    _publish(() => BeforeConvertEvent<T>(aggregate));
    var audited = auditing == null;
    for (final (order, callback, only) in _beforeConvert) {
      if (!audited && order > _auditingOrder) {
        aggregate = await _audit(aggregate, isNew: isNew);
        audited = true;
      }
      if (_takes(only, aggregate)) {
        aggregate = await _call(() => callback.onBeforeConvert(aggregate));
      }
    }
    if (!audited) {
      aggregate = await _audit(aggregate, isNew: isNew);
    }
    _publish(() => BeforeSaveEvent<T>(aggregate));
    if (isNew && _sequence != null) {
      aggregate = await _withSequenceId(aggregate, _sequence);
    }
    for (final (_, callback, only) in _beforeSave) {
      if (_takes(only, aggregate)) {
        aggregate = await _call(() => callback.onBeforeSave(aggregate));
      }
    }
    return aggregate;
  }

  // The steps of a save after the write: the AfterSave event and
  // callbacks of what the store wrote.
  Future<T> _afterWrite(T written) async {
    var saved = written;
    _publish(() => AfterSaveEvent<T>(saved));
    for (final (_, callback, only) in _afterSave) {
      if (_takes(only, saved)) {
        saved = await _call(() => callback.onAfterSave(saved));
      }
    }
    return saved;
  }

  // The callbacks of the aggregates of T, each kind in order (see
  // EntityCallback for which ones).
  late final List<(int, BeforeConvertCallback<Object>, TypeInfo<Object>?)>
  _beforeConvert = callbacks.forAggregates<BeforeConvertCallback<Object>, T>();
  late final List<(int, BeforeSaveCallback<Object>, TypeInfo<Object>?)>
  _beforeSave = callbacks.forAggregates<BeforeSaveCallback<Object>, T>();
  late final List<(int, AfterSaveCallback<Object>, TypeInfo<Object>?)>
  _afterSave = callbacks.forAggregates<AfterSaveCallback<Object>, T>();
  late final List<(int, AfterConvertCallback<Object>, TypeInfo<Object>?)>
  _afterConverts = callbacks.forAggregates<AfterConvertCallback<Object>, T>();
  late final List<(int, BeforeDeleteCallback<Object>, TypeInfo<Object>?)>
  _beforeDelete = callbacks.forAggregates<BeforeDeleteCallback<Object>, T>();
  late final List<(int, AfterDeleteCallback<Object>, TypeInfo<Object>?)>
  _afterDelete = callbacks.forAggregates<AfterDeleteCallback<Object>, T>();

  // Whether a callback for the instances of [only] (every aggregate when
  // null) is called for [aggregate], by its class as in Spring Data.
  static bool _takes(TypeInfo<Object>? only, Object aggregate) =>
      only == null || only.isInstance(aggregate);

  // What a callback returns, as T; what it throws, a _LifecycleFailure.
  Future<T> _call(FutureOr<Object> Function() callback) async {
    final Object result;
    try {
      result = await callback();
    } on Object catch (error, stackTrace) {
      throw _LifecycleFailure(error, stackTrace);
    }
    if (result is! T) {
      throw _LifecycleFailure(
        InvalidDataAccessApiUsageException(
          '$typeName: an entity callback returned '
          '${IndefiniteArticle.before(result.runtimeType)}, not '
          '${IndefiniteArticle.before(entity.introspection.className)}',
        ),
        StackTrace.current,
      );
    }
    return result;
  }

  // Publishes an event; what a listener throws, a _LifecycleFailure.
  void _publish(RelationalEvent<Object> Function() event) {
    try {
      events.publishEvent(event);
    } on Object catch (error, stackTrace) {
      throw _LifecycleFailure(error, stackTrace);
    }
  }

  // The auditing is a callback: what an auditor throws reaches the caller
  // as it is.
  Future<T> _audit(T aggregate, {required bool isNew}) {
    final handler = auditing!;
    return _call(
      () => isNew
          ? handler.markCreated<T>(entity, aggregate)
          : handler.markModified<T>(entity, aggregate),
    );
  }

  // The id of a new aggregate from its @Sequence, when it has none
  // (Spring Data JDBC's IdGeneratingEntityCallback).
  Future<T> _withSequenceId(T aggregate, Sequence sequence) {
    if (!entity.idProperty!.isUnsetId(converter.idOf(entity, aggregate))) {
      return Future.syncValue(aggregate);
    }
    final source = store;
    if (source is! SequenceDataStore) {
      throw InvalidDataAccessApiUsageException(
        StoreRequirement.ofInterface(
          DataStoreCapability.sequences,
          usedBy:
              '@Sequence on ${entity.introspection.className}.'
              '${entity.idProperty!.name}',
        ).problemWith(typeName, store)!,
      );
    }
    return source
        .nextSequenceValue(sequence)
        .then((id) => converter.withId(entity, aggregate, id));
  }

  Future<void> _deleteById(Object id) async {
    _publish(() => BeforeDeleteEvent<T>(id, null));
    await store.deleteById<T>(entity, id);
    _publish(() => AfterDeleteEvent<T>(id, null));
  }

  Future<void> _delete(T instance) async {
    final id = converter.idOf(entity, instance);
    if (id == null) {
      throw InvalidDataAccessApiUsageException(
        'Cannot delete ${entity.introspection.className}: its id is null',
      );
    }
    // The delete is of the instance given, as Spring Data JDBC makes it
    // before the callbacks run; what they return goes on to the AfterDelete
    // event and callbacks.
    final version = entity.versionProperty?.getValue(instance);
    _publish(() => BeforeDeleteEvent<T>(id, instance));
    var aggregate = instance;
    for (final (_, callback, only) in _beforeDelete) {
      if (_takes(only, aggregate)) {
        aggregate = await _call(() => callback.onBeforeDelete(aggregate));
      }
    }
    await store.deleteById<T>(entity, id, expectedVersion: version);
    _publish(() => AfterDeleteEvent<T>(id, aggregate));
    for (final (_, callback, only) in _afterDelete) {
      if (_takes(only, aggregate)) {
        aggregate = await _call(() => callback.onAfterDelete(aggregate));
      }
    }
  }

  // Whether reading an aggregate publishes an event or runs a callback.
  bool get _needsAfterConvert =>
      events.eventsEnabled || _afterConverts.isNotEmpty;

  // [aggregate] after the AfterConvertEvent and AfterConvertCallbacks.
  Future<T> _afterConvert(T aggregate) async {
    _publish(() => AfterConvertEvent<T>(aggregate));
    var result = aggregate;
    for (final (_, callback, only) in _afterConverts) {
      if (_takes(only, result)) {
        result = await _call(() => callback.onAfterConvert(result));
      }
    }
    return result;
  }

  // [rows], each after _afterConvert.
  Future<List<T>> _converted(List<T> rows) async {
    if (!_needsAfterConvert || rows.isEmpty) {
      return rows;
    }
    if (_afterConverts.isEmpty) {
      // Only the events: no await for each row.
      for (final row in rows) {
        _publish(() => AfterConvertEvent<T>(row));
      }
      return rows;
    }
    return [for (final row in rows) await _afterConvert(row)];
  }

  // The result of a @Query or @Procedure method, its aggregates after
  // _afterConvert: an aggregate, or a List, Set, Page or Slice of them;
  // other results (projections, scalars) as they are.
  Future<Object?> _convertedResult(Object? result) async {
    if (!_needsAfterConvert) {
      return result;
    }
    return switch (result) {
      final T aggregate => await _afterConvert(aggregate),
      final List<T> list => await _converted(list),
      final Set<T> set => (await _converted(set.toList())).toSet(),
      final Page<T> page => page.map(_next(await _converted(page.content))),
      final Slice<T> slice => slice.map(
        _next(await _converted(slice.content)),
      ),
      _ => result,
    };
  }

  // A function that returns the next of [converted] each time it is
  // called: Page.map and Slice.map go through the content in its order.
  static E Function(E) _next<E>(List<E> converted) {
    final rows = converted.iterator;
    return (_) => (rows..moveNext()).current;
  }

  // --------------------------------------------------------------- logging

  void _called(String method, List<String> names, List<Object?> arguments) {
    if (_log.isEnabled(SpringLogLevel.debug)) {
      _log.debug('$typeName.$method');
    }
    if (_log.isEnabled(SpringLogLevel.trace)) {
      _log.trace(
        '$typeName.$method(${LogValues.arguments(names, arguments)})',
      );
    }
  }

  late final Set<String> _jsonProperties = {
    for (final property in entity.properties)
      if (property.isJson) property.name,
  };

  // A `@Json` property is one value to a store: no store compares or
  // orders by it the same way, so a condition or an order on one is
  // refused here, whatever the store.
  void _refuseJson(String method, Iterable<String> conditions, Sort sort) {
    if (_jsonProperties.isEmpty) {
      return;
    }
    String refused(String what, String property) =>
        '$typeName.$method: a derived query cannot $what the @Json '
        'property ${entity.introspection.className}.$property: use @Query '
        "with the database's JSON operators on a SQL store, or @Procedure";
    for (final property in conditions) {
      if (_jsonProperties.contains(property)) {
        throw InvalidDataAccessApiUsageException(
          refused('filter by', property),
        );
      }
    }
    for (final order in sort.orders) {
      if (_jsonProperties.contains(order.property)) {
        // A sort often comes from a request (?sort=meta): a property the
        // caller may not sort by, as one that does not exist (a 400 in
        // the web starter's answers).
        throw PropertyReferenceException(
          order.property,
          entity.introspection.className,
          hint: refused('sort by', order.property),
        );
      }
    }
  }

  // A derived query: the arguments are named after the properties of the
  // parts that take them.
  void _calledTree(
    PartTree tree,
    List<Object?> arguments, {
    Sort? sort,
    Pageable? pageable,
    Limit? limit,
    ScrollPosition? position,
  }) {
    _refuseJson(
      tree.methodName,
      tree.parts.map((part) => part.path.first),
      _sortOf(tree, sort, pageable),
    );
    if (_log.isEnabled(SpringLogLevel.trace)) {
      _called(
        tree.methodName,
        [
          for (final part in tree.parts)
            for (var i = 0; i < part.type.argumentCount; i++) part.property,
          if (sort != null) 'sort',
          if (pageable != null) 'pageable',
          if (limit != null) 'limit',
          if (position != null) 'position',
        ],
        [...arguments, ?sort, ?pageable, ?limit, ?position],
      );
    } else {
      _called(tree.methodName, const [], const []);
    }
  }
}

// The part of a result a Pageable asks for, cut at the limit of First/Top.
final class _Window {
  const _Window(this.offset, this.limit, this.size);

  factory _Window.of(Pageable? pageable, int? max) {
    final paged = pageable != null && pageable.isPaged;
    final offset = paged ? pageable.offset : 0;
    final size = paged ? pageable.pageSize : null;
    int? limit;
    if (size == null) {
      limit = max;
    } else if (max == null) {
      limit = size;
    } else {
      limit = (max - offset).clamp(0, size);
    }
    return _Window(offset, limit, size);
  }

  final int offset;

  /// The most rows of the window; null for no limit.
  final int? limit;

  /// The page size; null when unpaged.
  final int? size;
}

// An error a callback or a listener threw, carried through the
// transaction (which rolls back) to reach the caller unchanged.
final class _LifecycleFailure implements Exception {
  _LifecycleFailure(this.error, this.stackTrace);

  final Object error;
  final StackTrace stackTrace;
}
