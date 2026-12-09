import 'package:spring_boot_starter_data/src/mapping/persistent_entity.dart';
import 'package:spring_boot_starter_data/src/repository/query/store_query_method.dart';
import 'package:spring_boot_starter_data/src/store/data_store.dart';

/// A [DataStore] with a query language of its own: it runs the repository
/// methods annotated with the annotation that carries `@QueryAnnotation`
/// with its name (the Supabase starter's `@PostgrestQuery`), as a SQL
/// store runs the text of `@Query`.
///
/// When a repository is created, `RepositoryOperations` asks the store
/// whether the annotation of each such method is its own
/// ([runsStoreQuery]) and what is wrong with the method
/// ([storeQueryProblems]), and reports the answers with the repository's
/// other problems. A call then gets the rows of [runStoreQuery], read as
/// the rows of a `@Query`: the entity whole (through
/// `RowReadingDataStore.readAggregates` when the store is one), a described
/// class by the names of its properties, a simple type from the single
/// column.
///
/// ```dart
/// final class DocumentStore implements StoreQueryDataStore {
///   @override
///   bool runsStoreQuery(StoreQueryMethod method) =>
///       method.annotation is DocumentQuery;
///   ...
/// }
/// ```
///
/// Spring (Java): the `QueryLookupStrategy` of a store module, which turns
/// a method with the module's own `@Query` into its `RepositoryQuery`.
abstract interface class StoreQueryDataStore implements DataStore {
  /// Whether the annotation of [method] is the one this store runs.
  bool runsStoreQuery(StoreQueryMethod method);

  /// What is wrong with [method] (called [where] in messages:
  /// `NoteRepository.byTag`) on [entity], found before any call: a
  /// sentence each, naming [where]; empty when all is well.
  List<String> storeQueryProblems(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  );

  /// The SpEL of the `:#{...}` places of [method]'s text, in the order of
  /// the text: the repository evaluates them at each call, as those of a
  /// `@Query`, and gives their values to [runStoreQuery]. Empty for a text
  /// without any, or a language that has none.
  List<String> storeQueryExpressions(StoreQueryMethod method);

  /// The rows the query of [method] on [entity] gives, with [arguments] by
  /// the names of the method's parameters and [expressions], the values
  /// of its `:#{...}` places in the order of [storeQueryExpressions]; each
  /// row by column, as the store has it.
  Future<List<Map<String, Object?>>> runStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
  });
}
