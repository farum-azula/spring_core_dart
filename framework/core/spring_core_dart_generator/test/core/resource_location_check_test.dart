// The build's check of the locations of the configuration (the properties
// of type ResourceLocation, listed under `locations` in the
// spring_metadata.json of the packages it reaches): a file of
// lib/resources/, an asset (asset:, declared in its package's
// pubspec.yaml), a secure address, a sha256 of 64 hexadecimal digits;
// every problem in one report.
import 'dart:convert';
import 'dart:io';

import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

const _pubspec = '''
name: pkg
flutter:
  assets:
    - assets/files/
''';

// The metadata of the application itself: `app.files.*` are locations.
final String _metadata = jsonEncode({
  'locations': ['app.files.*'],
});

// The build of an application whose configuration is [config], with
// [files] beside it; [packageDirectories] finds other packages.
Future<TestBuilderResult> _application(
  String config, {
  Map<String, String> files = const {},
  PackageDirectories? packageDirectories,
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  return await testBuilder(
    SpringBuilder(
      generations: packageGenerations,
      packageDirectories: packageDirectories,
    ),
    {
      'pkg|bin/main.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''',
      'pkg|pubspec.yaml': _pubspec,
      'pkg|lib/spring_gen/spring_metadata.json': _metadata,
      'pkg|lib/resources/application.yml': config,
      for (final MapEntry(:key, :value) in files.entries) 'pkg|$key': value,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
  );
}

String _file(String location) => 'app.files.report.location: $location\n';

void main() {
  test('a file of lib/resources/ that is there builds', () async {
    final result = await _application(
      _file('resources:reports/logo.png'),
      files: {'lib/resources/reports/logo.png': 'png'},
    );
    expect(result.errors, isEmpty);
  });

  test('a file of lib/resources/ that is not there fails', () async {
    final result = await _application(_file('reports/none.png'));
    expect(
      result.errors.join('\n'),
      contains('app.files.report names reports/none.png, which is not in'),
    );
  });

  group('asset:', () {
    test('a declared asset that exists builds', () async {
      final result = await _application(
        _file('asset:assets/files/logo.png'),
        files: {'assets/files/logo.png': 'png'},
      );
      expect(result.errors, isEmpty);
    });

    test('a missing asset fails', () async {
      final result = await _application(_file('asset:assets/files/none.png'));
      expect(
        result.errors.join('\n'),
        contains(
          'app.files.report: there is no file assets/files/none.png in the '
          'package pkg',
        ),
      );
    });

    test('an undeclared asset fails with the pubspec lines to add', () async {
      final result = await _application(
        _file('asset:assets/logo.png'),
        files: {'assets/logo.png': 'png'},
      );
      expect(
        result.errors.join('\n'),
        allOf(
          contains('assets/logo.png is not declared in pubspec.yaml'),
          contains('    - assets/'),
        ),
      );
    });

    test("another package's asset is looked up in that package", () async {
      final root = Directory.systemTemp.createTempSync('location_check_');
      addTearDown(() => root.deleteSync(recursive: true));
      File('${root.path}/icons/pubspec.yaml')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          'name: icons\nflutter:\n  assets:\n    - assets/\n',
        );
      File('${root.path}/icons/assets/star.png')
        ..createSync(recursive: true)
        ..writeAsStringSync('png');
      File('${root.path}/.dart_tool/package_config.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode({
            'configVersion': 2,
            'packages': [
              {'name': 'icons', 'rootUri': '../icons/', 'packageUri': 'lib/'},
            ],
          }),
        );
      final directories = PackageDirectories(workingDirectory: root);
      final found = await _application(
        _file('asset:packages/icons/assets/star.png'),
        packageDirectories: directories,
      );
      expect(found.errors, isEmpty);
      final typo = await _application(
        '${_file('asset:packages/icons/asset/star.png')}'
        'app.files.other.location: asset:packages/icnos/assets/star.png\n',
        packageDirectories: directories,
      );
      expect(
        typo.errors.join('\n'),
        allOf(
          contains('there is no file asset/star.png in the package icons'),
          contains('there is no package icnos'),
        ),
      );
    });
  });

  test('an insecure address and a bad sha256, in one report', () async {
    final result = await _application('''
app.files.report:
  location: http://192.168.1.10/report.pdf
  sha256: abc
''');
    final errors = result.errors.join('\n');
    expect(
      errors,
      allOf(
        contains('The locations of the configuration cannot be read'),
        contains('the connection to app.files.report'),
        contains('app.files.report.sha256 is not a SHA-256'),
      ),
    );
  });
}
