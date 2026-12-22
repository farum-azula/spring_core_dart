// The locations the themes name, checked by the keys builder: an image is
// an asset that must exist and be declared in its package's pubspec.yaml
// (packages/<package>/... in that package's), a theme file is in
// lib/resources/, an address is secure unless allowed, a sha256 is 64
// hexadecimal digits; every problem in one report.
import 'dart:convert';
import 'dart:io';

import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/flutter/flutter_keys_builder.dart';
import 'package:test/test.dart';

const _pubspec = '''
name: app
dependencies:
  spring_boot_starter_flutter: any
  neon: any
flutter:
  assets:
    - assets/images/
''';

const _png = 'png';

// A directory with a package config listing [packages] (name to files,
// paths relative to the package), each in a directory of its own.
PackageDirectories _packages(Map<String, Map<String, String>> packages) {
  final root = Directory.systemTemp.createTempSync('theme_locations_');
  addTearDown(() => root.deleteSync(recursive: true));
  for (final MapEntry(key: name, value: files) in packages.entries) {
    for (final MapEntry(key: path, value: text) in files.entries) {
      File('${root.path}/$name/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
    }
  }
  File('${root.path}/.dart_tool/package_config.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode({
        'configVersion': 2,
        'packages': [
          for (final name in packages.keys)
            {'name': name, 'rootUri': '../$name/', 'packageUri': 'lib/'},
        ],
      }),
    );
  return PackageDirectories(workingDirectory: root);
}

// The SEVERE lines of the keys builder for the configuration [yaml], with
// [files] of the app beside it and [packages] on disk.
Future<String> _severe(
  String yaml, {
  Map<String, String> files = const {},
  Map<String, Map<String, String>> packages = const {},
  String pubspec = _pubspec,
}) async {
  final logs = <String>[];
  await testBuilder(
    FlutterKeysBuilder(packageDirectories: _packages(packages)),
    {
      'app|pubspec.yaml': pubspec,
      'app|lib/resources/application.yml': yaml,
      for (final MapEntry(:key, :value) in files.entries) 'app|$key': value,
    },
    rootPackage: 'app',
    onLog: (record) {
      if (record.level.name == 'SEVERE') {
        logs.add(record.message);
      }
    },
  );
  return logs.join('\n');
}

