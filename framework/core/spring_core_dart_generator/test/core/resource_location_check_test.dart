// The build's check of the locations of the configuration (the properties
// of type ResourceLocation, listed under `locations` in the
// spring_metadata.json of the packages it reaches): a file of
// lib/resources/, an asset (asset:, declared in its package's
// pubspec.yaml), a secure address, a sha256 of 64 hexadecimal digits;
// every problem in one report. What only the start knows is left to it.
import 'dart:convert';
import 'dart:isolate';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:package_config/package_config.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/package_directories.dart';

const _main = '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''';

// A spring_metadata.json whose [locations] a class of the application
// reads, or the bean [type] of the auto-configuration [module].
String _metadata(
  List<String> locations, {
  String type = 'AppFiles',
  String? module,
}) => jsonEncode({
  if (module != null)
    'beans': [
      {
        'name': 'properties',
        'type': type,
        'modules': [module],
      },
    ],
  'locations': [
    for (final location in locations) {'name': location, 'class': type},
  ],
});

// The build of the application `pkg` whose configuration is [config]: with
// [files] beside it, the [dependencies] of its pubspec.yaml, the files of
// other [packages] by name (a dependency without any has no dependencies
// itself), and [packageDirectories] for what is on disk.
// Its properties `app.files.*`, `app.catalogs[*]` and `app.logo` are
// locations.
Future<({String errors, String warnings})> _build(
  String config, {
  Map<String, String> files = const {},
  List<String> dependencies = const [],
  Map<String, Map<String, String>> packages = const {},
  PackageDirectories? packageDirectories,
  String main = 'bin/main.dart',
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  final others = {
    for (final name in dependencies) name: {'pubspec.yaml': 'name: $name\n'},
    ...packages,
  };
  for (final MapEntry(key: name, value: content) in others.entries) {
    for (final MapEntry(key: path, value: text) in content.entries) {
      readerWriter.testing.writeString(AssetId(name, path), text);
    }
  }
  final workspace = await loadPackageConfigUri((await Isolate.packageConfig)!);
  final warnings = <String>[];
  final result = await testBuilder(
    SpringBuilder(
      generations: packageGenerations,
      packageDirectories: packageDirectories,
    ),
    {
      'pkg|$main': _main,
      'pkg|pubspec.yaml': [
        'name: pkg',
        'dependencies:',
        for (final name in dependencies) '  $name: any',
        'flutter:',
        '  assets:',
        '    - assets/files/',
      ].join('\n'),
      'pkg|lib/spring_gen/spring_metadata.json': _metadata([
        'app.files.*',
        'app.catalogs[*]',
        'app.logo',
      ]),
      'pkg|lib/resources/application.yml': config,
      for (final MapEntry(:key, :value) in files.entries) 'pkg|$key': value,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
    onLog: (record) {
      if (record.level.name == 'WARNING') {
        warnings.add(record.message);
      }
    },
    packageConfig: PackageConfig([
      ...workspace.packages,
      Package('pkg', Uri.parse('file:///pkg/')),
      for (final name in others.keys)
        if (workspace[name] == null) Package(name, Uri.parse('file:///$name/')),
    ]),
  );
  return (errors: result.errors.join('\n'), warnings: warnings.join('\n'));
}

String _file(String location) => 'app.files.report.location: $location\n';

const _insecure = 'spring.remote.allow-insecure: true\n';

const _flutter = 'spring_boot_starter_flutter';

void main() {
  group('a file of lib/resources/', () {
    test('that is there builds', () async {
      final build = await _build(
        '${_file('resources:reports/logo.png')}'
        'app.logo: reports/logo.png\n',
        files: {'lib/resources/reports/logo.png': 'png'},
      );
      expect(build.errors, isEmpty);
    });

    test('that is not there fails', () async {
      final build = await _build(_file('reports/none.png'));
      expect(
        build.errors,
        contains(
          '  - app.files.report (the configuration): there is no file '
          'reports/none.png in ',
        ),
      );
    });

    test('that the build does not see is found on disk', () async {
      final build = await _build(
        _file('resources:models/big.glb'),
        packageDirectories: packagesOnDisk({
          'pkg': {'lib/resources/models/big.glb': 'glb'},
        }),
      );
      expect(build.errors, isEmpty);
    });

    test('a folder is not looked for', () async {
      final build = await _build(_file('resources:reports/'));
      expect(build.errors, isEmpty);
    });

    test("a test's application has test/resources/ too", () async {
      final build = await _build(
        '',
        main: 'test/app/main.dart',
        files: {
          'test/app/lib/resources/application.yml': _file(
            'resources:fixtures/a.pdf',
          ),
          'test/resources/fixtures/a.pdf': 'pdf',
        },
      );
      expect(build.errors, isEmpty);
    });
  });

  group('a file of a package', () {
    const packages = {
      'brand': {'pubspec.yaml': 'name: brand\ndependencies:\n  shapes: any\n'},
      'shapes': {
        'pubspec.yaml': 'name: shapes\n',
        'lib/resources/shapes/crate.bin': 'crate',
        'lib/resources/shapes/shapes.yml':
            'shapes.base: https://cdn.example.com\nshapes.file: none.png\n',
      },
    };

    test('that a dependency of the application brings is found', () async {
      final build = await _build(
        _file('resources:shapes/crate.bin'),
        dependencies: ['brand'],
        packages: packages,
      );
      expect(build.errors, isEmpty);
    });

    test('is read when the configuration imports it', () async {
      final build = await _build(
        r'''
spring.config.import: resources:shapes/shapes.yml
app.files.report.location: ${shapes.base}/a.pdf
app.logo: resources:${shapes.file}
''',
        dependencies: ['shapes'],
        packages: packages,
      );
      expect(
        build.errors,
        allOf(
          contains('app.logo (the configuration): there is no file none.png'),
          isNot(contains('app.files.report')),
        ),
      );
    });

    test('that the code of its auto-configuration embeds is found', () async {
      final build = await _build(
        'app.catalogs: ["resources:cards/catalog.json", '
        '"resources:cards/none.json"]\n',
        dependencies: ['cards'],
        packages: {
          'cards': {
            'pubspec.yaml': 'name: cards\n',
            'lib/src/catalog.dart': '''
abstract final class Catalog {
  static const path = 'cards/catalog.json';
  static const json = '{}';
}
''',
            'lib/spring_auto_configuration.dart': '''
import 'package:cards/src/catalog.dart';
import 'package:spring_boot_dart/spring_boot_dart.dart';

@AutoConfigurationModule()
final BeanModule cardsAutoConfiguration = BeanModule(
  'cardsAutoConfiguration',
  const [],
  resources: const {Catalog.path: Catalog.json},
);
''',
          },
        },
      );
      expect(
        build.errors,
        allOf(
          contains('there is no file cards/none.json'),
          isNot(contains('there is no file cards/catalog.json')),
        ),
      );
    });
  });

  group('asset:', () {
    test('a declared asset that exists builds', () async {
      final build = await _build(
        _file('asset:assets/files/logo.png'),
        files: {'assets/files/logo.png': 'png'},
        dependencies: [_flutter],
      );
      expect(build.errors, isEmpty);
    });

    test('a missing and an undeclared one fail, with the pubspec lines to '
        'add', () async {
      final build = await _build(
        '${_file('asset:assets/files/none.png')}'
        'app.logo: asset:assets/logo.png\n',
        files: {'assets/logo.png': 'png'},
        dependencies: [_flutter],
      );
      expect(
        build.errors,
        allOf(
          contains(
            'app.files.report (the configuration): there is no file '
            'assets/files/none.png in the package pkg',
          ),
          contains(
            'app.logo (the configuration): assets/logo.png is not declared '
            'in pubspec.yaml',
          ),
          contains('    - assets/'),
        ),
      );
    });

    test("another package's asset is looked up in that package", () async {
      const icons = {
        'pubspec.yaml': 'name: icons\nflutter:\n  assets:\n    - assets/\n',
      };
      final build = await _build(
        'app.files:\n'
        '  good.location: asset:packages/icons/assets/star.png\n'
        '  folder.location: asset:packages/icons/asset/star.png\n'
        '  package.location: asset:packages/icnos/assets/star.png\n',
        dependencies: [_flutter, 'icons'],
        packages: {'icons': icons},
        packageDirectories: packagesOnDisk({
          'icons': {...icons, 'assets/star.png': 'png'},
        }),
      );
      expect(
        build.errors,
        allOf(
          isNot(contains('app.files.good')),
          contains('there is no file asset/star.png in the package icons'),
          contains('there is no package icnos'),
        ),
      );
    });

    test("of a starter has its prefix in the starter's tests too", () async {
      final build = await _build(
        '',
        files: {
          'lib/spring_auto_configuration.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

@AutoConfigurationModule()
final BeanModule pkgAutoConfiguration = BeanModule(
  'pkgAutoConfiguration',
  const [],
);
''',
          'assets/files/logo.png': 'png',
          'test/app/lib/resources/application.yml':
              '${_file('asset:packages/pkg/assets/files/logo.png')}'
              'app.logo: asset:assets/files/logo.png\n'
              'app.catalogs: ["asset:packages/pkg/assets/files/none.png"]\n',
        },
        dependencies: [_flutter],
        main: 'test/app/main.dart',
      );
      expect(
        build.errors,
        allOf(
          contains(
            'app.catalogs[0] (the configuration): there is no file '
            'assets/files/none.png',
          ),
          isNot(contains('app.files.report')),
          isNot(contains('app.logo')),
        ),
      );
    });

    test('of a server is a prefix of its own ProtocolResolver', () async {
      final build = await _build(_file('asset:logo.txt'));
      expect(build.errors, isEmpty);
    });
  });

  // `sqlite3.wasm`, which a browser reads beside the page.
  group('a location of the page', () {
    const property = 'spring.datasource.sqlite.web.module';

    Future<String> errors(String value) async {
      final result = await _build(
        '$property: $value\n',
        packages: {
          'spring_boot_starter_data': {
            'pubspec.yaml': 'name: spring_boot_starter_data\n',
            'lib/spring_gen/spring_metadata.json': _metadata([property]),
          },
        },
        dependencies: ['spring_boot_starter_data'],
      );
      return result.errors;
    }

    test('is not looked for in lib/resources/', () async {
      expect(await errors('db/sqlite3.wasm'), isEmpty);
    });

    test('is checked as any other once it has a prefix', () async {
      expect(
        await errors('resources:sqlite3.wasm'),
        contains('there is no file sqlite3.wasm'),
      );
      expect(
        await errors('http://cdn.example/sqlite3.wasm'),
        contains(property),
      );
    });
  });

  test('an insecure address and a bad sha256, in one report', () async {
    final build = await _build('''
app.files.report:
  location: http://192.168.1.10/report.pdf?token=very-secret-value
  sha256: abc
app.files.model.location: github:models
''');
    expect(
      build.errors,
      allOf(
        contains('The locations of the configuration cannot be read:'),
        contains(
          'app.files.report (the configuration): the connection to '
          'http://192.168.1.10/report.pdf',
        ),
        contains('is not secure: use https, or set'),
        contains(
          'app.files.report.sha256 (the configuration): not a SHA-256 in '
          'hexadecimal',
        ),
        contains('github: takes owner/repository/path@ref'),
        isNot(contains('very-secret-value')),
      ),
    );
    expect(
      'The locations of the configuration'.allMatches(build.errors),
      hasLength(1),
    );
  });

  group('left to the start:', () {
    test('what a placeholder only the start resolves gives', () async {
      final build = await _build(r'''
spring.remote.allow-insecure: ${ALLOW_INSECURE}
app.files:
  whole.location: ${REPORT_LOCATION}
  part.location: ${STORAGE_URL}/public/a.pdf
  random.location: https://cdn.example.com/a.pdf?v=${random.uuid}
  digest: { location: https://cdn.example.com/a.pdf, sha256: '${REPORT_SHA}' }
  default.location: ${REPORT:resources:none.pdf}
  known.location: resources:none.pdf
''');
      expect(build.errors, contains('app.files.known (the configuration)'));
      for (final name in ['whole', 'part', 'random', 'digest', 'default']) {
        expect(build.errors, isNot(contains('app.files.$name')), reason: name);
      }
      expect(build.errors, isNot(contains('PlaceholderResolution')));
    });

    test('a placeholder another profile resolves', () async {
      final build = await _build(
        'app.title: reports\n',
        files: {
          'lib/resources/application-mobile.yml': _file(
            r'https://${app.host}/report.pdf',
          ),
          'lib/resources/application-android.yml': 'app.host: a.example.com\n',
          'lib/resources/application-ios.yml': 'app.host: i.example.com\n',
          'lib/resources/application-dev.yml': 'app.channel: dev\n',
          'lib/resources/application-prod.yml':
              'app.logo: resources:\${app.channel}.png\n',
        },
      );
      expect(build.errors, isEmpty);
    });

    test('the prefix of a ProtocolResolver', () async {
      final build = await _build(_file('storage:reports/a.pdf'));
      expect(build.errors, isEmpty);
    });
  });

  group('an address without TLS builds', () {
    const insecure = 'http://localhost:8080/report.pdf';

    test('when the configuration leaves it to the environment', () async {
      final build = await _build(
        '${_file(insecure)}'
        'spring.remote.allow-insecure: \${ALLOW_INSECURE:false}\n',
      );
      expect(build.errors, isEmpty);
    });

    test('when a profile that may run with its own allows it', () async {
      final build = await _build(
        'app.title: reports\n',
        files: {
          'lib/resources/application-android.yml': _file(insecure),
          'lib/resources/application-debug.yml': _insecure,
          'lib/resources/application-release.yml': _file(
            'https://cdn.example.com/report.pdf',
          ),
        },
      );
      expect(build.errors, isEmpty);
    });

    test('when a profile that application.yml activates allows it', () async {
      final build = await _build(
        'spring.profiles.active: lan\n${_file(insecure)}',
        files: {'lib/resources/application-lan.yml': _insecure},
      );
      expect(build.errors, isEmpty);
    });

    test('when the variant of an imported file allows it', () async {
      final build = await _build(
        'spring.config.import: [http.yml, files.yml]\n',
        files: {
          'lib/resources/http.yml': 'app.title: reports\n',
          'lib/resources/http-debug.yml': _insecure,
          'lib/resources/files.yml': _file(insecure),
        },
      );
      expect(build.errors, isEmpty);
    });

    test('when a document of two profiles allows it', () async {
      final build = await _build(
        'app.title: reports\n---\n'
        'spring.config.activate.on-profile: android & debug\n$_insecure',
        files: {'lib/resources/application-android.yml': _file(insecure)},
      );
      expect(build.errors, isEmpty);
    });

    test('when a file the build cannot read may allow it', () async {
      final build = await _build(
        'spring.config.import: "optional:file:/etc/app/lan.yml"\n'
        '${_file(insecure)}',
      );
      expect(build.errors, isEmpty);
    });
  });

  group('each profile is read by itself:', () {
    test('one that forbids an address without TLS has none', () async {
      final build = await _build(
        '$_insecure${_file('http://localhost:8080/report.pdf')}',
        files: {
          'lib/resources/application-prod.yml':
              'spring.remote.allow-insecure: false\n',
        },
      );
      expect(
        build.errors,
        contains('app.files.report (the profile prod): the connection to'),
      );
    });

    test('without the one application.yml activates', () async {
      final build = await _build(
        'spring.profiles.active: dev\n$_insecure',
        files: {
          'lib/resources/application-dev.yml':
              '${_file('http://localhost:8080/report.pdf')}'
              'app.logo: resources:dev.png\n',
          'lib/resources/application-prod.yml':
              'spring.remote.allow-insecure: false\n'
              '${_file('https://cdn.example.com/report.pdf')}'
              'app.logo: resources:prod.png\n',
          'lib/resources/dev.png': 'png',
        },
      );
      expect(
        build.errors,
        allOf(
          contains('app.logo (the profile prod): there is no file prod.png'),
          isNot(contains('app.files.report')),
          isNot(contains('dev.png')),
        ),
      );
    });

    test(
      'a list or a plain location of a profile replaces the other',
      () async {
        const local = 'http://localhost:9000/b.json';
        final build = await _build(
          '$_insecure'
          'app.catalogs: ["resources:a.json", "$local"]\n'
          'app.logo.location: $local\n',
          files: {
            'lib/resources/a.json': '{}',
            'lib/resources/application-prod.yml':
                'spring.remote.allow-insecure: false\n'
                'app.catalogs: ["resources:a.json"]\n'
                'app.logo: resources:a.json\n',
            'lib/resources/application-empty.yml':
                'spring.remote.allow-insecure: false\n'
                'app.catalogs: []\n'
                'app.logo: resources:a.json\n',
          },
        );
        expect(build.errors, isEmpty);
      },
    );

    test('documents, by a quoted profile and a commented separator', () async {
      final build = await _build(
        'app.title: reports\n'
        '--- # production\n'
        'spring.config.activate.on-profile: "prod" # live\n'
        '${_file('resources:none.pdf')}'
        '---\n'
        "spring.config.activate.on-profile: ['stage', 'demo']\n"
        '${_file('resources:none.pdf')}',
      );
      expect(
        build.errors,
        contains('app.files.report (the profiles demo, prod, stage)'),
      );
    });
  });

  test('a key in brackets keeps its dots', () async {
    final build = await _build(
      'app.files:\n'
      '  "[terms.pdf]":\n'
      '    location: resources:none.pdf\n',
    );
    expect(build.errors, contains('  - app.files[terms.pdf] ('));
  });

  test('a feature the build leaves out has no locations', () async {
    const config =
        'spring.ffi.modules.greeter.location: resources:greeter.wasm\n';
    final packages = {
      'spring_ffi_core': {
        'pubspec.yaml': 'name: spring_ffi_core\n',
        'lib/spring_gen/spring_metadata.json': _metadata(
          ['spring.ffi.modules.*'],
          type: 'FfiProperties',
          module: 'springFfiCoreAutoConfiguration',
        ),
      },
    };
    final on = await _build(
      config,
      dependencies: ['spring_ffi_core'],
      packages: packages,
    );
    expect(on.errors, contains('there is no file greeter.wasm'));
    final off = await _build(
      'spring.ffi.enabled: false\n$config',
      dependencies: ['spring_ffi_core'],
      packages: packages,
    );
    expect(off.errors, isEmpty);
    final offByPackage = await _build(
      'spring.config.import: resources:company/defaults.yml\n$config',
      dependencies: ['spring_ffi_core', 'company'],
      packages: {
        ...packages,
        'company': {
          'pubspec.yaml': 'name: company\n',
          'lib/resources/company/defaults.yml': 'spring.ffi.enabled: false\n',
        },
      },
    );
    expect(offByPackage.errors, isEmpty, reason: 'a file of a package');
  });
}
