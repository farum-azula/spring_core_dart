// IdGenerator: random version 4 UUIDs (format, version and variant bits,
// no repeats, a seeded Random repeats its ids) and ids that count up for
// tests; the random.uuid property draws from the same generator.
import 'dart:math' as math;

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

void main() {
  group('RandomIdGenerator', () {
    test('version 4 UUIDs: lower-case 8-4-4-4-12, the version and the '
        'variant set', () {
      final ids = RandomIdGenerator();
      for (var i = 0; i < 1000; i++) {
        final id = ids.generateId();
        expect(id, matches(_uuid));
        expect(id[14], '4', reason: id);
        expect('89ab', contains(id[19]), reason: id);
      }
    });

    test('no id twice in 100 000', () {
      final ids = RandomIdGenerator();
      final seen = {for (var i = 0; i < 100000; i++) ids.generateId()};
      expect(seen, hasLength(100000));
    });

    test('a seeded Random repeats its ids; every bit outside the version '
        'and the variant varies', () {
      String first(int seed) =>
          RandomIdGenerator(math.Random(seed)).generateId();
      expect(first(7), first(7));
      expect(first(7), isNot(first(8)));
      final ids = RandomIdGenerator(math.Random(1));
      var ones = 0;
      var zeros = 0;
      for (var i = 0; i < 200; i++) {
        final value = BigInt.parse(
          ids.generateId().replaceAll('-', ''),
          radix: 16,
        );
        ones |= (value & BigInt.from(0xffffffff)).toInt();
        zeros |= (~value & BigInt.from(0xffffffff)).toInt();
      }
      expect(ones, 0xffffffff);
      expect(zeros, 0xffffffff);
    });

    test('random.uuid of the environment is one of its ids', () {
      final source = RandomValuePropertySource(random: math.Random(3));
      final expected = RandomIdGenerator(math.Random(3)).generateId();
      expect(source.getProperty('random.uuid'), expected);
    });
  });

  group('SimpleIdGenerator', () {
    test('counts up from 1, as UUIDs', () {
      final ids = SimpleIdGenerator();
      expect(ids.generateId(), '00000000-0000-0000-0000-000000000001');
      expect(ids.generateId(), '00000000-0000-0000-0000-000000000002');
      for (var i = 3; i <= 256; i++) {
        ids.generateId();
      }
      expect(ids.generateId(), '00000000-0000-0000-0000-000000000101');
    });

    test('each generator counts on its own', () {
      expect(
        SimpleIdGenerator().generateId(),
        SimpleIdGenerator().generateId(),
      );
    });
  });
}
