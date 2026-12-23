// spring_ffi_core's part (FfiExchangeGeneration): the class written for an
// @FfiExchange interface, the names it calls, the misuses the build
// refuses (all in one report), and the check of the module's name against
// an application's configuration.
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/ffi/ffi_exchange_model.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/spring_builder.dart';

const _imports = '''
import 'dart:typed_data';

import 'package:spring_ffi_core/spring_ffi_core.dart';
''';

const _effects = '''
@Introspected()
class Blur {
  const Blur({required this.sigma});
  final double sigma;
}

@Introspected()
class Histogram {
  const Histogram({required this.levels});
  final List<int> levels;
}

@FfiExchange('effects')
abstract interface class Effects {
  Future<Uint8List> grayscale(Uint8List picture);

  @FfiExchange('blur-v2')
  Future<Uint8List> blur(Uint8List picture, Blur blur);

  Future<Histogram> histogramOf(Uint8List picture, {int bucketCount = 16});

  Future<List<int>> levels(int maxLevel);

  Stream<Uint8List> pulseFrames(Uint8List picture, int frameCount);

  Future<void> reset();
}
''';

Future<TestBuilderResult> _build(String source) => buildPackage({
  'lib/src/beans.dart': scanRoot,
  'lib/src/service.dart': '$coreImport$_imports$source',
});

Future<String> _errors(String source) async {
  final result = await _build(source);
  expect(result.succeeded, isFalse, reason: source);
  return result.errors.join('\n');
}

