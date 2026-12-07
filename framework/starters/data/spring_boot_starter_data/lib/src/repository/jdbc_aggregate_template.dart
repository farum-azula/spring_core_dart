import 'package:spring_boot_starter_data/src/annotations.dart';
import 'package:spring_boot_starter_data/src/repository/page.dart';
import 'package:spring_boot_starter_data/src/repository/repository_factory.dart';
import 'package:spring_boot_starter_data/src/repository/repository_operations.dart';
import 'package:spring_boot_starter_data/src/repository/sort.dart';

/// Saves, inserts, updates, finds and deletes the aggregates of any entity
/// without a repository interface, with the steps of a repository: the
/// callbacks, the events, the auditing, the ids of `@Sequence`, the
/// transactions of the store.
///
/// It is the place for an aggregate whose id the application gives, such
/// as a note made on a device and sent to the server with its id: a
/// repository's `save` would update it (its id is set), [insert] inserts
/// it, [update] updates it, whatever the id and the version say.
///
/// ```dart
/// @Service()
/// class NoteSync {
///   NoteSync(this.aggregates);
///
///   final JdbcAggregateTemplate aggregates;
///
///   Future<Note> received(Note note) => aggregates.insert(note);
/// }
/// ```
///
/// The starter declares one as the `jdbcAggregateTemplate` bean. It works
/// on the store of the repositories without `@UseStore` (the
/// `spring.data.store`); a template made with a `store` or a `dataSource`
/// works on that one, as `@UseStore` and `@UseDataSource` choose a
/// repository's.
///
/// Spring (Java): `org.springframework.data.jdbc.core.JdbcAggregateTemplate`
/// (`JdbcAggregateOperations`), which works on its JDBC data source only;
/// here on any store of the application. The entity type is the type
/// argument (`findById<Note>(id)`), not a `Class` parameter.
final class JdbcAggregateTemplate {
  /// A template on the stores of [factory]: the default one, or the store
  /// named [store] (`memory`, `jdbc`) of the data source [dataSource].
  JdbcAggregateTemplate(this.factory, {String? store, String? dataSource})
    : _annotations = [
        if (store != null) UseStore(store),
        if (dataSource != null) UseDataSource(dataSource),
      ];

  /// The factory of the repositories, whose stores and entities it uses.
  final RepositoryFactory factory;

  final List<Object> _annotations;

  final _operations = <Type, RepositoryOperations<Object, Object>>{};

  RepositoryOperations<T, Object> _of<T extends Object>() =>
      _operations.putIfAbsent(
        T,
        () => factory.operations<T, Object>(
          'JdbcAggregateTemplate<$T>',
          annotations: _annotations,
        ),
      ) as RepositoryOperations<T, Object>;

  // [call] on the operations of T: an entity whose operations cannot be
  // made (a store that cannot do what it asks) fails the Future, not the
  // call.
  Future<R> _on<T extends Object, R>(
    Future<R> Function(RepositoryOperations<T, Object> operations) call,
  ) => Future.sync(() => call(_of<T>()));

  /// Inserts [instance] when it is new, else updates it, as a repository's
  /// `save`; returns it saved.
  Future<T> save<T extends Object>(T instance) =>
      _on<T, T>((operations) => operations.save(instance));

  /// Saves each of [instances] as [save] does, atomically.
  Future<List<T>> saveAll<T extends Object>(Iterable<T> instances) =>
      _on<T, List<T>>((operations) => operations.saveAll(instances));

  /// Inserts [instance] whatever its id and version say; returns it
  /// inserted.
  Future<T> insert<T extends Object>(T instance) =>
      _on<T, T>((operations) => operations.insert(instance));

  /// Inserts each of [instances] as [insert] does, atomically.
  Future<List<T>> insertAll<T extends Object>(Iterable<T> instances) =>
      _on<T, List<T>>((operations) => operations.insertAll(instances));

  /// Updates [instance] whatever its id and version say; returns it
  /// updated.
  Future<T> update<T extends Object>(T instance) =>
      _on<T, T>((operations) => operations.update(instance));

  /// Updates each of [instances] as [update] does, atomically.
  Future<List<T>> updateAll<T extends Object>(Iterable<T> instances) =>
      _on<T, List<T>>((operations) => operations.updateAll(instances));

  /// The aggregate of type [T] with id [id], or null.
  Future<T?> findById<T extends Object>(Object id) =>
      _on<T, T?>((operations) => operations.findById(id));

  /// Whether an aggregate of type [T] with id [id] exists.
  Future<bool> existsById<T extends Object>(Object id) =>
      _on<T, bool>((operations) => operations.existsById(id));

  /// Every aggregate of type [T].
  Future<List<T>> findAll<T extends Object>() =>
      _on<T, List<T>>((operations) => operations.findAll());

  /// Every aggregate of type [T], ordered by [sort].
  Future<List<T>> findAllSorted<T extends Object>(Sort sort) =>
      _on<T, List<T>>((operations) => operations.findAllSorted(sort));

  /// One page of the aggregates of type [T].
  Future<Page<T>> findAllPaged<T extends Object>(Pageable pageable) =>
      _on<T, Page<T>>((operations) => operations.findAllPaged(pageable));

  /// The aggregates of type [T] whose ids are among [ids].
  Future<List<T>> findAllById<T extends Object>(Iterable<Object> ids) =>
      _on<T, List<T>>((operations) => operations.findAllById(ids));

  /// The number of aggregates of type [T].
  Future<int> count<T extends Object>() =>
      _on<T, int>((operations) => operations.count());

  /// Deletes [instance] with its children, checking its version.
  Future<void> delete<T extends Object>(T instance) =>
      _on<T, void>((operations) => operations.delete(instance));

  /// Deletes each of [instances] as [delete] does.
  Future<void> deleteAllOf<T extends Object>(Iterable<T> instances) =>
      _on<T, void>((operations) => operations.deleteAllOf(instances));

  /// Deletes the aggregate of type [T] with id [id].
  Future<void> deleteById<T extends Object>(Object id) =>
      _on<T, void>((operations) => operations.deleteById(id));

  /// Deletes the aggregates of type [T] whose ids are among [ids].
  Future<void> deleteAllById<T extends Object>(Iterable<Object> ids) =>
      _on<T, void>((operations) => operations.deleteAllById(ids));

  /// Deletes every aggregate of type [T].
  Future<void> deleteAll<T extends Object>() =>
      _on<T, void>((operations) => operations.deleteAll());
}
