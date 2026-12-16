// Several in-memory builds of the real starters per test; a busy machine
// takes minutes for them.
@Timeout(Duration(minutes: 6))
library;

// The registries of the locks of @Scheduled follow every profile: a
// registry that `spring.task.scheduling.lock.registry` names without a
// profile or in a profile (its file, or a document of application.yml with
// `on-profile`) is in the build, and the active profile chooses one when
// the application starts (`ConditionalOnLockRegistry`). A base `jdbc` with
// `memory` in a debug profile has both.
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';
import '../support/real_sources.dart';

const _main = '''
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''';

const _pubspec =
    'name: pkg\npublish_to: none\ndependencies:\n'
    '  spring_boot_starter_data: any\n'
    '  spring_boot_starter_scheduling: any\n';

const _base = '''
spring:
  task:
    scheduling:
      lock:
        enabled: true
        registry: jdbc
''';

/// The generated application of `pkg`, its configuration files [config]
/// (by path below lib/resources/), without whitespace.
Future<String> _application(Map<String, String> config) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await loadRealPubspecs(readerWriter);
  final own = await loadRealSources(readerWriter, {
    'pkg|pubspec.yaml': _pubspec,
    'pkg|bin/main.dart': _main,
    for (final MapEntry(key: path, value: text) in config.entries)
      'pkg|lib/resources/$path': text,
  });
  final result = await testBuilder(
    SpringBuilder(generations: packageGenerations),
    own,
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
  );
  expect(result.errors, isEmpty);
  return moduleText(
    result,
    AssetId('pkg', 'bin/spring_gen/main.spring.dart'),
  ).replaceAll(RegExp(r'\s+'), '');
}

const _memory = '.springBootStarterSchedulingLockMemoryAutoConfiguration';
const _jdbc = '.springBootStarterDataLockRegistryAutoConfiguration';

void main() {
  test('a registry named without a profile only: that one', () async {
    final code = await _application({'application.yml': _base});
    expect(code, contains(_jdbc));
    expect(code, isNot(contains(_memory)));
  });

  test("another registry in a profile's file: both", () async {
    final code = await _application({
      'application.yml': _base,
      'application-debug.yml': 'spring.task.scheduling.lock.registry: memory\n',
    });
    expect(code, contains(_jdbc));
    expect(code, contains(_memory));
  });

  test('another registry in a document of a profile: both', () async {
    final code = await _application({
      'application.properties':
          'spring.task.scheduling.lock.enabled=true\n'
          'spring.task.scheduling.lock.registry=jdbc\n'
          '#---\n'
          'spring.config.activate.on-profile=debug\n'
          'spring.task.scheduling.lock.registry=memory\n',
    });
    expect(code, contains(_jdbc));
    expect(code, contains(_memory));
  });

  test('a registry named in a profile only, the locks on without one: that '
      'one', () async {
    final code = await _application({
      'application.yml': 'spring.task.scheduling.lock.enabled: true\n',
      'application-prod.properties':
          'spring.task.scheduling.lock.registry=jdbc\n',
    });
    expect(code, contains(_jdbc));
    expect(code, isNot(contains(_memory)));
  });

  test('the locks off without a profile: no registry, whatever a profile '
      'names', () async {
    final code = await _application({
      'application.yml': 'spring.task.scheduling.lock.registry: jdbc\n',
      'application-debug.yml': 'spring.task.scheduling.lock.registry: memory\n',
    });
    expect(code, isNot(contains(_jdbc)));
    expect(code, isNot(contains(_memory)));
  });
}
