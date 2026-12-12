import 'dart:math' as math;

import 'package:spring_boot_dart/spring_boot_dart.dart' show LogFormatUtils;
import 'package:spring_boot_starter_data/src/exceptions.dart';
import 'package:spring_boot_starter_data/src/mapping/entity_converter.dart';
import 'package:spring_boot_starter_data/src/mapping/persistent_entity.dart';
import 'package:spring_boot_starter_data/src/repository/scroll.dart';
import 'package:spring_boot_starter_data/src/repository/sort.dart';
import 'package:spring_boot_starter_data/src/store/data_store.dart';

/// How one window of a scroll is read, and how the rows read become the
/// window: what a derived query and a store's own query that return a
/// `Window` share.
///
/// For a keyset position the rows are read in the query's order with the
/// id last (added when the order lacks it, ascending, as Spring Data
/// does), reversed for a backward scroll, after the position's keys
/// ([keyset]). For an offset position they are read in the query's order
/// from the item after the position's ([offset]). Either reads one row
/// more than the window's [size], to know whether another window follows.
///
/// Spring (Java): `ScrollDelegate`, `KeysetScrollDelegate` and
/// `KeysetScrollSpecification` of Spring Data JPA.
final class ScrollQuery {
  ScrollQuery._({
    required this.position,
    required this.sort,
    required this.size,
    this.keyset,
    this.offset = 0,
    this.end,
    this.keyProperties = const [],
  });

  /// The window at [position] of a query ordered by [sort], of [size]
  /// items (null for all the rest; none for zero) on [entity]; [where]
  /// names the method in messages. [end], for an offset position, is the
  /// index no window reaches: the `First`/`Top` of a name whose windows
  /// a `Pageable` places, which is the most rows of all of them.
  ///
  /// A keyset position needs sort keys that are never null (the id
  /// aside, which every stored row has) and, unless it is the start, a
  /// value for each of them: what is missing or cannot be converted to
  /// the property's type (a position read from JSON) is an
  /// [InvalidDataAccessApiUsageException].
  factory ScrollQuery.of({
    required String where,
    required PersistentEntity<Object> entity,
    required ScrollPosition position,
    required Sort sort,
    required int? size,
    required EntityConverter converter,
    int? end,
  }) => switch (position) {
    final KeysetScrollPosition keyset => _keysetOf(
      where,
      entity,
      keyset,
      sort,
      size,
      converter,
    ),
    final OffsetScrollPosition offset => ScrollQuery._(
      position: offset,
      sort: _idLast(entity, sort),
      size: size,
      offset: offset.isInitial ? 0 : offset.offset + 1,
      end: end,
    ),
  };

  // [sort] with the id last when it lacks it, ascending: rows that tie on
  // every key keep one order from window to window, so no offset window
  // repeats or skips one of them.
  static Sort _idLast(PersistentEntity<Object> entity, Sort sort) =>
      switch (entity.idProperty) {
        final id? when !sort.orders.any((o) => o.property == id.name) =>
          Sort.byOrders([...sort.orders, SortOrder.asc(id.name)]),
        _ => sort,
      };

  static ScrollQuery _keysetOf(
    String where,
    PersistentEntity<Object> entity,
    KeysetScrollPosition position,
    Sort sort,
    int? size,
    EntityConverter converter,
  ) {
    final className = entity.introspection.className;
    final id =
        entity.idProperty ??
        (throw InvalidDataAccessApiUsageException(
          '$where: keyset scrolling needs the @Id of $className, the last '
          'key of its order',
        ));
    final orders = <SortOrder>[];
    final properties = <PersistentProperty>[];
    for (final order in [
      ...sort.orders,
      if (!sort.orders.any((order) => order.property == id.name))
        SortOrder.asc(id.name),
    ]) {
      final property = entity.property(order.property);
      if (property == null || property.isMappedCollection) {
        throw PropertyReferenceException(order.property, className);
      }
      if (property.isNullable && !property.isId) {
        throw InvalidDataAccessApiUsageException(
          '$where: keyset scrolling needs sort keys that are never null, '
          'and $className.${property.name} is ${property.type}: order by a '
          'property that cannot be null, or scroll by offset '
          '(ScrollPosition.offset())',
        );
      }
      // Only text has a case, as the stores order it.
      orders.add(
        order.ignoreCase && property.type.type != String
            ? SortOrder(
                order.property,
                direction: order.direction,
                nullHandling: order.nullHandling,
              )
            : order,
      );
      properties.add(property);
    }
    final read = position.scrollsBackward
        ? [for (final order in orders) order.with_(_reversed(order.direction))]
        : orders;
    KeysetCondition? keyset;
    if (!position.isInitial) {
      keyset = KeysetCondition(read, [
        for (final property in properties)
          _key(where, position.keys, property, orders, converter),
      ]);
    }
    return ScrollQuery._(
      position: position,
      sort: Sort.byOrders(read),
      size: size,
      keyset: keyset,
      keyProperties: properties,
    );
  }

