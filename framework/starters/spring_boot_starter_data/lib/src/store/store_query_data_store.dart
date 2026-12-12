import 'package:spring_boot_starter_data/src/mapping/persistent_entity.dart';
import 'package:spring_boot_starter_data/src/repository/query/store_query_method.dart';
import 'package:spring_boot_starter_data/src/repository/sort.dart';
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
  ///
  /// [window] is the order and the window of the method's `Pageable`
  /// parameter (`StoreQueryMethod.pageable`), null for a method without
  /// one: the store adds them to its text. The argument of a `Limit`
  /// parameter (`StoreQueryMethod.limit`) is the most rows the text reads:
  /// the store adds it as a limit of the text's own, unless it is null or
  /// unlimited.
  Future<List<Map<String, Object?>>> runStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
    StoreQueryWindow? window,
  });

  /// How many rows the query of [method] on [entity] matches, without a
  /// window: the total of a `Page`. [arguments] and [expressions] are
  /// those of [runStoreQuery].
  Future<int> countStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
  });
}

/// A [StoreQueryDataStore] whose queries can be scrolled: a method that
/// returns a `Window` and takes a `ScrollPosition`
/// (`StoreQueryMethod.scrollPosition`), a `Pageable`, or both.
///
/// The text of such a method gives the order of its rows and the size of
/// its windows (the `order=` and `limit=` of the Supabase starter's
/// `@PostgrestQuery`, or its `Limit` parameter). With a `Pageable`, the
/// page gives them instead, and its offset is where the window starts
/// when the method takes no `ScrollPosition`. The repository asks for them
/// ([storeQueryScroll]), adds the id as the last key of a keyset scroll
/// (reversing the order for a backward one), and gives [runStoreQuery] a
/// [StoreQueryWindow] that replaces the text's order and limit: the
/// order, the keys the rows come after ([StoreQueryWindow.keyset]), the
/// first row of an offset scroll and one row more than the size. The rows
/// it answers hold the columns of the keys ([StoreQueryWindow.keys]),
/// which the positions of the window are made of. A repository whose
/// store is not one refuses a `Window` method when it is created.
///
/// Spring (Java): the scroll support of a store module's
/// `RepositoryQuery` (`ScrollDelegate`).
abstract interface class ScrollingStoreQueryDataStore
    implements StoreQueryDataStore {
  /// The order of the rows of [method]'s text on [entity], in the entity's
  /// properties, and the size of its windows (null for every row), for a
  /// call with [arguments] and [expressions] (those of [runStoreQuery]):
  /// the size may be a parameter of the text.
  StoreQueryScroll storeQueryScroll(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
  });
}

/// The order and the size of the windows of a scrolled store query, as its
/// text gives them ([ScrollingStoreQueryDataStore.storeQueryScroll]).
///
/// ```dart
/// // @PostgrestQuery('author=eq.:author&order=created_at.desc&limit=20')
/// StoreQueryScroll(
///   sort: Sort([SortOrder.desc('createdAt')]),
///   size: 20,
/// );
/// ```
///
/// Spring (Java): the `Sort` and the `Limit` of a store module's query.
final class StoreQueryScroll {
  /// Windows of [size] rows (null for every row) in the order of [sort].
  const StoreQueryScroll({this.sort = Sort.unsorted, this.size});

  /// The order, in the entity's properties.
  final Sort sort;

  /// The number of rows of a window; null for every row.
  final int? size;

  @override
  String toString() => 'StoreQueryScroll(sort: $sort, size: $size)';
}

/// The order and the window a `Pageable` parameter gives a store query:
/// the rows of [sort] from the [offset]-th on, at most [limit] of them
/// (none for an unpaged `Pageable`). A `Slice` asks for one row more than
/// its size, to know whether another follows.
///
/// A scrolled query (a `ScrollPosition` parameter, a `Window` result) gets
/// one too, with the rows after [keyset] for a keyset scroll and the
/// columns of the [keys] to read with the text's own (see
/// [ScrollingStoreQueryDataStore]).
///
/// ```dart
/// // PageRequest.of(2, 20, Sort.by(['title'])) for a Page:
/// StoreQueryWindow(sort: Sort.by(['title']), offset: 40, limit: 20);
/// ```
///
/// Spring (Java): the `Pageable` a store module's `RepositoryQuery` applies
/// to its query (`Query.with(Pageable)` of Spring Data MongoDB).
final class StoreQueryWindow {
  /// The rows of [sort] from [offset] on, at most [limit]; after [keyset]
  /// when given, with the columns of [keys].
  const StoreQueryWindow({
    this.sort = Sort.unsorted,
    this.offset = 0,
    this.limit,
    this.keyset,
    this.keys = const [],
  });

  /// The order, in the entity's properties.
  final Sort sort;

  /// How many rows to skip.
  final int offset;

  /// The most rows; null for no limit.
  final int? limit;

  /// The keys the rows come after (a keyset scroll past its start): the
  /// store adds the condition to the text's filters. Null for none.
  final KeysetCondition? keyset;

  /// The properties whose columns every row must hold, beside those the
  /// text reads: the keys of a keyset scroll, which its positions keep.
  final List<PersistentProperty> keys;

  @override
  String toString() =>
      'StoreQueryWindow(sort: $sort, offset: $offset, limit: $limit'
      '${keyset == null ? '' : ', $keyset'})';
}
