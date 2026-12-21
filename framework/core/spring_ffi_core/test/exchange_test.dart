// The example's application, started by springBootTest on node: the
// module from its resources, the generated class of its @FfiExchange
// interface calling each function, JSON and bytes both ways, streams, the
// module's errors.
@TestOn('node')
library;

import 'dart:typed_data';

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:test/test.dart';

import '../example/example.dart';
import '../example/spring_gen/example.spring.dart';

void main() {
  final app = springBootTest(
    springApplication,
    properties: {'logging.level.root': 'warn'},
  );

  test('the module of the resources is loaded at the start', () {
    final module = app.getBean<FfiModule>(qualifier: 'greeter');
    expect(module.isLoaded, isTrue);
    expect(module.settings.memory, DataSize.ofMegabytes(16));
  });

  test(
    'each method calls its function, by its name in snake_case or its own',
    () async {
      final greeter = app.getBean<Greeter>();
      final sum = await greeter.add(40, 2);
      final custom = await greeter.custom();
      final counted = await greeter.countTo(4).toList();
      expect(sum, 42);
      expect(custom, 'a name of its own');
      expect(counted, [1, 2, 3, 4]);
    },
  );

  test('classes travel as JSON, bytes as parts, both ways', () async {
    final greeter = app.getBean<Greeter>();
    final greeting = await greeter.greet(const Person(name: 'Ada', age: 36));
    final reversed = await greeter.reverse(Uint8List.fromList([1, 2, 3]));
    final checksum = await greeter.checksum(Uint8List.fromList([1]), 7);
    final chunks = await greeter
        .chunks(Uint8List.fromList([1, 2, 3, 4, 5]), 2)
        .toList();
    final random = await greeter.random();
    expect(greeting.text, 'Hello, Ada!');
    expect(greeting.adult, isTrue);
    expect(reversed, [3, 2, 1]);
    expect(checksum, 7 * 31 + 1);
    expect(chunks, [
      [1, 2],
      [3, 4],
      [5],
    ]);
    expect(random, hasLength(2));
  });

  test('an optional argument left out and a result of nothing', () async {
    final greeter = app.getBean<Greeter>();
    final fallback = await greeter.optional();
    final given = await greeter.optional(limit: 3);
    await greeter.nothing();
    expect(fallback, 10);
    expect(given, 3);
  });

  test("the module's errors reach the caller", () async {
    final greeter = app.getBean<Greeter>();
    await expectLater(
      greeter.divide(1, 0),
      throwsA(
        isA<FfiCallException>().having(
          (error) => error.message,
          'message',
          'division by zero',
        ),
      ),
    );
    final seen = <int>[];
    await expectLater(
      greeter.countdown(3, 1).forEach(seen.add),
      throwsA(isA<FfiCallException>()),
    );
    expect(seen, [3, 2]);
  });

  test('a service injects the interface', () async {
    final arithmetic = app.getBean<Arithmetic>();
    final sum = await arithmetic.sumOf([1, 2, 3, 4]);
    expect(sum, 10);
  });
}
