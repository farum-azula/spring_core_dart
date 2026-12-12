import 'package:spring_boot_starter_data/src/annotations.dart';
import 'package:spring_boot_starter_data/src/mapping/persistent_entity.dart';
import 'package:spring_boot_starter_data/src/query/part_tree.dart';
import 'package:spring_boot_starter_data/src/repository/sort.dart';
import 'package:spring_boot_starter_data/src/store/data_store_capabilities.dart';

/// A condition on the columns of an entity's own table, in a form every
/// store can use: the parts of a derived query's name and the values that
/// are bound to them.
///
/// [predicate] is a disjunction of conjunctions, as a `PartTree` has it:
/// an entity matches when all the parts of at least one [OrPart] hold; no
/// alternative at all matches everything. [arguments] holds the values the
/// parts take, in the order the parts appear (the `OrPart` instances in order,
/// and in each the parts in order): a part consumes
/// `PartType.argumentCount` of them (none for `isNull`, two for
/// `between`, one for the rest; `in` and `notIn` take one collection). A
/// store may run the predicate itself (the in-memory store) or turn it
/// into a `WHERE` clause with bind parameters (a SQL store); nothing in
/// it is a closure, so both are possible.
///
/// The values are the ones the repository method was called with: a store
/// converts them as it converts column values (an enum is its `name`, an
/// `AggregateReference` its id).
///
/// ```dart
/// // findByTitleAndYearGreaterThan('Dune', 1960)
/// final criteria = Criteria(tree.predicate, ['Dune', 1960]);
/// ```
///
/// Spring (Java): `org.springframework.data.relational.core.query.Criteria`
/// (and, for the bound values, `RelationalParametersParameterAccessor`).
final class Criteria {
  /// A condition made of [predicate] with [arguments] bound to its parts.
  Criteria(this.predicate, List<Object?> arguments)
    : arguments = List.unmodifiable(arguments),
      keyset = null,
      _filter = null {
    final needed = _argumentCount(predicate);
    if (needed != arguments.length) {
      throw ArgumentError.value(
        arguments,
        'arguments',
        'the predicate needs $needed argument(s), not ${arguments.length}',
      );
    }
  }

  /// The rows [criteria] matches (every row without it) that come after
  /// [keyset]: the condition of a window of keyset scrolling.
  ///
  /// [predicate] and [arguments] hold both, the keyset written as
  /// alternatives (`a > ? or (a = ? and b > ?)`) joined to each
  /// alternative of [criteria], so a store that reads only them finds the
  /// right rows. A store that writes a keyset its own way (a SQL store as
  /// one comparison of row values, `(a, b) > (?, ?)`) reads [filter] and
  /// [keyset] instead.
  factory Criteria.after(Criteria? criteria, KeysetCondition keyset) {
    final filter = criteria ?? Criteria(const [], const []);
    final after = keyset.alternatives;
    if (filter.predicate.isEmpty) {
      return Criteria._after(after.predicate, after.arguments, keyset, filter);
    }
    final predicate = <OrPart>[];
    final arguments = <Object?>[];
    var next = 0;
    for (final or in filter.predicate) {
      final count = _argumentCount([or]);
      final own = filter.arguments.sublist(next, next + count);
      next += count;
      var nextKey = 0;
      for (final alternative in after.predicate) {
        final keyCount = _argumentCount([alternative]);
        predicate.add(OrPart([...or.parts, ...alternative.parts]));
        arguments
          ..addAll(own)
          ..addAll(after.arguments.sublist(nextKey, nextKey + keyCount));
        nextKey += keyCount;
      }
    }
    return Criteria._after(predicate, arguments, keyset, filter);
  }

  Criteria._after(
    this.predicate,
    List<Object?> arguments,
    this.keyset,
    this._filter,
  ) : arguments = List.unmodifiable(arguments);

  /// The alternatives: an entity matches when one of them matches.
  final List<OrPart> predicate;

  /// The bound values, in the order of the parts.
  final List<Object?> arguments;

  /// The keyset the rows come after ([Criteria.after]); null for a
  /// condition without one. [predicate] holds it too.
  final KeysetCondition? keyset;

  final Criteria? _filter;

  /// The condition without its [keyset]: this one when it has none.
  Criteria get filter => _filter ?? this;

  /// Whether the condition has no part: it matches every entity.
  bool get isEmpty => predicate.every((or) => or.parts.isEmpty);

  static int _argumentCount(List<OrPart> predicate) => predicate
      .expand((or) => or.parts)
      .fold<int>(0, (sum, part) => sum + part.type.argumentCount);

