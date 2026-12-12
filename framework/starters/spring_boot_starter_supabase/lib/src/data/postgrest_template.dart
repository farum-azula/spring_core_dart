import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_data_store.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_insert.dart';

/// Inserts the entities of any table of the REST store (`supabase`) in one
/// request, skipping or merging the rows whose key is already there,
/// without a repository interface: what `@PostgrestInsert` does on a
/// repository method, with the same steps (the entity callbacks and
/// events, the auditing, an id the database gives) and the same checks.
///
/// ```dart
/// @Service()
/// class ReadingImport {
///   ReadingImport(this.postgrest);
///
///   final PostgrestTemplate postgrest;
///
///   // One page of the source: the readings already there are skipped.
///   Future<List<Reading>> importPage(List<Reading> page) =>
///       postgrest.insertAll(page);
///
///   // Corrections, merged into the rows already there.
///   Future<List<Reading>> record(List<Reading> readings) =>
///       postgrest.insertAll(
///         readings,
///         onConflict: ['id'],
///         duplicates: Duplicates.merge,
///       );
/// }
/// ```
///
/// The starter declares one as the `postgrestTemplate` bean when
/// `spring.supabase.url` is set. A mistake of the arguments (a column the
/// entity does not have, a merge into an entity with `@Version`) fails the
/// returned `Future` with a `StateError` naming it, before any request;
/// the build checks the same on an annotated method, and only the build
/// names the closest column to a misspelt one.
///
/// Spring (Java): none; `MongoTemplate.insert(Collection, Class)` and
/// `upsert` of Spring Data MongoDB are the closest.
final class PostgrestTemplate {
  /// A template on the REST store of [factory].
  PostgrestTemplate(this.factory);

  /// The factory of the repositories, whose store and entities it uses.
  final RepositoryFactory factory;

  // The operations and the method of each entity type, result and
  // annotation, made on first use.
  final _inserts = <String, _Insert>{};

  /// Inserts [instances] in one request; returns those written (for
  /// [Duplicates.ignore] the new ones, for [Duplicates.merge] every one).
  /// [onConflict] names the columns of the key a row already there is
  /// found by; empty is the primary key, with [Duplicates.ignore] only.
  /// No instance is no request.
  Future<List<T>> insertAll<T extends Object>(
    Iterable<T> instances, {
    List<String> onConflict = const [],
    Duplicates duplicates = Duplicates.ignore,
  }) => _run<T, List<T>>(
    PostgrestInsert(onConflict: onConflict, duplicates: duplicates),
    instances,
    QueryShape.list,
    ClassType<T>(),
  );

  /// Inserts [instance] as [insertAll] does; returns it written, or null
  /// when it was skipped.
  Future<T?> insert<T extends Object>(
    T instance, {
    List<String> onConflict = const [],
    Duplicates duplicates = Duplicates.ignore,
  }) => _run<T, T?>(
    PostgrestInsert(onConflict: onConflict, duplicates: duplicates),
    instance,
    QueryShape.single,
    ClassType<T>(nullable: true),
  );

  // [argument] inserted by the method of [annotation] that returns [shape]
  // of [element]; a mistake of the method fails the Future, not the call.
  Future<R> _run<T extends Object, R>(
    PostgrestInsert annotation,
    Object argument,
    QueryShape shape,
    TypeInfo<Object?> element,
  ) => Future.sync(() {
    final key = [
      T,
      shape.name,
      annotation.duplicates.name,
      ...annotation.onConflict,
    ].join(' ');
    final insert = _inserts[key] ??= _Insert.of<T>(
      factory,
      StoreQueryMethod(
        shape == QueryShape.list ? 'insertAll' : 'insert',
        annotation,
        store: PostgrestDataStore.storeName,
        annotationName: 'PostgrestInsert',
        parameters: const ['instances'],
        shape: shape,
        element: element,
        inserts: 'instances',
      ),
    );
    return insert.operations.storeQuery<R>(insert.method, [argument]);
  });
}

// The operations of an entity type with the one method they run.
final class _Insert {
  const _Insert(this.operations, this.method);

  // The operations of T on the REST store, checked with [method].
  static _Insert of<T extends Object>(
    RepositoryFactory factory,
    StoreQueryMethod method,
  ) => _Insert(
    factory.operations<T, Object>(
      'PostgrestTemplate<$T>',
      annotations: const [UseStore(PostgrestDataStore.storeName)],
      storeQueries: [method],
    ),
    method,
  );

  final RepositoryOperations<Object, Object> operations;
  final StoreQueryMethod method;
}
