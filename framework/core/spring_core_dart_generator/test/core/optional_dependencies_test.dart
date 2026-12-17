// Several in-memory builds per test; a busy machine (CI runners, other
// test processes) takes minutes for them.
@Timeout(Duration(minutes: 6))
library;

// A starter's optional dependencies (`spring: optional_dependencies:` in
// its pubspec.yaml), as Maven's `<optional>true</optional>`: the
// generator does not follow them when it collects the auto-configurations
// of an application, so an optional package's modules come in only when
// the application, or another dependency that does not mark it optional,
// depends on it. The starter's own modules whose code uses it are left out
// without it, and switched on in the configuration they fail the build,
// naming the dependency to add; one without a build switch, which is in
// every build, always fails it.
import 'dart:isolate';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:package_config/package_config.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';
import '../support/real_sources.dart';
import '../support/spring_metadata.dart';

const _main = '''
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''';

// A store starter whose AI-backed module uses `neon_ai`, which it marks
// optional, behind a build switch. The pubspecs name only the packages of
// the test (the build reads them from memory), so the application reaches
// nothing else.
const _store = {
  'pubspec.yaml': '''
name: neon_store
dependencies:
  neon_ai: any
spring:
  optional_dependencies:
    - neon_ai
''',
  'lib/spring_auto_configuration.dart': '''
import 'package:neon_store/src/ai_store.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

@AutoConfigurationModule()
final BeanModule neonStoreAutoConfiguration = BeanModule('neonStore', []);

@AutoConfigurationModule(
  build: AutoConfigurationBuild(
    'neon.store.ai.enabled',
    whenMissing: BuildInclusion.never,
  ),
)
final BeanModule neonStoreAiAutoConfiguration = BeanModule(
  'neonStoreAi',
  aiStoreBeans,
);
''',
  'lib/src/ai_store.dart': '''
import 'package:neon_ai/neon_ai.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

final aiStoreBeans = <BeanDefinition<Object>>[
  BeanDefinition<Embedder>(name: 'storeEmbedder', create: (_) => Embedder()),
];
''',
};

// A kit starter that marks `neon_ai` optional too, and uses it in a module
// without a build switch: a module in every build.
const _kit = {
  'pubspec.yaml': '''
name: neon_kit
dependencies:
  neon_ai: any
spring:
  optional_dependencies:
    - neon_ai
''',
  'lib/spring_auto_configuration.dart': '''
import 'package:neon_kit/src/ai_tools.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

@AutoConfigurationModule()
final BeanModule neonKitToolsAutoConfiguration = BeanModule(
  'neonKitTools',
  aiToolBeans,
);
''',
  'lib/src/ai_tools.dart': '''
import 'package:neon_ai/neon_ai.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

final aiToolBeans = <BeanDefinition<Object>>[
  BeanDefinition<Embedder>(name: 'toolEmbedder', create: (_) => Embedder()),
];
''',
};