  @override
  String toString() => predicate.isEmpty ? 'all' : predicate.join(' or ');
}

/// The rows that come after [values] in the order of [orders]: the
/// condition that starts a window of keyset scrolling.
///
/// [orders] are the order the rows are read in, the id last (so no two
/// rows are equal), and [values] the values of their properties in the
/// last row of the previous window, one for each order and never null. A
/// row comes after them when, at the first property where it differs, it
/// is greater for an ascending order and smaller for a descending one; an
/// order that ignores case compares the lower-cased text.
///
/// ```dart
/// // createdAt descending, then id ascending, after (t, 7):
/// // created_at < t or (created_at = t and id > 7)
/// KeysetCondition(
///   const [SortOrder.desc('createdAt'), SortOrder.asc('id')],
///   [t, 7],
/// );
/// ```
///
/// Spring (Java): the keyset predicate of Spring Data JPA's
/// `KeysetScrollSpecification`.
final class KeysetCondition {
  /// The rows after [values] in the order of [orders].
  KeysetCondition(List<SortOrder> orders, List<Object?> values)
    : orders = List.unmodifiable(orders),
      values = List.unmodifiable(values) {
    if (orders.isEmpty || orders.length != values.length) {
      throw ArgumentError.value(
        values,
        'values',
        'one value for each of the ${orders.length} order(s) is needed',
      );
    }
  }

  /// The orders, the id last.
  final List<SortOrder> orders;

  /// The values of the orders' properties, in their order.
  final List<Object?> values;

  /// Whether every order has the same direction: the keyset is then one
  /// comparison of row values, `(a, b) > (?, ?)`.
  bool get isUniform =>
      orders.every((order) => order.direction == orders.first.direction);

  /// The keyset as alternatives of conjunctions, in the parts of a derived
  /// query: for each order, the earlier ones equal and this one after.
  ({List<OrPart> predicate, List<Object?> arguments}) get alternatives {
    final predicate = <OrPart>[];
    final arguments = <Object?>[];
    for (var index = 0; index < orders.length; index++) {
      final order = orders[index];
      predicate.add(
        OrPart([
          for (final equal in orders.take(index))
            Part(equal.property, PartType.simpleProperty, equal.ignoreCase),
          Part(
            order.property,
            order.isAscending ? PartType.greaterThan : PartType.lessThan,
            order.ignoreCase,
          ),
        ]),
      );
      arguments.addAll(values.take(index + 1));
    }
    return (predicate: predicate, arguments: arguments);
  }

  @override
  String toString() => 'after (${values.join(', ')}) in ${orders.join(', ')}';
}

/// What a repository stores aggregates in.
///
/// A store works on whole aggregates, described by a [PersistentEntity]:
/// the root entity and, with it, the children of its `@MappedCollection`
/// properties, which are written and read with the root and never alone.
/// The instances it takes and gives are the application's objects; what it
/// keeps is its own business (rows), so an instance it returns is always
/// a copy that the application may change without changing the store.
///
/// Every method takes the entity (the table and columns), so one store
/// serves every repository. Failures are `DataAccessException` instances:
/// `DuplicateKeyException`, `OptimisticLockingFailureException`,
/// `IncorrectUpdateSemanticsDataAccessException` and so on.
///
/// The in-memory store is the first implementation; a SQL store and a
/// Supabase store implement the same methods. The decisions that belong to
/// a store, and not to the repository, are made here: the generation of
/// ids, the value of a `@Version` after a write and the check of its old
/// value.
///
/// What a store has beyond these methods it says in [capabilities], and
/// offers through an interface of its own: `TransactionalDataStore`
/// (transactions), `FunctionDataStore` (database functions),
/// `ChangeStreamDataStore` (the changes of its rows). A store that is not
/// SQL implements [DataStore] and the interfaces it can; a repository that
/// uses more fails when it is created.
///
/// Spring (Java):
/// `org.springframework.data.jdbc.core.JdbcAggregateOperations` (its
/// implementation `JdbcAggregateTemplate`, over `DataAccessStrategy`).
abstract interface class DataStore {
  /// The name of the store (`memory`, later `sql`): what
  /// `@UseStore('...')` selects.
  String get name;

  /// What the store can do beyond the methods here: transactions, locks,
  /// the SQL of `@Query`, database functions, a stream of changes. A
  /// repository whose methods need what the store lacks is refused when it
  /// is created.
  DataStoreCapabilities get capabilities;

