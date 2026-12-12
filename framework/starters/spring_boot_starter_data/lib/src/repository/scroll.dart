import 'dart:async';

import 'package:spring_boot_starter_data/src/annotations.dart';
import 'package:spring_boot_starter_data/src/exceptions.dart';
import 'package:spring_boot_starter_data/src/repository/page.dart';

/// Where a scroll through a query's results stands: what a repository
/// method that returns a [Window] reads after.
///
/// Two kinds, as in Spring Data:
///
/// - **keyset** ([KeysetScrollPosition]): the values of the sort keys of
///   the last item read; the next window holds the rows that come after
///   them in the query's order. Rows inserted or deleted in between do
///   not shift it: a feed shows no item twice and skips none. Start with
///   [ScrollPosition.keyset].
/// - **offset** ([OffsetScrollPosition]): the index of the last item read;
///   the next window starts after it. Start with [ScrollPosition.offset].
///
/// A repository method takes one and returns a `Window`; the positions of
/// the window's items ([Window.positionAt]) continue the scroll:
///
/// ```dart
/// abstract interface class PostRepository
///     implements DataRepository<Post, int> {
///   Future<Window<Post>> findFirst20ByAuthorOrderByCreatedAtDesc(
///     String author,
///     ScrollPosition position,
///   );
/// }
///
/// var window = await posts.findFirst20ByAuthorOrderByCreatedAtDesc(
///   'ada',
///   ScrollPosition.keyset(),
/// );
/// while (window.hasNext) {
///   window = await posts.findFirst20ByAuthorOrderByCreatedAtDesc(
///     'ada',
///     window.positionAt(window.size - 1),
///   );
/// }
/// ```
///
/// A position is a value: it can be kept, compared and handed to another
/// screen; [toJson] and [ScrollPosition.fromJson] write and read it, to
/// keep it across a restart or to hand it to a client as a cursor.
///
/// Spring (Java): `org.springframework.data.domain.ScrollPosition`.
sealed class ScrollPosition {
  const ScrollPosition();

  /// The position [json] holds, as [toJson] wrote it: `{"keyset": {...},
  /// "direction": "forward"}` or `{"offset": 41}` (`null` for the start).
  ///
  /// The keys stay as JSON has them (a date is its ISO 8601 text): the
  /// repository converts each to the type of its property when the
  /// position is used. Throws a [FormatException] for anything else.
  factory ScrollPosition.fromJson(Map<String, Object?> json) {
    if (json.containsKey('keyset')) {
      final keys = json['keyset'];
      final direction = json['direction'] ?? ScrollDirection.forward.name;
      if (keys is! Map<String, Object?> ||
          direction is! String ||
          !ScrollDirection.values.any((d) => d.name == direction)) {
        throw const FormatException(
          'A keyset position is {"keyset": {name: value, ...}, '
          '"direction": "forward" or "backward"}',
        );
      }
      return of(keys, ScrollDirection.values.byName(direction));
    }
    if (json.containsKey('offset')) {
      return switch (json['offset']) {
        null => offset(),
        final int index when index >= 0 && index <= PageRequest.maxOffset =>
          offset(index),
        _ => throw const FormatException(
          'An offset position is {"offset": n}, n a whole number from 0, '
          'or {"offset": null} for the start',
        ),
      };
    }
    throw const FormatException(
      'A scroll position is {"keyset": {...}, "direction": ...} or '
      '{"offset": n}',
    );
  }

  /// The start of a keyset scroll: no keys, forward. The first window
  /// holds the first rows of the query's order.
  static KeysetScrollPosition keyset() => const KeysetScrollPosition._(
    <String, Object?>{},
    ScrollDirection.forward,
  );

  /// The start of an offset scroll, or with [offset] the position after
  /// the item at that zero-based index (the next window starts at
  /// `offset + 1`). Throws an [InvalidPagingRequestException] (an
  /// [ArgumentError]) for a negative offset or one past
  /// [PageRequest.maxOffset].
  static OffsetScrollPosition offset([int? offset]) => offset == null
      ? const OffsetScrollPosition._(OffsetScrollPosition._initial)
      : OffsetScrollPosition.of(offset);

