// The types of scrolling: positions, windows and the iterator over the
// windows of a query, as Spring Data has them.
import 'dart:convert';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

// A window of [items] read at offset [start] of a list, as a store gives it.
Window<String> _offsetWindow(List<String> all, ScrollPosition position) {
  final from = switch (position) {
    OffsetScrollPosition(isInitial: true) => 0,
    final OffsetScrollPosition offset => offset.offset + 1,
    _ => throw StateError('offset only'),
  };
  final items = all.skip(from).take(2).toList();
  return Window.from(
    items,
    (index) => ScrollPosition.offset(from + index),
    hasNext: from + items.length < all.length,
  );
}

// A window of [all] after the keys of [position], forward or backward, as
// a store gives it: keyed by the item itself.
Window<String> _keysetWindow(List<String> all, ScrollPosition position) {
  final keyset = position as KeysetScrollPosition;
  final after = keyset.keys['item'] as String?;
  final forward = keyset.scrollsForward;
  final candidates = forward ? all : all.reversed.toList();
  final start = after == null ? 0 : candidates.indexOf(after) + 1;
  final read = candidates.skip(start).take(3).toList();
  final hasNext = start + read.length < candidates.length;
  final items = forward ? read : read.reversed.toList();
  return Window.from(
    items,
    (index) => ScrollPosition.of({'item': items[index]}, keyset.direction),
    hasNext: hasNext,
  );
}