  /// Inserts [instance] as a new aggregate, with its children, and returns
  /// the instance as stored.
  ///
  /// A null `@Id` that the store can generate is generated (in memory: an
  /// `int` counted per table from 1, a `String` as a random UUID; in SQL:
  /// left out of the insert and read back, an identity column or the
  /// column's default); an id that is set is used as it is. The id of a
  /// `@Sequence` is not the store's to generate here: the repository takes
  /// it from a `SequenceDataStore` before the insert. A `@Version` becomes
  /// 1 for an `int` and the current time for a `DateTime`. The returned
  /// instance carries both (it is a copy when the properties are `final`):
  /// callers must use it and not [instance].
  ///
  /// Throws `DuplicateKeyException` when the id exists, and
  /// `InvalidDataAccessApiUsageException` when the id is null and cannot
  /// be generated.
  Future<T> insert<T extends Object>(
    PersistentEntity<T> entity,
    T instance,
  );

  /// Replaces the stored aggregate with the id of [instance] by [instance],
  /// children included (the old children are removed), and returns the
  /// instance as stored.
  ///
  /// With a `@Version`, the stored version must equal [expectedVersion],
  /// by default the version [instance] carries (the one it was loaded
  /// with); the stored version is then raised (an `int` by one, a
  /// `DateTime` to the current time) and the returned instance carries it.
  /// A different version, or no such aggregate, is an
  /// `OptimisticLockingFailureException`. Without a `@Version`, no such
  /// aggregate is an `IncorrectUpdateSemanticsDataAccessException`.
  Future<T> update<T extends Object>(
    PersistentEntity<T> entity,
    T instance, {
    Object? expectedVersion,
  });

  /// Removes the aggregate with [id] and its children, and tells whether
  /// there was one.
  ///
  /// With [expectedVersion] the stored version must be equal: another
  /// version, or no such aggregate, is an
  /// `OptimisticLockingFailureException`. Without it nothing is checked and
  /// a missing aggregate is no error.
  Future<bool> deleteById<T extends Object>(
    PersistentEntity<T> entity,
    Object id, {
    Object? expectedVersion,
  });

  /// The aggregate with [id], or null.
  ///
  /// With [lock] the row is locked until the transaction ends, as
  /// [find] does ([lockTimeout], [skipLocked]: a locked row is then null).
  Future<T?> findById<T extends Object>(
    PersistentEntity<T> entity,
    Object id, {
    LockMode? lock,
    Duration? lockTimeout,
    bool skipLocked = false,
  });

  /// The aggregates with one of [ids], in the table's order; ids without an
  /// aggregate are skipped.
  Future<List<T>> findAllById<T extends Object>(
    PersistentEntity<T> entity,
    Iterable<Object> ids,
  );

  /// The aggregates that match [criteria] (all without it), in the order
  /// of [sort] (the table's order for equal keys and without a sort),
  /// without the duplicates when [distinct], then skipping the first
  /// [offset] and keeping at most [limit].
  ///
  /// Throws `InvalidDataAccessApiUsageException` when the criteria or the
  /// sort name a property that is not a column of the entity.
  ///
  /// **Locks** (`@Lock`): with [lock] the rows read are locked until the
  /// transaction ends. A SQL store maps it to `for update`
  /// ([LockMode.pessimisticWrite]) or `for share`
  /// ([LockMode.pessimisticRead]); [lockTimeout] to `nowait` (zero) or
  /// `lock_timeout` (the longest wait; null for the store's default); and
  /// [skipLocked] to `skip locked` (rows another transaction has locked
  /// are left out, and do not count for [offset] and [limit]). A lock that
  /// cannot be had is a `CannotAcquireLockException`. A read with a lock
  /// outside a transaction is an `IllegalTransactionStateException`: it
  /// never runs unlocked. Readers share a `pessimisticRead` lock; a
  /// `pessimisticWrite` lock is exclusive; a writer waits for the readers
  /// and the readers wait for the writer.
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
  });

  /// How many aggregates match [criteria] (all without it).
  Future<int> count<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
  });

  /// Whether an aggregate matches [criteria] (whether there is one at all
  /// without it).
  Future<bool> exists<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
  });

  /// Removes the aggregates that match [criteria] (all without it) with
  /// their children, and returns how many there were.
  Future<int> deleteWhere<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
  });

  /// Like [deleteWhere], but returns the aggregates that were removed (as
  /// they were stored), in the table's order.
  Future<List<T>> deleteWhereAndReturn<T extends Object>(
    PersistentEntity<T> entity, {
    Criteria? criteria,
  });
}