  /// A keyset position that reads forward after [keys], the values of the
  /// sort keys by property name.
  static KeysetScrollPosition forward(Map<String, Object?> keys) =>
      of(keys, ScrollDirection.forward);

  /// A keyset position that reads backward before [keys], the values of
  /// the sort keys by property name.
  static KeysetScrollPosition backward(Map<String, Object?> keys) =>
      of(keys, ScrollDirection.backward);

  /// A keyset position at [keys], the values of the sort keys by property
  /// name, reading in [direction].
  static KeysetScrollPosition of(
    Map<String, Object?> keys,
    ScrollDirection direction,
  ) => KeysetScrollPosition._(Map.unmodifiable(keys), direction);

  /// Whether this is the start of a scroll (no keys, no offset).
  bool get isInitial;

  /// The position as JSON, for [ScrollPosition.fromJson]: a keyset's keys
  /// by property name (a `DateTime` as its ISO 8601 text in UTC, an enum
  /// as its name, a `BigInt` as its digits, a reference as its id) and its
  /// direction, or the offset (`null` for the start).
  Map<String, Object?> toJson();
}

/// The direction of a keyset scroll: after the keys, or before them.
///
/// Spring (Java): `org.springframework.data.domain.ScrollPosition.Direction`;
/// named `ScrollDirection` here, since `Direction` is the direction of a
/// sort order.
enum ScrollDirection {
  /// The rows after the keys, in the query's order.
  forward,

  /// The rows before the keys: the window holds them in the query's
  /// order, and [Window.hasNext] says whether more come before them.
  backward;

  /// The other direction.
  ScrollDirection reverse() => this == forward ? backward : forward;
}

/// A position of keyset scrolling: the values of the sort keys of an item
/// ([keys], by property name) and the [direction] to read in.
///
/// The keys are those of the query's order and the id, which the
/// repository adds as the last key so that every row has a place of its
/// own. A sort key must never be null: the build refuses a nullable one
/// in a method name's `OrderBy`, and the repository one in a `Sort`. A
/// window's positions ([Window.positionAt]) carry the keys its method
/// needs; a position built by hand must have all of them.
///
/// Spring (Java): `org.springframework.data.domain.KeysetScrollPosition`.
final class KeysetScrollPosition extends ScrollPosition {
  const KeysetScrollPosition._(this.keys, this.direction);

  /// The values of the sort keys, by property name; empty at the start.
  final Map<String, Object?> keys;

  /// Whether the next window is read after the keys or before them.
  final ScrollDirection direction;

  @override
  bool get isInitial => keys.isEmpty;

  /// Whether the scroll reads after the keys.
  bool get scrollsForward => direction == ScrollDirection.forward;

  /// Whether the scroll reads before the keys.
  bool get scrollsBackward => direction == ScrollDirection.backward;

  /// This position, reading forward.
  KeysetScrollPosition forward() =>
      scrollsForward ? this : KeysetScrollPosition._(keys, direction.reverse());

  /// This position, reading backward.
  KeysetScrollPosition backward() => scrollsBackward
      ? this
      : KeysetScrollPosition._(keys, direction.reverse());

  /// This position, reading in the other direction.
  KeysetScrollPosition reverse() =>
      KeysetScrollPosition._(keys, direction.reverse());

  @override
  Map<String, Object?> toJson() => {
    'keyset': {
      for (final MapEntry(:key, :value) in keys.entries)
        key: _jsonValue(key, value),
    },
    'direction': direction.name,
  };

  @override
  bool operator ==(Object other) =>
      other is KeysetScrollPosition &&
      other.direction == direction &&
      other.keys.length == keys.length &&
      keys.entries.every(
        (entry) =>
            other.keys.containsKey(entry.key) &&
            other.keys[entry.key] == entry.value,
      );

  @override
  int get hashCode => Object.hash(
    direction,
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in keys.entries)
        Object.hash(key, value),
    ]),
  );

  @override
  String toString() => 'KeysetScrollPosition [${direction.name}, $keys]';
}