void main() {
  group('ScrollPosition', () {
    test('keyset: the start has no keys, forward by default', () {
      final start = ScrollPosition.keyset();
      expect(start.isInitial, isTrue);
      expect(start.keys, isEmpty);
      expect(start.scrollsForward, isTrue);
      expect(start, ScrollPosition.forward(const {}));
    });

    test('keyset: keys are copied and cannot be changed', () {
      final keys = <String, Object?>{'id': 3};
      final position = ScrollPosition.forward(keys);
      keys['id'] = 4;
      expect(position.keys, {'id': 3});
      expect(() => position.keys['id'] = 5, throwsUnsupportedError);
    });

    test('keyset: directions turn, equality is by keys and direction', () {
      final forward = ScrollPosition.forward(const {'id': 3});
      final backward = forward.backward();
      expect(backward.scrollsBackward, isTrue);
      expect(backward.keys, {'id': 3});
      expect(backward.reverse(), forward);
      expect(forward.forward(), same(forward));
      expect(backward, ScrollPosition.backward(const {'id': 3}));
      expect(backward.hashCode, ScrollPosition.backward({'id': 3}).hashCode);
      expect(forward, isNot(backward));
      expect(ScrollDirection.forward.reverse(), ScrollDirection.backward);
      expect(
        '$backward',
        'KeysetScrollPosition [backward, {id: 3}]',
      );
    });

    test('offset: the start, an index, advancing', () {
      final start = ScrollPosition.offset();
      expect(start.isInitial, isTrue);
      expect(() => start.offset, throwsStateError);
      expect(start.advanceBy(3), ScrollPosition.offset(3));
      final at = ScrollPosition.offset(4);
      expect(at.isInitial, isFalse);
      expect(at.offset, 4);
      expect(at.advanceBy(2).offset, 6);
      expect(at.advanceBy(-10), ScrollPosition.offset(0));
      expect(ScrollPosition.offset(0), isNot(start));
    });

    test('offset: a negative index is refused', () {
      expect(
        () => ScrollPosition.offset(-1),
        throwsA(isA<InvalidPagingRequestException>()),
      );
    });

    test('JSON: written and read back, through text', () {
      Object? roundTrip(ScrollPosition position) => ScrollPosition.fromJson(
        jsonDecode(jsonEncode(position.toJson())) as Map<String, Object?>,
      );
      final created = DateTime.utc(2026, 3, 1, 9, 30);
      final keyset = ScrollPosition.backward({
        'createdAt': created,
        'id': 41,
      });
      expect(keyset.toJson(), {
        'keyset': {'createdAt': '2026-03-01T09:30:00.000Z', 'id': 41},
        'direction': 'backward',
      });
      expect(
        roundTrip(keyset),
        ScrollPosition.backward(const {
          'createdAt': '2026-03-01T09:30:00.000Z',
          'id': 41,
        }),
      );
      expect(ScrollPosition.offset().toJson(), {'offset': null});
      expect(roundTrip(ScrollPosition.offset()), ScrollPosition.offset());
      expect(roundTrip(ScrollPosition.offset(7)), ScrollPosition.offset(7));
      expect(roundTrip(ScrollPosition.keyset()), ScrollPosition.keyset());
    });

    test('JSON: what is no position is a FormatException', () {
      for (final json in <Map<String, Object?>>[
        {},
        {'keyset': 3},
        {'keyset': <String, Object?>{}, 'direction': 'sideways'},
        {'offset': -1},
        {'offset': 'x'},
        {'offset': 1.5},
      ]) {
        expect(
          () => ScrollPosition.fromJson(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });

    test('JSON: a key that has no JSON form is refused', () {
      expect(
        () => ScrollPosition.forward({'when': Object()}).toJson(),
        throwsArgumentError,
      );
    });
  });

  group('Window', () {
    final window = Window.from(
      ['a', 'b', 'c'],
      (index) => ScrollPosition.offset(index),
      hasNext: true,
    );

    test('its items, its size, whether another follows', () {
      expect(window.content, ['a', 'b', 'c']);
      expect(window.toList(), ['a', 'b', 'c']);
      expect(window.size, 3);
      expect(window.hasNext, isTrue);
      expect(window.isLast, isFalse);
      expect(() => window.content.add('d'), throwsUnsupportedError);
    });

    test('the position of an item, by index or by the item', () {
      expect(window.positionAt(1), ScrollPosition.offset(1));
      expect(window.positionOf('c'), ScrollPosition.offset(2));
      expect(() => window.positionAt(3), throwsRangeError);
      expect(() => window.positionOf('z'), throwsArgumentError);
    });

    test('map keeps the positions and whether another follows', () {
      final upper = window.map((item) => item.toUpperCase());
      expect(upper.content, ['A', 'B', 'C']);
      expect(upper.positionOf('B'), ScrollPosition.offset(1));
      expect(upper.hasNext, isTrue);
    });

    test('an empty window is the last', () {
      final empty = Window<String>.from(
        const [],
        (_) => ScrollPosition.offset(),
      );
      expect(empty.isEmpty, isTrue);
      expect(empty.isLast, isTrue);
    });
  });

  group('WindowIterator', () {
    final all = [for (var i = 0; i < 8; i++) 'item $i'];

    test('offset: every item once, window after window', () async {
      final calls = <ScrollPosition>[];
      final items = await WindowIterator.of<String>((position) {
        calls.add(position);
        return _offsetWindow(all, position);
      }).startingAt(ScrollPosition.offset()).toList();
      expect(items, all);
      expect(calls, [
        ScrollPosition.offset(),
        ScrollPosition.offset(1),
        ScrollPosition.offset(3),
        ScrollPosition.offset(5),
      ]);
    });

    test('keyset forward, and backward from the end in reverse', () async {
      expect(
        await WindowIterator.of<String>(
          (position) => _keysetWindow(all, position),
        ).startingAt(ScrollPosition.keyset()).toList(),
        all,
      );
      expect(
        await WindowIterator.of<String>(
          (position) => _keysetWindow(all, position),
        ).startingAt(ScrollPosition.backward(const {})).toList(),
        all.reversed.toList(),
      );
    });

    test(
      'windows that are futures, and stopping early reads no more',
      () async {
        var reads = 0;
        final first = await WindowIterator.of<String>((position) async {
          reads++;
          return _offsetWindow(all, position);
        }).startingAt(ScrollPosition.offset()).take(3).toList();
        expect(first, all.take(3));
        expect(reads, 2);
      },
    );

    test('an error of a window ends the stream with it', () async {
      final stream = WindowIterator.of<String>(
        (position) => position.isInitial
            ? _offsetWindow(all, position)
            : throw StateError('gone'),
      ).startingAt(ScrollPosition.offset());
      await expectLater(
        stream,
        emitsInOrder([all[0], all[1], emitsError(isStateError)]),
      );
    });

    test('an empty window ends it', () async {
      final items = await WindowIterator.of<String>(
        (_) => Window<String>.from(
          const [],
          (_) => ScrollPosition.offset(),
          hasNext: true,
        ),
      ).startingAt(ScrollPosition.offset()).toList();
      expect(items, isEmpty);
    });
  });
}