const _ai = {
  'pubspec.yaml': 'name: neon_ai\n',
  'lib/neon_ai.dart': 'class Embedder {}\n',
  'lib/spring_auto_configuration.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

@AutoConfigurationModule()
final BeanModule neonAiAutoConfiguration = BeanModule('neonAi', []);
''',
};

// A package that depends on neon_ai without marking it optional.
const _chat = {
  'pubspec.yaml': '''
name: neon_chat
dependencies:
  neon_ai: any
''',
  'lib/neon_chat.dart': 'class Chat {}\n',
};

const Map<String, Map<String, String>> _packages = {
  'neon_store': _store,
  'neon_kit': _kit,
  'neon_ai': _ai,
  'neon_chat': _chat,
};

String _pubspec(List<String> dependencies, {String extra = ''}) =>
    'name: pkg\npublish_to: none\ndependencies:\n'
    '${[for (final name in dependencies) '  $name: any\n'].join()}'
    '$extra';

/// Builds the application `pkg` whose pubspec.yaml is [pubspec], with
/// [config] as its application.properties; with [real], over the real
/// packages' pubspecs (the Supabase starter's), else over the test's.
Future<TestBuilderResult> _build(
  String pubspec, {
  String? config,
  bool real = false,
}) async {
  final isolateConfig = await loadPackageConfigUri(
    (await Isolate.packageConfig)!,
  );
  final packageConfig = PackageConfig([
    ...isolateConfig.packages,
    for (final name in _packages.keys)
      Package(
        name,
        Uri.parse('file:///$name/'),
        packageUriRoot: Uri.parse('file:///$name/lib/'),
      ),
  ]);
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  if (real) {
    await loadRealPubspecs(readerWriter);
  }
  await readerWriter.testing.loadIsolateSources();
  // The dependencies' files, readable (their pubspec.yaml too) but not
  // built.
  for (final MapEntry(key: package, value: files) in _packages.entries) {
    for (final MapEntry(key: path, value: text) in files.entries) {
      readerWriter.testing.writeString(AssetId(package, path), text);
    }
  }
  return await testBuilder(
    SpringBuilder(generations: packageGenerations),
    {
      'pkg|pubspec.yaml': pubspec,
      'pkg|bin/main.dart': _main,
      'pkg|lib/resources/application.properties': ?config,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    packageConfig: packageConfig,
    flattenOutput: true,
  );
}

Future<String> _application(
  String pubspec, {
  String? config,
  bool real = false,
}) async {
  final result = await _build(pubspec, config: config, real: real);
  expect(result.errors, isEmpty);
  return moduleText(
    result,
    AssetId('pkg', 'bin/spring_gen/main.spring.dart'),
  ).replaceAll(RegExp(r'\s+'), '');
}

void main() {
  group('reached only through an optional dependency', () {
    test('none of its modules are in the application', () async {
      final code = await _application(
        _pubspec(['neon_store']),
      );
      expect(code, contains('.neonStoreAutoConfiguration'));
      expect(code, isNot(contains('neonAiAutoConfiguration')));
      expect(code, isNot(contains('package:neon_ai/')));
    });

    test("the starter's module behind a build switch that uses it is left "
        'out', () async {
      final code = await _application(
        _pubspec(['neon_store']),
      );
      expect(code, isNot(contains('neonStoreAiAutoConfiguration')));
    });

    test('a module without a build switch that uses it fails the build, '
        'naming the module and the dependency to add', () async {
      final result = await _build(_pubspec(['neon_kit']));
      expect(result.succeeded, isFalse);
      expect(
        result.errors.join('\n'),
        allOf([
          contains('neon_kit.neonKitToolsAutoConfiguration'),
          contains('no build switch'),
          contains('optional dependency of neon_kit'),
          contains('dart pub add neon_ai'),
        ]),
      );
    });

    test('a module that uses it, switched on in the configuration, fails the '
        'build naming the dependency to add', () async {
      final result = await _build(
        _pubspec(['neon_store']),
        config: 'neon.store.ai.enabled=true\n',
      );
      expect(result.succeeded, isFalse);
      expect(
        result.errors.join('\n'),
        allOf([
          contains('neon_store.neonStoreAiAutoConfiguration'),
          contains('neon.store.ai.enabled'),
          contains('neon_ai'),
          contains('optional dependency of neon_store'),
          contains('pubspec.yaml'),
        ]),
      );
    });

    test('switched off, it builds as without it', () async {
      final code = await _application(
        _pubspec(['neon_store']),
        config: 'neon.store.ai.enabled=false\n',
      );
      expect(code, isNot(contains('neonStoreAiAutoConfiguration')));
    });
  });

  group('a direct dependency on it', () {
    test('brings its modules and those of the starters that use it', () async {
      final code = await _application(
        _pubspec(['neon_ai', 'neon_kit', 'neon_store']),
        config: 'neon.store.ai.enabled=true\n',
      );
      expect(code, contains('.neonAiAutoConfiguration'));
      expect(code, contains('.neonStoreAiAutoConfiguration'));
      expect(code, contains('.neonKitToolsAutoConfiguration'));
    });

    test('a package that depends on it without marking it optional brings '
        'it too', () async {
      final code = await _application(
        _pubspec(['neon_chat', 'neon_kit']),
      );
      expect(code, contains('.neonAiAutoConfiguration'));
      expect(code, contains('.neonKitToolsAutoConfiguration'));
    });

    test("a package's own optional dependencies are its dependencies: its "
        'examples and tests get them', () async {
      final code = await _application(
        _pubspec(
          ['neon_ai', 'neon_store'],
          extra: 'spring:\n  optional_dependencies:\n    - neon_ai\n',
        ),
      );
      expect(code, contains('.neonAiAutoConfiguration'));
    });
  });

  group("the Supabase starter's AI starter is optional", () {
    const sessions =
        'spring.ai.session.enabled=true\n'
        'spring.ai.session.repository.supabase.enabled=true\n';

    test('an application of the Supabase starter alone has none of the AI '
        "starter's code", () async {
      final code = await _application(
        _pubspec(['spring_boot_starter_supabase']),
        real: true,
      );
      expect(code, contains('.springBootStarterSupabaseAutoConfiguration,'));
      expect(code, contains('.springBootStarterSchedulingAutoConfiguration'));
      expect(code, isNot(contains('package:spring_boot_starter_ai/')));
      expect(code, isNot(contains('springBootStarterAi')));
      expect(code, isNot(contains('SessionRepositoryAutoConfiguration')));
      expect(code, isNot(contains('VectorStoreAutoConfiguration')));
    });

    test('its sessions switched on without the AI starter fail the build, '
        'naming spring_boot_starter_ai', () async {
      final result = await _build(
        _pubspec(['spring_boot_starter_supabase']),
        config: sessions,
        real: true,
      );
      expect(result.succeeded, isFalse);
      expect(
        result.errors.join('\n'),
        allOf([
          contains(
            'spring_boot_starter_supabase.'
            'springBootStarterSupabaseSessionRepositoryAutoConfiguration',
          ),
          contains('spring.ai.session.repository.supabase.enabled'),
          contains('dart pub add spring_boot_starter_ai'),
        ]),
      );
    });

    test('with the AI starter, its sessions are in the build', () async {
      final code = await _application(
        _pubspec(['spring_boot_starter_ai', 'spring_boot_starter_supabase']),
        config: sessions,
        real: true,
      );
      expect(code, contains('.springBootStarterAiAutoConfiguration,'));
      expect(
        code,
        contains(
          '.springBootStarterSupabaseSessionRepositoryAutoConfiguration',
        ),
      );
    });
  });

  group("the application's metadata", () {
    Future<Object?> built(List<String> dependencies) async {
      final result = await runMetadataBuilder(
        {
          'pubspec.yaml': _pubspec(dependencies),
          'lib/main.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

@SpringBootApplication()
void main() {}
''',
        },
        dependencies: _packages,
      );
      return result.json!['autoConfigurations'];
    }

    test(
      'lists no module of an optional dependency it does not depend on',
      () async {
        final modules = await built(['neon_store']);
        expect(modules, contains('neonStoreAutoConfiguration'));
        expect(modules, isNot(contains('neonAiAutoConfiguration')));
        expect(modules, isNot(contains('neonStoreAiAutoConfiguration')));
      },
    );

    test('lists them when it depends on it', () async {
      final modules = await built([
        'neon_ai',
        'neon_kit',
        'neon_store',
      ]);
      expect(modules, contains('neonAiAutoConfiguration'));
      expect(modules, contains('neonKitToolsAutoConfiguration'));
    });
  });
}