/// A position of offset scrolling: the zero-based index of the last item
/// read ([offset]); the next window starts after it. The start
/// ([isInitial]) has no offset: its window starts at the first item.
///
/// Spring (Java): `org.springframework.data.domain.OffsetScrollPosition`.
final class OffsetScrollPosition extends ScrollPosition {
  const OffsetScrollPosition._(this._offset);

  /// The position after the item at [offset], a zero-based index. Throws
  /// an [InvalidPagingRequestException] (an [ArgumentError]) for a
  /// negative offset or one past [PageRequest.maxOffset].
  factory OffsetScrollPosition.of(int offset) {
    if (offset < 0) {
      throw InvalidPagingRequestException(
        offset,
        'offset',
        'must not be negative',
      );
    }
    if (offset > PageRequest.maxOffset) {
      throw InvalidPagingRequestException(
        offset,
        'offset',
        'must not pass ${PageRequest.maxOffset}',
      );
    }
    return OffsetScrollPosition._(offset);
  }

  static const _initial = -1;

  final int _offset;

  @override
  bool get isInitial => _offset == _initial;

  /// The zero-based index of the last item read. Throws a [StateError] at
  /// the start, which has none: check [isInitial] first.
  int get offset => isInitial
      ? throw StateError(
          'The start of an offset scroll has no offset: check isInitial',
        )
      : _offset;

  /// The position [delta] items further (back for a negative one, never
  /// before the first item).
  OffsetScrollPosition advanceBy(int delta) {
    final value = isInitial ? delta : _offset + delta;
    return OffsetScrollPosition.of(value < 0 ? 0 : value);
  }

  @override
  Map<String, Object?> toJson() => {'offset': isInitial ? null : _offset};

  @override
  bool operator ==(Object other) =>
      other is OffsetScrollPosition && other._offset == _offset;

  @override
  int get hashCode => _offset.hashCode;

  @override
  String toString() =>
      'OffsetScrollPosition [${isInitial ? 'initial' : _offset}]';
}

/// One window of a scroll through a query's results: its items
/// ([content]), whether more follow ([hasNext]) and the position of each
/// item ([positionAt]), from which the next window is read.
///
/// A repository method returns one when it takes a [ScrollPosition]; its
/// size is the limit of its name (`findFirst20By...`), and it is read
/// with one row more to know whether another window follows, without a
/// count. A window is an [Iterable] of its items.
///
/// ```dart
/// final window = await posts.findFirst20ByOrderByCreatedAtDesc(
///   ScrollPosition.keyset(),
/// );
/// for (final post in window) {
///   print(post.title);
/// }
/// if (window.hasNext) {
///   final next = window.positionAt(window.size - 1);
///   ...
/// }
/// ```
///
/// Spring (Java): `org.springframework.data.domain.Window`.
abstract interface class Window<T> implements Iterable<T> {
  /// A window of [items], the position of the item at an index given by
  /// [positionFunction]; [hasNext] tells whether more items follow.
  factory Window.from(
    List<T> items,
    ScrollPosition Function(int index) positionFunction, {
    bool hasNext,
  }) = _WindowImpl<T>;

  /// The number of items.
  int get size;

  /// The items, in the query's order.
  List<T> get content;

  /// Whether another window follows in the direction of the scroll.
  bool get hasNext;

  /// Whether this is the last window in the direction of the scroll.
  bool get isLast;

  /// The position of the item at [index]: reading from it gives the items
  /// after it (before it, for a backward keyset scroll). Throws a
  /// [RangeError] for an index outside the window.
  ScrollPosition positionAt(int index);

  /// The position of [item], one of the window's items (see
  /// [positionAt]). Throws an [ArgumentError] when it is none of them.
  ScrollPosition positionOf(T item);

  /// A window of each item mapped by [toElement], with the same positions.
  @override
  Window<R> map<R>(R Function(T item) toElement);
}

final class _WindowImpl<T> extends Iterable<T> implements Window<T> {
  _WindowImpl(
    List<T> items,
    this._positionFunction, {
    this.hasNext = false,
  }) : content = List.unmodifiable(items);

