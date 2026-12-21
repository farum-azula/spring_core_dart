// The module of framework/rust/spring_ffi_test_module, run by the host's
// WebAssembly engine (node's V8), compiled to JavaScript and to
// WebAssembly:
//
//   dart test -p node -c dart2js,dart2wasm
@TestOn('node')
library;

import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show prepareTestPlatform;
import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  late FfiModule module;

  setUpAll(prepareTestPlatform);

  setUp(() {
    module = testModule();
  });

  tearDown(() => module.close());

  group('a call', () {
    test('takes JSON arguments by name and gives a JSON result', () async {
      final sum = await module.call<int>(
        'add',
        arguments: {'a': 40, 'b': 2},
      );
      final echo = await module.call<String>(
        'echo',
        arguments: {'text': 'héllo, мир ✓'},
      );
      expect(sum, 42);
      expect(echo, 'héllo, мир ✓');
    });

    test('reads a class of the module from JSON', () async {
      final greeting = await module.call<Map<String, Object?>>(
        'greet',
        arguments: {
          'person': {'name': 'Ada', 'age': 36},
        },
      );
      expect(greeting, {'text': 'Hello, Ada!', 'adult': true});
    });

    test('passes bytes as parts and gets bytes back', () async {
      final reversed = await module.call<Uint8List>(
        'reverse',
        parts: {
          'data': Uint8List.fromList([1, 2, 3, 255]),
        },
      );
      expect(reversed, [255, 3, 2, 1]);
    });

    test('mixes parts and JSON arguments', () async {
      final checksum = await module.call<int>(
        'checksum',
        arguments: {'seed': 7},
        parts: {
          'data': Uint8List.fromList([1, 2, 3]),
        },
      );
      expect(checksum, ((7 * 31 + 1) * 31 + 2) * 31 + 3);
    });

    test('of a function returning nothing completes with nothing', () async {
      await module.call<void>('nothing');
    });

    test('leaves out an optional argument', () async {
      final fallback = await module.call<int>('optional');
      final given = await module.call<int>(
        'optional',
        arguments: {'limit': 3},
      );
      expect(fallback, 10);
      expect(given, 3);
    });

    test('reaches a function by a name of its own', () async {
      final text = await module.call<String>('фыв-фыв');
      expect(text, 'a name of its own');
    });

    test('of a function that fails throws its message', () async {
      final call = module.call<int>(
        'divide',
        arguments: {'a': 1, 'b': 0},
      );
      await expectLater(
        call,
        throwsA(
          isA<FfiCallException>()
              .having((error) => error.message, 'message', 'division by zero')
              .having((error) => error.module, 'module', 'test')
              .having((error) => error.function, 'function', 'divide'),
        ),
      );
    });

    test('of a function the module lacks names the function', () async {
      final call = module.call<int>('missing');
      await expectLater(
        call,
        throwsA(
          isA<FfiUnknownFunctionException>().having(
            (error) => error.function,
            'function',
            'missing',
          ),
        ),
      );
    });

    test('of a stream function asks for stream()', () async {
      final call = module.call<int>('count-to', arguments: {'limit': 3});
      await expectLater(
        call,
        throwsA(
          isA<FfiCallException>().having(
            (error) => error.message,
            'message',
            contains('stream<T>()'),
          ),
        ),
      );
      final sum = await module.call<int>('add', arguments: {'a': 1, 'b': 1});
      expect(sum, 2);
    });

    test('keeps the state of its instance between calls', () async {
      final first = await module.call<int>('calls');
      final second = await module.call<int>('calls');
      expect([first, second], [1, 2]);
    });
  });

  group('a trap', () {
    test('throws the panic and the next call gets a fresh instance', () async {
      final counted = await module.call<int>('calls');
      expect(counted, 1);
      final crash = module.call<String>(
        'crash',
        arguments: {'message': 'out of cheese'},
      );
      await expectLater(
        crash,
        throwsA(
          isA<FfiTrapException>().having(
            (error) => error.message,
            'message',
            contains('out of cheese'),
          ),
        ),
      );
      final fresh = await module.call<int>('calls');
      expect(fresh, 1);
    });

    test(
      'of memory past its limit is a trap, not the host out of memory',
      () async {
        final limited = testModule(memory: DataSize.ofMegabytes(4));
        addTearDown(limited.close);
        final allocate = limited.call<int>(
          'allocate',
          arguments: {'megabytes': 8},
        );
        await expectLater(allocate, throwsA(isA<FfiTrapException>()));
        final small = await limited.call<int>(
          'allocate',
          arguments: {'megabytes': 1},
        );
        expect(small, 1024 * 1024);
      },
    );

    test('of a deep recursion is a trap', () async {
      final deep = module.call<int>('deep', arguments: {'depth': 10000000});
      await expectLater(deep, throwsA(isA<FfiTrapException>()));
      final shallow = await module.call<int>(
        'deep',
        arguments: {'depth': 100},
      );
      expect(shallow, 100);
    });

    test('of exit gives the exit code', () async {
      final exit = module.call<void>('exit', arguments: {'code': 3});
      await expectLater(
        exit,
        throwsA(
          isA<FfiTrapException>().having(
            (error) => error.message,
            'message',
            'the module exited with code 3',
          ),
        ),
      );
    });
  });

  group('a stream', () {
    test('gives the elements in order', () async {
      final numbers = await module
          .stream<int>('count-to', arguments: {'limit': 5})
          .toList();
      expect(numbers, [1, 2, 3, 4, 5]);
    });

    test('of bytes gives each part', () async {
      final chunks = await module
          .stream<Uint8List>(
            'chunks',
            arguments: {'size': 2},
            parts: {
              'data': Uint8List.fromList([1, 2, 3, 4, 5]),
            },
          )
          .toList();
      expect(chunks, [
        [1, 2],
        [3, 4],
        [5],
      ]);
    });

    test('that fails to open throws before any element', () async {
      final chunks = module.stream<Uint8List>(
        'chunks',
        arguments: {'size': 0},
        parts: {'data': Uint8List(3)},
      );
      await expectLater(
        chunks.toList(),
        throwsA(
          isA<FfiCallException>().having(
            (error) => error.message,
            'message',
            'the size is zero',
          ),
        ),
      );
    });

    test('ends with the error of an element', () async {
      final seen = <int>[];
      final countdown = module
          .stream<int>('countdown', arguments: {'from': 5, 'fail_at': 2})
          .forEach(seen.add);
      await expectLater(
        countdown,
        throwsA(
          isA<FfiCallException>().having(
            (error) => error.message,
            'message',
            'failed at 2',
          ),
        ),
      );
      expect(seen, [5, 4, 3]);
    });

    test('ends with a trap in the middle, and the module goes on', () async {
      final seen = <int>[];
      final crashing = module
          .stream<int>('crash_at', arguments: {'from': 5, 'crash_at': 3})
          .forEach(seen.add);
      await expectLater(
        crashing,
        throwsA(
          isA<FfiTrapException>().having(
            (error) => error.message,
            'message',
            contains('crashed at 3'),
          ),
        ),
      );
      expect(seen, [5, 4]);
      final sum = await module.call<int>('add', arguments: {'a': 2, 'b': 2});
      expect(sum, 4);
    });

    test(
      'cancelled computes no more elements and closes in the module',
      () async {
        final first = await module
            .stream<int>('count-to', arguments: {'limit': 1000000000})
            .take(3)
            .toList();
        expect(first, [1, 2, 3]);
        for (var round = 0; round < 200; round++) {
          await module
              .stream<int>('count-to', arguments: {'limit': 1000})
              .first;
        }
        final sum = await module.call<int>('add', arguments: {'a': 3, 'b': 3});
        expect(sum, 6);
      },
    );

    test('of a function returning no stream asks for call()', () async {
      final numbers = module.stream<int>('add', arguments: {'a': 1, 'b': 2});
      await expectLater(
        numbers.toList(),
        throwsA(
          isA<FfiCallException>().having(
            (error) => error.message,
            'message',
            contains('call<T>()'),
          ),
        ),
      );
    });
  });

  group('the system interface', () {
    test('gives random numbers and the time', () async {
      final random = await module.call<List<int>>(
        'random',
        type: const ListType<int>(ClassType<int>()),
      );
      final now = await module.call<int>('now');
      expect(random, hasLength(2));
      expect(random.first, isNot(random.last));
      expect(
        (now - DateTime.now().millisecondsSinceEpoch).abs(),
        lessThan(60000),
      );
    });

    test('gives no files and no environment', () async {
      final read = module.call<String>(
        'read_file',
        arguments: {'path': '/etc/passwd'},
      );
      await expectLater(
        read,
        throwsA(
          isA<FfiCallException>().having(
            (error) => error.message,
            'message',
            contains('No such file or directory'),
          ),
        ),
      );
      final environment = await module.call<List<String>>(
        'environment',
        type: const ListType<String>(ClassType<String>()),
      );
      expect(environment, isEmpty);
    });

    test('writes standard output and error to the log', () async {
      await module.call<void>('print', arguments: {'text': 'from the module'});
    });
  });
}