// The build of an application declaring [source], with [config] as its
// `application.yml` and [files] beside it.
Future<TestBuilderResult> _application(
  String source, {
  String? config,
  Map<String, String> files = const {},
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  return await testBuilder(
    SpringBuilder(generations: packageGenerations),
    {
      'pkg|bin/main.dart':
          '''
import 'package:spring_boot_dart/spring_boot_dart.dart';
$_imports
import 'spring_gen/main.spring.dart';

$source

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''',
      'pkg|lib/resources/application.yml': ?config,
      for (final MapEntry(:key, :value) in files.entries) 'pkg|$key': value,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
  );
}

void main() {
  group('the generated class', () {
    late String module;

    setUpAll(() async {
      final result = await _build(_effects);
      expect(result.errors, isEmpty);
      module = normalize(moduleText(result));
    });

    test('compiles against spring_ffi_core', () async {
      expect(
        await compileErrors({'lib/src/service.dart': '$_imports$_effects'}),
        isEmpty,
      );
    });

    test('is the bean of the interface, over FfiTemplate', () {
      expect(
        module,
        hasCode(
          r'create: (r) => _$EffectsFfiExchange(r.dependency<FfiTemplate>())',
        ),
      );
      expect(
        module,
        hasCode(r'final class _$EffectsFfiExchange implements Effects {'),
      );
      expect(
        module,
        hasCode(r"""
_$EffectsFfiExchange(this._ffi) {
  _ffi.modules.module(r'effects');
}
"""),
      );
    });

    test('sends bytes as parts and the rest as JSON, by snake_case names', () {
      expect(
        module,
        hasCode("""
Future<Uint8List> grayscale(Uint8List picture) =>
    _ffi.call<Uint8List>(r'effects', r'grayscale',
        parts: <String, Uint8List>{r'picture': picture});
"""),
      );
      expect(
        module,
        hasCode("""
Future<Histogram> histogramOf(Uint8List picture, {int bucketCount = 16}) =>
    _ffi.call<Histogram>(r'effects', r'histogram_of',
        arguments: <String, Object?>{r'bucket_count': bucketCount},
        parts: <String, Uint8List>{r'picture': picture});
"""),
      );
    });

    test('calls a function by a name of its own', () {
      expect(
        module,
        hasCode("_ffi.call<Uint8List>(r'effects', r'blur-v2',"),
      );
    });

    test('reads a generic result by its type, streams with stream()', () {
      expect(
        module,
        hasCode(
          "_ffi.call<List<int>>(r'effects', r'levels', "
          "arguments: <String, Object?>{r'max_level': maxLevel}, "
          'type: const ListType<int>(ClassType<int>()))',
        ),
      );
      expect(
        module,
        hasCode("_ffi.stream<Uint8List>(r'effects', r'pulse_frames',"),
      );
      expect(module, hasCode("_ffi.call<void>(r'effects', r'reset')"));
    });
  });

  group('the build refuses', () {
    test('a class that is not an interface', () async {
      final errors = await _errors('''
@FfiExchange('effects')
class Effects {
  Future<int> add(int a, int b) async => a + b;
}
''');
      expect(errors, contains('Declare it `abstract interface class'));
    });

    test('every wrong method of an interface, in one report', () async {
      final errors = await _errors('''
@FfiExchange('effects')
abstract interface class Effects {
  int add(int a, int b);

  Stream<void> ticks();

  Future<int> length(Uint8List? data);

  Future<int> apply(int Function(int) step);

  Future<int> countTo(int limit);

  @FfiExchange('count_to')
  Future<int> countUpTo(int limit);

  int get size;

  Future<T> any<T>();

  Future<int> twice(int fooBar, int foo_bar);

  @FfiExchange('')
  Future<int> unnamed();
}
''');
      expect(errors, contains('Effects.add returns int'));
      expect(errors, contains('Stream<void>'));
      expect(errors, contains('the bytes data are nullable'));
      expect(errors, contains('the parameter step is a int Function(int)'));
      expect(
        errors,
        contains('countTo and countUpTo both call the function count_to'),
      );
      expect(errors, contains('size is a property'));
      expect(errors, contains('Effects.any is generic'));
      expect(errors, contains('are both the argument foo_bar'));
      expect(errors, contains("@FfiExchange('') on Effects.unnamed"));
    });

    test('an interface without its module', () async {
      final errors = await _errors('''
@FfiExchange('')
abstract interface class Effects {
  Future<int> add(int a, int b);
}
''');
      expect(errors, contains('the interface names its module'));
    });

    test('a function name on a method of no @FfiExchange interface', () async {
      final errors = await _errors('''
@Component()
class Codec {
  @FfiExchange('encode')
  Future<int> encode() async => 1;
}
''');
      expect(errors, contains('Codec has no @FfiExchange naming its module'));
    });
  });

  group('in an application', () {
    const effects = '''
@FfiExchange('effects')
abstract interface class Effects {
  Future<int> add(int a, int b);
}
''';

    test('a module the configuration does not name fails the build', () async {
      final result = await _application(
        effects,
        config: '''
spring:
  ffi:
    modules:
      codec:
        location: resources:modules/codec.wasm
''',
      );
      expect(result.succeeded, isFalse);
      expect(
        result.errors.join('\n'),
        allOf(
          contains('the configuration names no module effects'),
          contains('it names codec'),
          contains('spring.ffi.modules.effects.location'),
        ),
      );
    });

    test('a module of a profile counts', () async {
      final result = await _application(
        effects,
        config: '''
spring:
  ffi:
    modules:
      codec:
        location: resources:modules/codec.wasm
---
spring:
  config:
    activate:
      on-profile: prod
  ffi:
    modules:
      effects:
        location: https://example.com/effects.wasm
''',
      );
      expect(result.errors, isEmpty);
    });

    test('a module of an imported file for a profile counts', () async {
      final result = await _application(
        effects,
        config: 'spring.config.import: ffi.yml\n',
        files: {
          'lib/resources/ffi.yml':
              'spring.ffi.modules.codec.location: resources:codec.wasm\n',
          'lib/resources/ffi-prod.yml':
              'spring.ffi.modules.effects.location: resources:effects.wasm\n',
          'lib/resources/codec.wasm': 'wasm',
          'lib/resources/effects.wasm': 'wasm',
        },
      );
      expect(result.errors, isEmpty);
    });

    test('a module given as a plain location counts', () async {
      final result = await _application(
        effects,
        config: 'spring.ffi.modules.effects: resources:modules/effects.wasm\n',
        files: {'lib/resources/modules/effects.wasm': 'wasm'},
      );
      expect(result.errors, isEmpty);
    });

    test('a file the build does not see may name the module', () async {
      final result = await _application(
        effects,
        config: '''
spring:
  config:
    import: optional:file:/etc/app/modules.yml
  ffi:
    modules:
      codec:
        location: https://example.com/codec.wasm
''',
      );
      expect(result.errors, isEmpty);
    });

    test(
      'spring.ffi.enabled: false leaves the part out of the build',
      () async {
        final result = await _application(
          effects,
          config: '''
spring:
  ffi:
    enabled: false
''',
        );
        expect(result.errors, isEmpty);
        final module = moduleText(
          result,
          AssetId('pkg', 'bin/spring_gen/main.spring.dart'),
        );
        expect(module, isNot(contains('FfiExchange(')));
        expect(module, isNot(contains('FfiTemplate')));
      },
    );

    test('a profile alone does not, even one the files activate', () async {
      final result = await _application(
        effects,
        config:
            'spring.profiles.active: debug\nspring.config.import: ffi.yml\n',
        files: {
          'lib/resources/ffi.yml': 'app.title: demo\n',
          'lib/resources/ffi-debug.yml': 'spring.ffi.enabled: false\n',
        },
      );
      expect(result.errors, isEmpty);
      final module = moduleText(
        result,
        AssetId('pkg', 'bin/spring_gen/main.spring.dart'),
      );
      expect(module, contains('FfiTemplate'));
    });

    test(
      'a configuration that names no module leaves it to the start',
      () async {
        final result = await _application(effects, config: 'app.name: demo');
        expect(result.errors, isEmpty);
      },
    );
  });

  test('snake_case names as Rust writes them', () {
    expect(snakeCase('countTo'), 'count_to');
    expect(snakeCase('readHTTPHeader'), 'read_http_header');
    expect(snakeCase('blur2D'), 'blur2_d');
    expect(snakeCase('add'), 'add');
    expect(snakeCase('already_snake'), 'already_snake');
    expect(snakeCase('toJSON'), 'to_json');
  });
}
