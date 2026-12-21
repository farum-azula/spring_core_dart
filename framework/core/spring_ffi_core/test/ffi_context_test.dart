// The auto-configuration in a context: modules from spring.ffi.modules,
// FfiModules and FfiTemplate as beans, each module a bean found by its
// name as qualifier, every load failure in one start error, the switch.
@TestOn('node')
library;

import 'dart:typed_data';

import 'package:spring_boot_dart/spring_auto_configuration.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_ffi_core/spring_auto_configuration.dart';
import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Uses one module by its qualifier, the others through the template.
final class Thumbnails {
  Thumbnails(this.effects, this.template);

  final FfiModule effects;
  final FfiTemplate template;

  Future<Uint8List> flip(Uint8List picture) =>
      effects.call<Uint8List>('reverse', parts: {'data': picture});

  Future<int> add(int a, int b) =>
      template.call<int>('codec', 'add', arguments: {'a': a, 'b': b});
}

final _thumbnails = BeanModule('thumbnails', [
  BeanDefinition<Thumbnails>(
    name: 'thumbnails',
    create: (r) => Thumbnails(
      r.dependency<FfiModule>(qualifier: 'effects'),
      r.dependency<FfiTemplate>(),
    ),
  ),
]);

void main() {
  final bytes = testModuleBytes();
  final sha256 = Sha256.hex(Sha256.digest(bytes));

  ApplicationContextRunner runner() => const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springFfiCoreAutoConfiguration)
      .withInitializer(
        ApplicationContextInitializer.of(
          (context) => context.addProtocolResolver(
            FunctionProtocolResolver(
              (location, _) => location == '${testLocation}test.wasm'
                  ? ByteArrayResource(bytes)
                  : null,
            ),
          ),
        ),
      )
      .withPropertyValues(['logging.level.root=warn']);

  test(
    'each module is a bean by its name, and the template reaches them all',
    () async {
      await runner()
          .withUserConfiguration(_thumbnails)
          .withPropertyValues([
            'spring.ffi.modules.effects.location=${testLocation}test.wasm',
            'spring.ffi.modules.effects.sha256=$sha256',
            'spring.ffi.modules.codec.location=${testLocation}test.wasm',
            'spring.ffi.modules.codec.sha256=$sha256',
            'spring.ffi.modules.codec.lazy=true',
          ])
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final modules = context.getBean<FfiModules>();
            expect(modules.names, unorderedEquals(['effects', 'codec']));
            expect(modules.module('effects').isLoaded, isTrue);
            expect(modules.module('codec').isLoaded, isFalse);
            expect(
              context.getBean<FfiModule>(qualifier: 'effects'),
              same(modules.module('effects')),
            );
            expect(
              context.getBeanByName('ffiModule.codec'),
              same(modules.module('codec')),
            );
            final thumbnails = context.getBean<Thumbnails>();
            final flipped = await thumbnails.flip(
              Uint8List.fromList([1, 2, 3]),
            );
            final sum = await thumbnails.add(20, 22);
            expect(flipped, [3, 2, 1]);
            expect(sum, 42);
          });
    },
  );

  test('the defaults apply to every module that sets nothing itself', () async {
    await runner()
        .withPropertyValues([
          'spring.ffi.defaults.lazy=true',
          'spring.ffi.defaults.memory=8MB',
          'spring.ffi.modules.first.location=${testLocation}test.wasm',
          'spring.ffi.modules.first.sha256=$sha256',
          'spring.ffi.modules.second.location=${testLocation}test.wasm',
          'spring.ffi.modules.second.sha256=$sha256',
          'spring.ffi.modules.second.memory=16MB',
          'spring.ffi.modules.second.lazy=false',
        ])
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final modules = context.getBean<FfiModules>();
          final first = modules.module('first');
          final second = modules.module('second');
          expect(first.settings.lazy, isTrue);
          expect(first.settings.memory, DataSize.ofMegabytes(8));
          expect(second.settings.lazy, isFalse);
          expect(second.settings.memory, DataSize.ofMegabytes(16));
          expect(first.isLoaded, isFalse);
          expect(second.isLoaded, isTrue);
        });
  });

  test('a start where modules fail to load fails once, naming each', () async {
    await runner()
        .withPropertyValues([
          'spring.ffi.modules.unsigned.location=${testLocation}test.wasm',
          'spring.ffi.modules.nowhere.location=${testLocation}missing.wasm',
          'spring.ffi.modules.nowhere.sha256=$sha256',
        ])
        .runAsync((context) async {
          expect(context.startupFailure, isNotNull);
          final failure = '${context.startupFailure}';
          expect(failure, contains('unsigned'));
          expect(failure, contains('nowhere'));
          expect(failure, contains('allow-unverified'));
        });
  });

  test(
    'without modules there is no module bean and the start loads nothing',
    () async {
      await runner().runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context, hasSingleBean<FfiTemplate>());
        expect(context.getBean<FfiModules>().names, isEmpty);
        expect(context, doesNotHaveBean<FfiModule>());
      });
    },
  );

  test('spring.ffi.enabled=false leaves every bean out', () async {
    await runner()
        .withPropertyValues([
          'spring.ffi.enabled=false',
          'spring.ffi.modules.effects.location=${testLocation}test.wasm',
        ])
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          expect(context, doesNotHaveBean<FfiModules>());
          expect(context, doesNotHaveBean<FfiTemplate>());
          expect(context, doesNotHaveBean<FfiModule>());
        });
  });

  test('an engine of the application replaces the host engine', () async {
    final engine = RecordingEngine();
    await runner()
        .withBean<WasmEngine>(() => engine)
        .withPropertyValues([
          'spring.ffi.modules.effects.location=${testLocation}test.wasm',
          'spring.ffi.modules.effects.sha256=$sha256',
        ])
        .runAsync((context) async {
          expect('${context.startupFailure}', contains('recorded'));
          expect(engine.compiled, hasLength(1));
        });
  });
}