void main() {
  test('a declared asset that exists is a good image', () async {
    final severe = await _severe(
      'spring.flutter.theme.background.image.location: assets/images/bg.jpg\n',
      files: {'assets/images/bg.jpg': _png},
    );
    expect(severe, isEmpty);
  });

  test('a missing asset fails and names the property and its file', () async {
    final severe = await _severe(
      'spring.flutter.theme.background.image.location: assets/image/bg.jpg\n',
      files: {'assets/images/bg.jpg': _png},
    );
    expect(
      severe,
      allOf(
        contains('The locations of the themes cannot be read'),
        contains(
          'spring.flutter.theme.background.image.location '
          '(lib/resources/application.yml): there is no file '
          'assets/image/bg.jpg in the package app',
        ),
      ),
    );
  });

  test('an undeclared asset fails with the pubspec lines to add', () async {
    final severe = await _severe(
      'spring.flutter.theme.background.image.location: assets/bg.jpg\n',
      files: {'assets/bg.jpg': _png},
    );
    expect(
      severe,
      allOf(
        contains('assets/bg.jpg is not declared in pubspec.yaml'),
        contains('flutter:\n  assets:\n    - assets/'),
      ),
    );
  });

  group("another package's asset", () {
    const neon = {
      'pubspec.yaml': 'name: neon\nflutter:\n  assets:\n    - assets/images/\n',
      'assets/images/bg.jpg': _png,
      'assets/fonts/a.ttf': 'ttf',
    };

    test('is found in its directory and declared in its pubspec', () async {
      final severe = await _severe(
        'spring.flutter.theme.background.image:\n'
        '  location: asset:packages/neon/assets/images/bg.jpg\n'
        '  fallback: packages/neon/assets/images/bg.jpg\n',
        packages: {'neon': neon},
      );
      expect(severe, isEmpty);
    });

    test('a typo in its path fails', () async {
      final severe = await _severe(
        'spring.flutter.theme.background.image.location: '
        'packages/neon/assets/image/bg.jpg\n',
        packages: {'neon': neon},
      );
      expect(
        severe,
        contains('there is no file assets/image/bg.jpg in the package neon'),
      );
    });

    test('a file its pubspec does not declare fails', () async {
      final severe = await _severe(
        'spring.flutter.theme.background.image.location: '
        'packages/neon/assets/fonts/a.ttf\n',
        packages: {'neon': neon},
      );
      expect(
        severe,
        contains(
          'assets/fonts/a.ttf is not declared in the pubspec.yaml of neon',
        ),
      );
    });

    test('a package the app does not have fails', () async {
      final severe = await _severe(
        'spring.flutter.theme.background.image.location: '
        'packages/noen/assets/images/bg.jpg\n',
        packages: {'neon': neon},
      );
      expect(severe, contains('there is no package noen'));
    });
  });

  test('every image of a theme is checked, all in one report', () async {
    final severe = await _severe('''
spring.flutter.theme:
  background:
    screens:
      home:
        image: { location: assets/images/home.jpg }
  splash:
    background:
      image: { location: assets/images/splash.jpg }
    logo: { source: assets/images/logo.png, size: 96 }
  themes:
    ocean:
      tokens:
        brand:
          hero: { location: assets/images/hero.jpg, fallback: assets/images/fallback.jpg }
''');
    for (final missing in [
      'spring.flutter.theme.background.screens.home.image.location',
      'spring.flutter.theme.splash.background.image.location',
      'spring.flutter.theme.splash.logo.source',
      'spring.flutter.theme.themes.ocean.tokens.brand.hero.location',
      'spring.flutter.theme.themes.ocean.tokens.brand.hero.fallback',
    ]) {
      expect(severe, contains(missing), reason: missing);
    }
    expect(
      'The locations of the themes'.allMatches(severe),
      hasLength(1),
    );
  });

  test("a token with other keys than an image's is no image", () async {
    final severe = await _severe('''
spring.flutter.theme.tokens.brand.card:
  location: somewhere
  color: '#FFFFFF'
''');
    expect(severe, isNot(contains('The locations of the themes')));
  });

  test('a fallback is an asset path, without a prefix', () async {
    final severe = await _severe(
      'spring.flutter.theme.background.image:\n'
      '  location: https://cdn.example.com/bg.jpg\n'
      '  fallback: https://cdn.example.com/small.jpg\n',
    );
    expect(
      severe,
      contains(
        'image.fallback (lib/resources/application.yml): a fallback is the '
        'path of an asset, without a prefix',
      ),
    );
  });

  test(
    'http needs spring.remote.allow-insecure, in the same profile',
    () async {
      const image =
          'spring.flutter.theme.background.image.location: '
          'http://192.168.1.10/bg.jpg\n';
      final refused = await _severe(image);
      expect(
        refused,
        contains(
          'the connection to http://192.168.1.10/bg.jpg is not secure: use '
          'https, or set spring.remote.allow-insecure=true',
        ),
      );
      final allowed = await _severe(
        '${image}spring.remote.allow-insecure: true\n',
      );
      expect(allowed, isEmpty);
      final otherProfile = await _severe(
        image,
        files: {
          'lib/resources/application-lan.yml':
              'spring.remote.allow-insecure: true\n',
        },
      );
      expect(otherProfile, contains('is not secure'));
    },
  );

  test('a sha256 is 64 hexadecimal digits', () async {
    final severe = await _severe(
      'spring.flutter.theme.background.image:\n'
      '  location: https://cdn.example.com/bg.jpg\n'
      '  sha256: abc\n',
    );
    expect(
      severe,
      contains('image.sha256 (lib/resources/application.yml) is not a SHA-256'),
    );
  });

  test('a github: location without owner, repository and path fails', () async {
    final severe = await _severe(
      'spring.flutter.theme.themes.ocean.location: github:neon\n',
    );
    expect(severe, contains('github: takes owner/repository/path@ref'));
  });

  group('the file of a theme', () {
    test('a path without a prefix is a file of lib/resources/', () async {
      final missing = await _severe(
        'spring.flutter.theme.themes.ocean.location: themes/ocean.yml\n',
      );
      expect(
        missing,
        contains(
          'there is no file themes/ocean.yml in lib/resources/ of the app or '
          'of a package it depends on',
        ),
      );
      final found = await _severe(
        'spring.flutter.theme.themes.ocean.location: themes/ocean.yml\n',
        files: {'lib/resources/themes/ocean.yml': 'colors: {}\n'},
      );
      expect(found, isEmpty);
    });

    test('resources: of a package the app depends on is found', () async {
      final logs = <String>[];
      await testBuilder(
        FlutterKeysBuilder(packageDirectories: _packages(const {})),
        {
          'app|pubspec.yaml': _pubspec,
          'app|lib/resources/application.yml':
              'spring.flutter.theme.location: resources:themes/neon.yml\n',
          'neon|lib/resources/themes/neon.yml': 'colors: {}\n',
        },
        rootPackage: 'app',
        onLog: (record) {
          if (record.level.name == 'SEVERE') {
            logs.add(record.message);
          }
        },
      );
      expect(logs, isEmpty);
    });
  });

  test(
    'placeholders, references and own prefixes are left to the start',
    () async {
      final severe = await _severe(r'''
spring.flutter.theme:
  background:
    image: { location: '${BACKGROUND:assets/none.jpg}' }
  splash:
    background:
      image: { location: 'supabase-storage:themes/splash.jpg' }
  tokens:
    brand:
      hero: { location: '$tokens.brand.other' }
''');
      expect(severe, isNot(contains('The locations of the themes')));
    },
  );
}
