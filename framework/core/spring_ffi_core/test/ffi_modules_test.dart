// The registry of modules and the template over it, without a context.
@TestOn('node')
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show prepareTestPlatform;
import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  setUpAll(prepareTestPlatform);

  test('loads every module that is not lazy at the start, and the template '
      'calls each by name', () async {
    final modules = FfiModules([
      testModule(name: 'first'),
      testModule(name: 'second'),
      testModule(name: 'later', lazy: true),
    ]);
    addTearDown(modules.destroy);
    await modules.afterPropertiesSet();
    expect(modules.names, ['first', 'second', 'later']);
    expect(modules.module('first').isLoaded, isTrue);
    expect(modules.module('second').isLoaded, isTrue);
    expect(modules.module('later').isLoaded, isFalse);

    final template = FfiTemplate(modules);
    final sum = await template.call<int>(
      'later',
      'add',
      arguments: {'a': 1, 'b': 2},
    );
    final reversed = await template.call<Uint8List>(
      'first',
      'reverse',
      parts: {
        'data': Uint8List.fromList([1, 2]),
      },
    );
    final numbers = await template
        .stream<int>('second', 'count-to', arguments: {'limit': 3})
        .toList();
    expect(sum, 3);
    expect(reversed, [2, 1]);
    expect(numbers, [1, 2, 3]);
    expect(modules.module('later').isLoaded, isTrue);
  });

  test('modules keep their own state', () async {
    final modules = FfiModules([
      testModule(name: 'first'),
      testModule(name: 'second'),
    ]);
    addTearDown(modules.destroy);
    await modules.afterPropertiesSet();
    final template = FfiTemplate(modules);
    await template.call<int>('first', 'calls');
    final first = await template.call<int>('first', 'calls');
    final second = await template.call<int>('second', 'calls');
    expect(first, 2);
    expect(second, 1);
  });

  test('with only lazy modules the start does not wait for anything', () {
    final modules = FfiModules([testModule(lazy: true)]);
    addTearDown(modules.destroy);
    final started = modules.afterPropertiesSet();
    expect(started, isNot(isA<Future<void>>()));
  });

  test('a start where modules fail names every failure at once', () async {
    final modules = FfiModules([
      testModule(name: 'good'),
      testModule(name: 'unsigned', verified: false),
      testModule(name: 'elsewhere', served: false),
    ]);
    addTearDown(modules.destroy);
    await expectLater(
      Future.sync(modules.afterPropertiesSet),
      throwsA(
        isA<FfiModulesLoadException>()
            .having(
              (error) => error.failures.map((failure) => failure.module),
              'modules',
              unorderedEquals(['unsigned', 'elsewhere']),
            )
            .having(
              (error) => '$error',
              'text',
              allOf(contains('unsigned'), contains('elsewhere')),
            ),
      ),
    );
  });

  test('limits over the total memory fail the start before any load', () {
    final engine = RecordingEngine();
    final modules = FfiModules(
      [
        testModule(name: 'a', engine: engine, memory: DataSize.ofMegabytes(64)),
        testModule(name: 'b', engine: engine, memory: DataSize.ofMegabytes(64)),
      ],
      totalMemory: DataSize.ofMegabytes(100),
    );
    expect(
      modules.afterPropertiesSet,
      throwsA(
        isA<FfiModulesLoadException>().having(
          (error) => '$error',
          'text',
          allOf(contains('128.0 MB'), contains('spring.ffi.total-memory')),
        ),
      ),
    );
    expect(engine.compiled, isEmpty);
  });

  test('a module of no such name names the known ones, under the '
      "exception's own name, which a release build does not minify", () {
    final modules = FfiModules([testModule(name: 'effects', lazy: true)]);
    expect(
      () => modules.module('codec'),
      throwsA(
        isA<FfiModuleNotFoundException>().having(
          (error) => '$error',
          'text',
          allOf(
            startsWith('FfiModuleNotFoundException (module codec): '),
            contains('effects'),
          ),
        ),
      ),
    );
  });

  test(
    'destroy closes the modules, and a later call loads them again',
    () async {
      final module = testModule();
      final modules = FfiModules([module]);
      await modules.afterPropertiesSet();
      await module.call<int>('calls');
      modules.destroy();
      expect(module.isLoaded, isFalse);
      final fresh = await module.call<int>('calls');
      expect(fresh, 1);
      module.close();
    },
  );

  test('calls at the same time load the module once', () async {
    final module = testModule(lazy: true);
    addTearDown(module.close);
    final sums = await Future.wait([
      for (var index = 0; index < 5; index++)
        module.call<int>('add', arguments: {'a': index, 'b': 1}),
    ]);
    final counted = await module.call<int>('calls');
    expect(sums, [1, 2, 3, 4, 5]);
    expect(counted, 1);
  });
}