  @override
  final List<T> content;

  final ScrollPosition Function(int index) _positionFunction;

  @override
  final bool hasNext;

  @override
  Iterator<T> get iterator => content.iterator;

  @override
  int get length => content.length;

  @override
  bool get isEmpty => content.isEmpty;

  @override
  int get size => content.length;

  @override
  @override
  bool get isLast => !hasNext;

  @override
  ScrollPosition positionAt(int index) {
    RangeError.checkValidIndex(index, content, 'index');
    return _positionFunction(index);
  }

  @override
  ScrollPosition positionOf(T item) {
    final index = content.indexOf(item);
    if (index < 0) {
      throw ArgumentError.value(item, 'item', 'is not in the window');
    }
    return _positionFunction(index);
  }

  @override
  Window<R> map<R>(R Function(T item) toElement) => _WindowImpl<R>(
    [for (final item in content) toElement(item)],
    _positionFunction,
    hasNext: hasNext,
  );

  @override
  String toString() =>
      'Window containing $size item(s)${hasNext ? ', more follow' : ''}';
}

/// The items of every window of a scroll, one after the other, reading
/// each window when the previous one is used up: a [Stream] of the items.
///
/// ```dart
/// final posts = WindowIterator.of(
///   (position) => repository.findFirst50ByOrderByCreatedAtDesc(position),
/// ).startingAt(ScrollPosition.keyset());
/// await for (final post in posts) {
///   ...
/// }
/// ```
///
/// Each window is read from the position of the last item of the one
/// before (its first item, for a backward keyset scroll, whose items come
/// in reverse: the nearest first). The stream ends after a window that
/// has no next one; each listen starts again from the starting position.
///
/// Spring (Java): `org.springframework.data.support.WindowIterator`.
final class WindowIterator<T> extends Stream<T> {
  WindowIterator._(this._windows, this._start);

  /// The iterator of the windows [windows] gives for a position: start it
  /// with [WindowIteratorBuilder.startingAt].
  static WindowIteratorBuilder<T> of<T>(
    FutureOr<Window<T>> Function(ScrollPosition position) windows,
  ) => WindowIteratorBuilder<T>._(windows);

  final FutureOr<Window<T>> Function(ScrollPosition position) _windows;

  final ScrollPosition _start;

  @override
  StreamSubscription<T> listen(
    void Function(T item)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _items().listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  Stream<T> _items() async* {
    var position = _start;
    while (true) {
      final window = await _windows(position);
      final backward =
          position is KeysetScrollPosition && position.scrollsBackward;
      yield* Stream<T>.fromIterable(
        backward ? window.content.reversed : window.content,
      );
      if (window.isEmpty || !window.hasNext) {
        return;
      }
      position = window.positionAt(backward ? 0 : window.size - 1);
    }
  }
}

/// The start of a [WindowIterator]: [startingAt] gives the iterator.
///
/// Spring (Java): `WindowIterator.WindowIteratorBuilder`.
final class WindowIteratorBuilder<T> {
  WindowIteratorBuilder._(this._windows);

  final FutureOr<Window<T>> Function(ScrollPosition position) _windows;

  /// The iterator whose first window is read at [position]
  /// (`ScrollPosition.keyset()`, `ScrollPosition.offset()` or a position
  /// kept from an earlier window).
  WindowIterator<T> startingAt(ScrollPosition position) =>
      WindowIterator<T>._(_windows, position);
}

// A key as JSON: what a store writes of it, in a form JSON has.
Object? _jsonValue(String name, Object? value) => switch (value) {
  null || String() || bool() || num() => value,
  final DateTime time => time.toUtc().toIso8601String(),
  final Enum constant => constant.name,
  final BigInt number => number.toString(),
  final AggregateReference<Object?, Object?> reference => _jsonValue(
    name,
    reference.id,
  ),
  final List<int> bytes => [...bytes],
  _ => throw ArgumentError.value(
    value,
    name,
    'a key of type ${value.runtimeType} has no JSON form',
  ),
};
