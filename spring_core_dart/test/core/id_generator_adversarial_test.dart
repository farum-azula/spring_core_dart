// Adversarial tests of IdGenerator: the distribution of every random hex
// digit of RandomIdGenerator (a chi-square test), the variant digit, ids of
// generators made side by side, ids of a shared generator inside one
// RandomValuePropertySource, and SimpleIdGenerator past the first bytes.
import 'dart:math' as math;

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

void main() {
  group('RandomIdGenerator', () {
    test('each of the 30 random hex digits is uniform over 0-f, the version '
        'digit is always 4, the variant digit uniform over 8-b', () {
      const count = 32000;
      final ids = RandomIdGenerator(math.Random(20261202));
      // Positions in the 32 hex digits without the dashes.
      final counts = List.generate(32, (_) => List.filled(16, 0));
      for (var i = 0; i < count; i++) {
        final digits = ids.generateId().replaceAll('-', '');
        for (var p = 0; p < 32; p++) {
          counts[p][int.parse(digits[p], radix: 16)]++;
        }
      }
      expect(counts[12][4], count, reason: 'the version digit');
      // Chi-square with 15 degrees of freedom: 37.7 is p = 0.001.
      double chiSquare(List<int> observed, int buckets) {
        final expected = count / buckets;
        return observed
            .take(buckets)
            .map((o) => (o - expected) * (o - expected) / expected)
            .reduce((a, b) => a + b);
      }

      for (var p = 0; p < 32; p++) {
        if (p == 12 || p == 16) {
          continue;
        }
        expect(chiSquare(counts[p], 16), lessThan(37.7), reason: 'digit $p');
      }
      final variant = counts[16];
      expect(variant.sublist(0, 8).every((c) => c == 0), isTrue);
      expect(variant.sublist(12).every((c) => c == 0), isTrue);
      // Three degrees of freedom: 16.3 is p = 0.001.
      expect(chiSquare(variant.sublist(8, 12), 4), lessThan(16.3));
    });

    test('generators made side by side give different ids', () {
      final first = [for (var i = 0; i < 50; i++) RandomIdGenerator()];
      final ids = {for (final generator in first) generator.generateId()};
      expect(ids, hasLength(50));
    });

    test('random.uuid of one property source differs at every read', () {
      final source = RandomValuePropertySource();
      final values = {
        for (var i = 0; i < 1000; i++) source.getProperty('random.uuid'),
      };
      expect(values, hasLength(1000));
    });
  });

  group('SimpleIdGenerator', () {
    test('past 2^16 the digits carry into the next byte', () {
      final ids = SimpleIdGenerator();
      late String last;
      for (var i = 0; i < 0x10000; i++) {
        last = ids.generateId();
      }
      expect(last, '00000000-0000-0000-0000-000000010000');
      for (var i = 0x10000; i < 0x10100; i++) {
        last = ids.generateId();
      }
      expect(last, '00000000-0000-0000-0000-000000010100');
    });

    test('its ids are ordered as text as they are made', () {
      final ids = SimpleIdGenerator();
      final made = [for (var i = 0; i < 600; i++) ids.generateId()];
      expect([...made]..sort(), made);
    });
  });
}