  static Direction _reversed(Direction direction) =>
      direction == Direction.asc ? Direction.desc : Direction.asc;

  // The value of the key of [property] in [keys], as the property holds
  // it (a position read from JSON holds a date as text).
  static Object _key(
    String where,
    Map<String, Object?> keys,
    PersistentProperty property,
    List<SortOrder> orders,
    EntityConverter converter,
  ) {
    final name = property.name;
    String problem(String what) =>
        '$where: the position $what (its keys are those of the order: '
        '${orders.map((order) => order.property).join(', ')}): use a '
        "position of this method's windows (Window.positionAt)";
    if (!keys.containsKey(name)) {
      throw InvalidDataAccessApiUsageException(
        problem('has no key ${LogFormatUtils.formatValue(name)}'),
      );
    }
    final value = keys[name];
    if (value == null) {
      throw InvalidDataAccessApiUsageException(
        problem('has a null key ${LogFormatUtils.formatValue(name)}'),
      );
    }
    try {
      return converter.fromColumnValue(value, property.type, where: name)!;
    } on InvalidDataAccessApiUsageException catch (error) {
      throw InvalidDataAccessApiUsageException(
        problem(
          'has a key ${LogFormatUtils.formatValue(name)} that is no '
          '${property.type}',
        ),
        cause: error,
      );
    }
  }

  /// The position the window is read at.
  final ScrollPosition position;

  /// The order the rows are read in: the query's with the id last (added
  /// when it lacks it, ascending), reversed for a backward keyset scroll.
  final Sort sort;

  /// The size of the window; null for every row after the position.
  final int? size;

  /// The keys the rows come after; null for an offset scroll and at the
  /// start of a keyset one.
  final KeysetCondition? keyset;

  /// The rows to skip: the index of the first item of the window.
  final int offset;

  /// The properties of the keys of a keyset scroll, in the order's order;
  /// a position of the window holds the value of each.
  final List<PersistentProperty> keyProperties;

  /// The index no window of an offset scroll reaches (the `First`/`Top`
  /// of a name whose windows a `Pageable` places); null for none.
  final int? end;

  /// How many rows to read: one more than [size], to know whether another
  /// window follows (none for a size of zero), never past [end]; null for
  /// all.
  int? get limit {
    final size = this.size;
    final more = size == null || size == 0 ? size : size + 1;
    final end = this.end;
    if (end == null) {
      return more;
    }
    final left = math.max(end - offset, 0);
    return more == null ? left : math.min(more, left);
  }

  /// The rows [criteria] matches that come after the keys.
  Criteria criteria(Criteria criteria) =>
      keyset == null ? criteria : Criteria.after(criteria, keyset!);

  /// The values of [keyProperties] in [aggregate], an aggregate the store
  /// read: the keys of its position.
  Map<String, Object?> keysOfAggregate(Object aggregate) => {
    for (final property in keyProperties)
      property.name: property.getValue(aggregate),
  };

  /// The values of [keyProperties] in [row], a row of a store with the
  /// value of each under the name [nameOf] gives its property, converted
  /// as [converter] reads a column.
  Map<String, Object?> keysOfRow(
    Map<String, Object?> row,
    String Function(PersistentProperty property) nameOf,
    EntityConverter converter,
  ) => {
    for (final property in keyProperties)
      property.name: converter.fromColumnValue(
        row[nameOf(property)],
        property.type,
        where: property.name,
      ),
  };

  /// The window of [items], the rows read as asked (in [sort], at most
  /// [limit]); [keysOf] gives the values of [keyProperties] of the row at
  /// an index of [items], for the positions of a keyset scroll.
  ({List<E> content, ScrollPosition Function(int) positionAt, bool hasNext})
  window<E>(
    List<E> items,
    Map<String, Object?> Function(int index) keysOf,
  ) {
    final size = this.size;
    final hasNext = size != null && items.length > size;
    final kept = hasNext ? items.sublist(0, size) : items;
    final position = this.position;
    return switch (position) {
      KeysetScrollPosition(:final direction, :final scrollsBackward) => (
        content: scrollsBackward ? kept.reversed.toList() : kept,
        positionAt: (index) => ScrollPosition.of(
          keysOf(scrollsBackward ? kept.length - 1 - index : index),
          direction,
        ),
        hasNext: hasNext,
      ),
      OffsetScrollPosition() => (
        content: kept,
        positionAt: (index) => ScrollPosition.offset(offset + index),
        hasNext: hasNext,
      ),
    };
  }
}
