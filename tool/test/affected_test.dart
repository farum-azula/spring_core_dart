// tool/affected.dart: which packages a change affects, so CI runs only
// their tests. A dev dependency counts only when the package's tests use
// it; the generator only when it writes code the tests run.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../affected.dart';
import '../package_dirs.dart';
import '../version.dart' as family;

void main() {
  group('rules (a temporary layout)', () {
    late Directory root;

    void write(String path, String text) => File(p.join(root.path, path))
      ..createSync(recursive: true)
      ..writeAsStringSync(text);

    setUp(() {
      root = Directory.systemTemp.createTempSync('affected_');
      write('core/pubspec.yaml', 'name: core\n');
      write('boot/pubspec.yaml', 'name: boot\ndependencies:\n  core: any\n');
      write('gen/pubspec.yaml', 'name: spring_core_dart_generator\n');
      write('mocks/pubspec.yaml', 'name: mocks\n');
    });

    tearDown(() => root.deleteSync(recursive: true));

    Map<String, Set<String>> dependencies(List<String> packages) =>
        localDependencies(packages, root: root.path);

    test('dependencies always count', () {
      expect(dependencies(['core', 'boot'])['boot'], {'core'});
    });

    test('a dev dependency counts when a test imports it', () {
      write(
        'app/pubspec.yaml',
        'name: app\ndev_dependencies:\n  mocks: any\n  boot: any\n',
      );
      write(
        'app/test/support/fakes.dart',
        "import 'package:mocks/mocks.dart';\n",
      );
      // Mentioned in a comment or string only: not used.
      write(
        'app/test/a_test.dart',
        '// package:boot/boot.dart\nvoid main() {}\n',
      );
      expect(dependencies(['boot', 'mocks', 'app'])['app'], {'mocks'});
    });

    test('integration_test counts like test', () {
      write('app/pubspec.yaml', 'name: app\ndev_dependencies:\n  mocks: any\n');
      write(
        'app/integration_test/app_test.dart',
        "export 'package:mocks/mocks.dart';\n",
      );
      expect(dependencies(['mocks', 'app'])['app'], {'mocks'});
    });

    test('the generator counts unless it only writes the example', () {
      const devGenerator =
          'dev_dependencies:\n  spring_core_dart_generator: any\n';
      write('app/pubspec.yaml', 'name: app\n$devGenerator');
      write('lib_pkg/pubspec.yaml', 'name: lib_pkg\n$devGenerator');
      write('lib_pkg/build.yaml', r'''
targets:
  $default:
    builders:
      spring_core_dart_generator:spring_core_dart:
        generate_for: [example/**]
      spring_core_dart_generator:spring_test:
        enabled: false
''');
      // Only the example, but test classes still generated: counts.
      write('half/pubspec.yaml', 'name: half\n$devGenerator');
      write('half/build.yaml', r'''
targets:
  $default:
    builders:
      spring_core_dart_generator:spring_core_dart:
        generate_for: [example/**]
''');
      final result = dependencies(['gen', 'app', 'lib_pkg', 'half']);
      expect(result['app'], {'gen'});
      expect(result['lib_pkg'], isEmpty);
      expect(result['half'], {'gen'});
    });

    group('the tests of the parts', () {
      const gen = 'spring_core_dart_generator';
      final packages = ['core', gen];

      setUp(() {
        write('$gen/pubspec.yaml', 'name: gen\ndependencies:\n  core: any\n');
        for (final part in ['core', 'data', 'flutter']) {
          write('$gen/lib/src/$part/a.dart', '');
          write('$gen/test/$part/a_test.dart', '');
        }
        // A part without tests of its own.
        write('$gen/lib/src/web/a.dart', '');
        write('$gen/test/support/helpers.dart', '');
        write('$gen/test/fixtures/table.json', '');
      });

      List<String> paths(List<String> changed) {
        final deps = dependencies(packages);
        return partTestPaths(
          changed,
          packages,
          affectedPackages(changed, packages, deps, root: root.path),
          deps,
          root: root.path,
        );
      }

      test('a change of parts runs their tests', () {
        expect(paths(['$gen/lib/src/data/x.dart']), ['$gen/test/data']);
        expect(
          paths([
            '$gen/test/flutter/a_test.dart',
            '$gen/lib/src/data/y/x.dart',
            '$gen/README.md',
          ]),
          ['$gen/test/data', '$gen/test/flutter'],
        );
        // The core's tests are a part's tests.
        expect(paths(['$gen/test/core/a_test.dart']), ['$gen/test/core']);
      });

      test('the core, the rest of the package, a dependency: all tests', () {
        for (final path in [
          '$gen/lib/src/core/x.dart',
          '$gen/lib/builder.dart',
          '$gen/lib/src/packages.dart',
          '$gen/build.yaml',
          '$gen/pubspec.yaml',
          '$gen/test/support/helpers.dart',
          '$gen/test/fixtures/table.json',
          // No test/web/: the part is checked by the others' tests.
          '$gen/lib/src/web/x.dart',
          'core/lib/x.dart',
          'tool/x.dart',
        ]) {
          expect(paths(['$gen/lib/src/data/x.dart', path]), isEmpty);
        }
      });

      test('a package without parted tests runs them all', () {
        expect(paths(['core/lib/src/data/x.dart']), isEmpty);
      });
    });

    test('dependents are affected through the chain', () {
      final packages = ['core', 'boot'];
      expect(
        affectedPackages(
          ['core/lib/x.dart'],
          packages,
          dependencies(packages),
          root: root.path,
        ),
        {'core', 'boot'},
      );
      expect(
        affectedPackages(
          ['boot/lib/x.dart'],
          packages,
          dependencies(packages),
          root: root.path,
        ),
        {'boot'},
      );
    });
  });

  group('this repository', () {
    final repo = p.dirname(p.dirname(p.fromUri(Platform.script)));
    final root = File(p.join(repo, 'pubspec.yaml')).existsSync()
        ? repo
        : Directory.current.path;
    final packages = [
      ...family.family,
      'example/server_guide',
      'extensions/language_server',
    ];
    late Map<String, Set<String>> dependencies;

    setUpAll(() => dependencies = localDependencies(packages, root: root));

    Set<String> affected(String path) =>
        affectedPackages([path], packages, dependencies, root: root);

    test('spring_core_dart depends on nothing of the family', () {
      // Its dev dependencies (spring_boot_dart, the generator) are only for
      // its example.
      expect(dependencies['spring_core_dart'], isEmpty);
    });

    test('a change in spring_boot_dart does not reach the core', () {
      expect(
        affected('framework/core/spring_boot_dart/lib/x.dart'),
        isNot(contains('spring_core_dart')),
      );
      expect(
        affected('framework/core/spring_boot_dart/lib/x.dart'),
        isNot(contains('spring_web_dart')),
      );
    });

    test('a generator change reaches the apps whose tests run its code', () {
      expect(affected('framework/core/spring_core_dart_generator/lib/x.dart'), {
        'spring_core_dart_generator',
        // Their tests start what the generator writes: server endpoints
        // (test/server/), controllers and secured beans (test/app/).
        'spring_security_core',
        'spring_boot_starter_websocket',
        'spring_boot_starter_web',
        'spring_boot_starter_security',
        'example/server_guide',
        // The actuator's properties are generated; the starter's test
        // applications (test/app/) are started through MockMvc.
        'spring_boot_actuator',
        'spring_boot_starter_actuator',
        // Its test applications are generated: repositories, transactions,
        // the SQLite driver glue.
        'spring_boot_starter_data',
        // The application of its build switch test (test/build_switch/) is
        // generated: the transaction-aware caches left out of the build.
        'spring_boot_starter_cache',
        // Through spring_security_core: the OAuth2 client depends on it,
        // the Flutter security package on both (the Flutter starter on
        // neither).
        'spring_boot_starter_oauth2_client',
        'spring_boot_starter_flutter_security',
        // It depends on the generator (the SQL lexer and the derived query
        // grammar of lib/query_syntax.dart).
        'extensions/language_server',
        // Its typed properties are generated (lib/src/config/).
        'spring_search_core',
        // Its test applications are generated: the HTTP service interfaces
        // of @ImportHttpServices, written as RestClient calls.
        'spring_boot_starter_restclient',
        // Its test applications are generated, and it depends on the data,
        // WebSocket and security packages above.
        'spring_boot_starter_supabase',
        // Its test function is generated.
        'spring_boot_starter_edge',
        // The application of its edge cases (test/cases/) is generated:
        // the proxies that follow state are the generator's.
        'spring_boot_starter_flutter_signals',
        // Its providers' modules (HTTP service clients, typed properties)
        // and its test applications are generated.
        'spring_boot_starter_ai',
        // The application of its tests (test/app/) is generated, and it
        // depends on the AI starter.
        'spring_boot_starter_flutter_ai',
        // Its client module (the Bot API's HTTP service client, its typed
        // properties) is generated.
        'spring_boot_starter_telegram',
        // Its example's application (example/) and the bootstrap of its
        // @SpringBootTest class (test/declarative/) are generated.
        'spring_messaging_core',
        // Its example's application (example/: the @FfiExchange interface
        // and the embedded module) and its @SpringBootTest bootstrap are
        // generated.
        'spring_ffi_core',
      });
    });

    test('the Flutter starter reaches the design starters and the Flutter '
        'security, navigation, scene, signals and AI packages', () {
      expect(
        affected(
          'framework/starters/spring_boot_starter_flutter/lib/x.dart',
        ),
        {
          'spring_boot_starter_flutter',
          'spring_boot_starter_flutter_material',
          'spring_boot_starter_flutter_cupertino',
          'spring_boot_starter_flutter_security',
          'spring_boot_starter_flutter_navigation',
          'spring_boot_starter_flutter_scene',
          'spring_boot_starter_flutter_signals',
          'spring_boot_starter_flutter_ai',
        },
      );
      expect(
        affected(
          'framework/starters/spring_boot_starter_oauth2_client/lib/x.dart',
        ),
        {
          'spring_boot_starter_oauth2_client',
          'spring_boot_starter_security',
          'spring_boot_starter_flutter_security',
          'example/server_guide',
          // Its tests start a server with the security starter.
          'spring_boot_starter_supabase',
          // Its test function checks bearer tokens with the security
          // starter.
          'spring_boot_starter_edge',
          // Its example and tests secure the endpoints with the security
          // starter.
          'spring_boot_starter_actuator',
        },
      );
    });

    test('every part of the generator has tests of its own', () {
      final generator = p.join(
        root,
        packageDir('spring_core_dart_generator', root: root),
      );
      final parts = [
        for (final entity in Directory(
          p.join(generator, 'lib', 'src'),
        ).listSync())
          if (entity is Directory) p.basename(entity.path),
      ];
      expect(parts, contains('data'));
      for (final part in parts) {
        expect(
          Directory(p.join(generator, 'test', part)).existsSync(),
          isTrue,
          reason: 'framework/core/spring_core_dart_generator/test/$part',
        );
        final path =
            'framework/core/spring_core_dart_generator/lib/src/$part/x.dart';
        expect(
          partTestPaths(
            [path],
            packages,
            affected(path),
            dependencies,
            root: root,
          ),
          part == 'core'
              ? isEmpty
              : ['framework/core/spring_core_dart_generator/test/$part'],
        );
      }
    });

    test('CI tests the AI starters a change reaches, and no experimental '
        'package', () {
      final all = [...packages, 'example/ai_guide'];
      final reached = affectedPackages(
        ['framework/core/spring_boot_dart/lib/x.dart'],
        all,
        localDependencies(all, root: root),
        root: root,
      );
      expect(
        reached,
        containsAll([
          'spring_boot_starter_ai',
          'spring_boot_starter_flutter_ai',
          'example/ai_guide',
        ]),
      );
      final tested = testedPackages(all, reached);
      expect(
        tested,
        containsAll([
          'spring_boot_dart',
          'example/server_guide',
          'spring_boot_starter_ai',
          'spring_boot_starter_flutter_ai',
          'example/ai_guide',
        ]),
      );
      expect(tested.where(family.experimental.contains), isEmpty);
      expect(
        testedPackages(
          all,
          affected('framework/starters/spring_boot_starter_ai/lib/x.dart'),
        ),
        containsAll([
          'spring_boot_starter_ai',
          'spring_boot_starter_flutter_ai',
        ]),
      );
    });

    test('the ZAP rules reach the server guide they scan', () {
      expect(affected('.zap/rules.tsv'), {'example/server_guide'});
      expect(affected('.zap/seed_hook.py'), {'example/server_guide'});
    });

    test('a core change reaches everything', () {
      expect(
        affected('framework/core/spring_core_dart/lib/x.dart'),
        packages.toSet(),
      );
    });

    test("the starters' applications are checked when the family changes", () {
      expect(
        familyAffected(
          affected(
            'framework/starters/spring_boot_starter_cache/lib/x.dart',
          ),
        ),
        isTrue,
      );
      expect(
        familyAffected(
          affected('framework/core/spring_core_dart_generator/lib/x.dart'),
        ),
        isTrue,
      );
      expect(
        familyAffected(affected('example/server_guide/bin/x.dart')),
        isFalse,
      );
      expect(
        familyAffected(
          affected(
            'framework/starters/spring_boot_starter_flutter/lib/x.dart',
          ),
        ),
        isFalse,
      );
      expect(
        familyAffected(
          affected(
            'framework/starters/spring_boot_starter_flutter_security/lib/x.dart',
          ),
        ),
        isFalse,
      );
      for (final design in const ['material', 'cupertino']) {
        final changed = affected(
          'framework/starters/spring_boot_starter_flutter_$design/lib/x.dart',
        );
        expect(changed, contains('spring_boot_starter_flutter_$design'));
        expect(familyAffected(changed), isFalse);
      }
      expect(familyAffected(affected('README.md')), isFalse);
    });
  });
}
