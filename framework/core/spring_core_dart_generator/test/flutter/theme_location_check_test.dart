// The locations the themes name, checked by the keys builder: an image is
// an asset that must exist and be declared in its package's pubspec.yaml
// (packages/<package>/... in that package's), a theme file is in
// lib/resources/, an address is secure unless allowed, a sha256 is 64
// hexadecimal digits; every problem in one report. What only the start, or
// the application of a library, knows is left to them.
import 'dart:isolate';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:package_config/package_config.dart';
import 'package:spring_core_dart_generator/src/flutter/flutter_keys_builder.dart';
import 'package:test/test.dart';

import '../support/package_directories.dart';

const _png = 'png';

// The pubspec.yaml of [name], which uses the Flutter starter and
// [dependencies] and declares [assets].
String _pubspec({
  String name = 'app',
  List<String> dependencies = const ['neon'],
  List<String> assets = const ['assets/images/'],
}) => [
  'name: $name',
  'dependencies:',
  for (final dependency in ['spring_boot_starter_flutter', ...dependencies])
    '  $dependency: any',
  'flutter:',
  '  assets:',
  for (final asset in assets) '    - $asset',
  '',
].join('\n');

typedef _Report = ({String errors, String warnings});

// What the keys builder reports about the package [root] with [files]: with
// the files of other packages the build sees ([seen], `package|path`), and
// those it finds on disk ([packages], by name).
Future<_Report> _reported(
  String root,
  Map<String, String> files, {
  Map<String, String> seen = const {},
  Map<String, Map<String, String>> packages = const {},
}) async {
  final errors = <String>[];
  final warnings = <String>[];
  await testBuilder(
    FlutterKeysBuilder(packageDirectories: packagesOnDisk(packages)),
    {
      for (final MapEntry(:key, :value) in files.entries) '$root|$key': value,
      ...seen,
    },
    rootPackage: root,
    generateFor: {'$root|\$package\$'},
    onLog: (record) {
      switch (record.level.name) {
        case 'SEVERE':
          errors.add(record.message);
        case 'WARNING':
          warnings.add(record.message);
      }
    },
  );
  return (errors: errors.join('\n'), warnings: warnings.join('\n'));
}

// The errors about the application with the configuration [yaml] and
// [files] beside it.
Future<String> _errors(
  String yaml, {
  Map<String, String> files = const {},
  Map<String, String> seen = const {},
  Map<String, Map<String, String>> packages = const {},
  String? pubspec,
}) async {
  final report = await _reported(
    'app',
    {
      'pubspec.yaml': pubspec ?? _pubspec(),
      'lib/resources/application.yml': yaml,
      ...files,
    },
    seen: seen,
    packages: packages,
  );
  return report.errors;
}

const _location = 'spring.flutter.theme.background.image.location';

const _insecure = 'spring.remote.allow-insecure: true\n';

void main() {
  group('an asset of the app', () {
    test('that is declared and there is a good image', () async {
      final errors = await _errors(
        '$_location: assets/images/bg.jpg\n',
        files: {'assets/images/bg.jpg': _png},
      );
      expect(errors, isEmpty);
    });

    test('that is missing fails, by the property and its file', () async {
      final errors = await _errors(
        '$_location: assets/image/bg.jpg\n',
        files: {'assets/images/bg.jpg': _png},
      );
      expect(
        errors,
        allOf(
          contains('The locations of the themes cannot be read'),
          contains(
            '$_location (lib/resources/application.yml): there is no file '
            'assets/image/bg.jpg in the package app',
          ),
        ),
      );
    });

    test('that is undeclared fails with the pubspec lines to add', () async {
      final errors = await _errors(
        '$_location: assets/bg.jpg\n',
        files: {'assets/bg.jpg': _png},
      );
      expect(
        errors,
        allOf(
          contains('assets/bg.jpg is not declared in pubspec.yaml'),
          contains('flutter:\n  assets:\n    - assets/'),
        ),
      );
    });

    test('has no prefix packages/<app>/', () async {
      final errors = await _errors(
        '$_location: packages/app/assets/images/bg.png\n',
        files: {'assets/images/bg.png': _png},
      );
      expect(
        errors,
        contains(
          "an application's own asset has no prefix: assets/images/bg.png",
        ),
      );
    });

    test('is found by its exact letter case on every disk', () async {
      final errors = await _errors(
        '$_location: assets/images/Bg.png\n',
        files: {'assets/images/bg.png': _png},
        packages: {
          'app': {'assets/images/bg.png': _png},
        },
      );
      expect(errors, contains('there is no file assets/images/Bg.png'));
    });

    test('an entry of the pubspec is a URI, as Flutter reads it', () async {
      for (final (entry, file) in [
        ('assets/art/my%20bg.png', 'assets/art/my bg.png'),
        ('assets/my%20art/', 'assets/my art/bg.png'),
        ('assets/./art/', 'assets/art/bg.png'),
      ]) {
        final errors = await _errors(
          '$_location: $file\n',
          pubspec: _pubspec(assets: [entry]),
          files: {file: _png},
        );
        expect(errors, isEmpty, reason: entry);
      }
    });

    test('of a deferred component is declared', () async {
      final errors = await _errors(
        '$_location: assets/deferred/bg.png\n',
        pubspec: '''
name: app
dependencies:
  spring_boot_starter_flutter: any
flutter:
  deferred-components:
    - name: art
      libraries: []
      assets:
        - assets/deferred/
''',
        files: {'assets/deferred/bg.png': _png},
      );
      expect(errors, isEmpty);
    });

    test('a variant is declared with its image, and an image may have only '
        'variants', () async {
      final variant = await _errors(
        '$_location: assets/images/3.0x/bg.png\n',
        files: {
          'assets/images/bg.png': _png,
          'assets/images/3.0x/bg.png': _png,
        },
      );
      expect(variant, isEmpty);
      const variants = {
        'assets/art/2.0x/bg.png': _png,
        'assets/art/3.0x/bg.png': _png,
      };
      final byFile = await _errors(
        '$_location: assets/art/bg.png\n',
        pubspec: _pubspec(assets: ['assets/art/bg.png']),
        files: variants,
      );
      expect(byFile, isEmpty);
      // The folder's entry takes the files in it only: there is none.
      final byFolder = await _errors(
        '$_location: assets/art/bg.png\n',
        pubspec: _pubspec(assets: ['assets/art/']),
        files: variants,
      );
      expect(byFolder, contains('there is no file assets/art/bg.png'));
    });

    test('without a path fails', () async {
      for (final location in ['asset:', 'asset:/', '/']) {
        final errors = await _errors(
          "$_location: '$location'\n",
          pubspec: _pubspec(assets: ['assets/']),
        );
        expect(
          errors,
          contains('the key of an asset is empty'),
          reason: location,
        );
      }
    });

    test('beside the package is not judged', () async {
      final errors = await _errors(
        '$_location: ../shared/logo.png\n',
        pubspec: _pubspec(assets: ['../shared/logo.png']),
      );
      expect(errors, isEmpty);
    });

    test('that a build hook may make is a warning', () async {
      final report = await _reported(
        'app',
        {
          'pubspec.yaml': _pubspec(assets: ['generated/']),
          'lib/resources/application.yml': '$_location: generated/bg.png\n',
        },
        packages: {
          'app': {'hook/build.dart': 'void main(List<String> args) {}\n'},
        },
      );
      expect(report.errors, isEmpty);
      expect(report.warnings, contains('there is no file generated/bg.png'));
    });

    test('may have a percent sign in its name, in a folder the build does '
        'not watch', () async {
      for (final name in ['Frame%201.png', 'a%2Fb.png']) {
        final errors = await _errors(
          '$_location: "images/$name"\n',
          pubspec: _pubspec(assets: ['images/']),
          packages: {
            'app': {'images/$name': _png},
          },
        );
        expect(errors, isEmpty, reason: name);
      }
    });

    test('in a folder the build does not watch says how to go on', () async {
      final elsewhere = await _errors(
        '$_location: images/bg.jpg\n',
        pubspec: _pubspec(assets: ['images/']),
      );
      expect(
        elsewhere,
        allOf(
          contains('there is no file images/bg.jpg'),
          contains('dart run build_runner clean'),
        ),
      );
      final watched = await _errors('$_location: assets/images/bg.jpg\n');
      expect(watched, isNot(contains('build_runner clean')));
    });
  });

  group("another package's asset", () {
    const neon = {
      'pubspec.yaml': 'name: neon\nflutter:\n  assets:\n    - assets/images/\n',
      'assets/images/bg.jpg': _png,
      'assets/fonts/a.ttf': 'ttf',
    };

    test('is found in its directory and declared in its pubspec', () async {
      final errors = await _errors(
        'spring.flutter.theme.background.image:\n'
        '  location: asset:packages/neon/assets/images/bg.jpg\n'
        '  fallback: packages/neon/assets/images/bg.jpg\n',
        packages: {'neon': neon},
      );
      expect(errors, isEmpty);
    });

    test('with a typo, or not declared there, fails', () async {
      final errors = await _errors(
        '$_location: packages/neon/assets/image/bg.jpg\n'
        'spring.flutter.theme.splash.logo.source: '
        'packages/neon/assets/fonts/a.ttf\n',
        packages: {'neon': neon},
      );
      expect(
        errors,
        allOf(
          contains('there is no file assets/image/bg.jpg in the package neon'),
          contains(
            'assets/fonts/a.ttf is not declared in the pubspec.yaml of neon',
          ),
        ),
      );
    });

    test('of a package the app does not have fails', () async {
      final errors = await _errors(
        '$_location: packages/noen/assets/images/bg.jpg\n',
        packages: {'neon': neon},
      );
      expect(errors, contains('there is no package noen'));
    });

    test('of a package the app does not depend on fails', () async {
      for (final section in ['', 'dev_dependencies:\n  neon: any\n']) {
        final errors = await _errors(
          '$_location: packages/neon/assets/images/bg.jpg\n',
          pubspec: '${_pubspec(dependencies: const [])}$section',
          packages: {'neon': neon},
        );
        expect(
          errors,
          contains('the app does not depend on the package neon'),
          reason: section,
        );
      }
    });

    test('a file of its lib/ is one with an entry of a pubspec', () async {
      const fancy = {
        'pubspec.yaml': 'name: fancy\n',
        'lib/art/bg.png': _png,
      };
      const key = 'packages/fancy/art/bg.png';
      final undeclared = await _errors(
        '$_location: $key\n',
        pubspec: _pubspec(dependencies: ['fancy']),
        packages: {'fancy': fancy},
      );
      expect(undeclared, contains('is an asset with the entry `- $key`'));
      final ofTheApp = await _errors(
        '$_location: $key\n',
        pubspec: _pubspec(dependencies: ['fancy'], assets: [key]),
        packages: {'fancy': fancy},
      );
      expect(ofTheApp, isEmpty);
      final ofThePackage = await _errors(
        '$_location: $key\n',
        pubspec: _pubspec(dependencies: ['fancy']),
        packages: {
          'fancy': {
            ...fancy,
            'pubspec.yaml':
                'name: fancy\nflutter:\n  assets:\n    - packages/fancy/art/\n',
          },
        },
      );
      expect(ofThePackage, isEmpty);
    });

    test('an image of its lib/ may have only variants, when an entry names '
        'the image itself', () async {
      const key = 'packages/fancy/art/bg.png';
      const fancy = {
        'pubspec.yaml': 'name: fancy\n',
        'lib/art/2.0x/bg.png': _png,
      };
      for (final (entry, builds) in [
        (key, true),
        ('packages/fancy/art/', false),
      ]) {
        final errors = await _errors(
          '$_location: $key\n',
          pubspec: _pubspec(dependencies: ['fancy'], assets: [entry]),
          packages: {'fancy': fancy},
        );
        expect(
          errors,
          builds ? isEmpty : contains('there is no file art/bg.png'),
          reason: entry,
        );
      }
    });

    test('whose name no package can have is reported with the other '
        'problems', () async {
      final errors = await _errors(
        'spring.flutter.theme:\n'
        '  background.image.location: "packages/neon ui/assets/"\n'
        '  splash.logo.source: assets/images/none.png\n',
      );
      expect(
        errors,
        allOf(
          contains('background.image.location'),
          contains('there is no package neon ui'),
          contains('there is no file assets/images/none.png'),
        ),
      );
    });

    test('an entry packages/... of the app is a file beside its pubspec, or '
        'of its lib/', () async {
      for (final (key, file) in [
        ('packages/local_art/bg.png', 'packages/local_art/bg.png'),
        ('packages/app/backgrounds/own.png', 'lib/backgrounds/own.png'),
      ]) {
        final errors = await _errors(
          '$_location: $key\n',
          pubspec: _pubspec(assets: [key]),
          packages: {
            'app': {file: _png},
          },
        );
        expect(errors, isEmpty, reason: key);
      }
    });
  });

  test('every image of a theme is checked, all in one report', () async {
    final errors = await _errors('''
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
      expect(errors, contains(missing), reason: missing);
    }
    expect('The locations of the themes'.allMatches(errors), hasLength(1));
  });

  test("a token with other keys than an image's is no image, whichever "
      'theme has them', () async {
    final errors = await _errors('''
spring.flutter.theme:
  tokens:
    brand.card: { location: somewhere, color: '#FFFFFF' }
    contact.office.location: Berlin
    shop.badge: { label: Sale, location: top-right }
    shop.corner: { location: top-right, offset: [4, 8] }
    contact.shop: { location: Berlin, hours: { open: 9, close: 18 } }
  themes:
    light.tokens.contact.office.phone: '030 1'
    dark.tokens:
      contact.office.phone: '030 2'
      shop.badge.location: top-left
''');
    expect(errors, isNot(contains('The locations of the themes')));
  });

  test('a fallback is an asset path, without a prefix', () async {
    final errors = await _errors(
      'spring.flutter.theme.background.image:\n'
      '  location: https://cdn.example.com/bg.jpg\n'
      '  fallback: https://ada:s3cret@cdn.example.com/small.jpg?token=t0ken\n',
    );
    expect(
      errors,
      contains(
        'image.fallback (lib/resources/application.yml): a fallback is the '
        'path of an asset, without a prefix '
        '(https://ada:******@cdn.example.com/small.jpg?token=******)',
      ),
    );
  });

  group('an address without TLS', () {
    const image = '$_location: http://192.168.1.10/bg.jpg\n';

    test('needs spring.remote.allow-insecure', () async {
      final errors = await _errors(image);
      expect(
        errors,
        contains(
          'the connection to http://192.168.1.10/bg.jpg is not secure: use '
          'https, or set spring.remote.allow-insecure=true',
        ),
      );
    });

    test('is allowed by any value the start may read as true', () async {
      for (final value in ['true', 'yes', '"1"', r'${LAN:false}']) {
        final errors = await _errors(
          '${image}spring.remote.allow-insecure: $value\n',
        );
        expect(errors, isEmpty, reason: value);
      }
    });

    test('is allowed by any file read with its own', () async {
      final otherProfile = await _errors(
        'app.title: shop\n',
        files: {
          'lib/resources/application-android.yml': image,
          'lib/resources/application-debug.yml': _insecure,
        },
      );
      expect(otherProfile, isEmpty, reason: 'the platform and the mode');
      final imported = await _errors(
        'app.title: shop\n',
        files: {
          'lib/resources/application-debug.yml':
              'spring.config.import: resources:themes/lan.yml\n$_insecure',
          'lib/resources/themes/lan.yml': image,
        },
      );
      expect(imported, isEmpty, reason: 'a file the profile imports');
      final document = await _errors(
        'app.title: shop\n'
        '---\n'
        'spring.config.activate.on-profile: debug\n'
        '$image',
        files: {'lib/resources/application-debug.yml': _insecure},
      );
      expect(document, isEmpty, reason: 'a document of the same profile');
      final variant = await _errors(
        'spring.config.import: [remote.yml, theme.yml]\n',
        files: {
          'lib/resources/theme.yml': image,
          'lib/resources/remote.yml': 'app.title: shop\n',
          'lib/resources/remote-debug.yml': _insecure,
        },
      );
      expect(variant, isEmpty, reason: 'the variant of an imported file');
    });

    test('is not allowed by a file nothing reads', () async {
      final errors = await _errors(
        image,
        files: {'lib/resources/samples/lan.yml': _insecure},
      );
      expect(errors, contains('is not secure'));
    });
  });

  test('a sha256 is 64 hexadecimal digits', () async {
    final errors = await _errors(
      'spring.flutter.theme.background.image:\n'
      '  location: https://cdn.example.com/bg.jpg\n'
      '  sha256: abc\n',
    );
    expect(
      errors,
      contains(
        'image.sha256 (lib/resources/application.yml): not a SHA-256 in '
        'hexadecimal',
      ),
    );
  });

  test('a github: location without owner, repository and path fails', () async {
    final errors = await _errors(
      'spring.flutter.theme.themes.ocean.location: github:neon\n',
    );
    expect(errors, contains('github: takes owner/repository/path@ref'));
  });

  group('the file of a theme', () {
    const ocean = 'spring.flutter.theme.themes.ocean.location: ';

    test('without a prefix is a file of lib/resources/', () async {
      final missing = await _errors('${ocean}themes/ocean.yml\n');
      expect(
        missing,
        contains(
          'there is no file themes/ocean.yml in lib/resources/ of the app or '
          'of a package it depends on',
        ),
      );
      final found = await _errors(
        '${ocean}themes/ocean.yml\n',
        files: {'lib/resources/themes/ocean.yml': 'colors: {}\n'},
      );
      expect(found, isEmpty);
    });

    test(
      'of a package the app depends on, directly or not, is found',
      () async {
        for (final brand in [
          {'neon|pubspec.yaml': 'name: neon\n'},
          {
            'brand|pubspec.yaml': 'name: brand\ndependencies:\n  neon: any\n',
            'neon|pubspec.yaml': 'name: neon\n',
          },
        ]) {
          final errors = await _errors(
            'spring.flutter.theme.location: resources:themes/neon.yml\n',
            pubspec: _pubspec(
              dependencies: [brand.keys.first.split('|').first],
            ),
            seen: {
              ...brand,
              'spring_boot_starter_flutter|pubspec.yaml':
                  'name: spring_boot_starter_flutter\n',
              'neon|lib/resources/themes/neon.yml': 'colors: {}\n',
            },
          );
          expect(errors, isEmpty, reason: brand.keys.first);
        }
      },
    );

    test('that the build does not see is found on disk', () async {
      final errors = await _errors(
        '${ocean}themes/ocean.yml\n',
        packages: {
          'app': {'lib/resources/themes/ocean.yml': 'colors: {}\n'},
        },
      );
      expect(errors, isEmpty);
    });

    test('may be an asset, checked as one', () async {
      final errors = await _errors(
        'spring.flutter.theme.themes:\n'
        '  ocean.location: asset:assets/images/ocean.yml\n'
        '  night.location: asset:assets/images/night.yml\n',
        files: {'assets/images/ocean.yml': 'colors: {}\n'},
      );
      expect(
        errors,
        allOf(
          contains(
            'themes.night.location (lib/resources/application.yml): there is '
            'no file assets/images/night.yml',
          ),
          isNot(contains('ocean')),
        ),
      );
    });

    test(
      'has its images checked, whichever way its keys are written',
      () async {
        for (final text in [
          'background:\n  image: { location: assets/images/none.png }\n',
          '$_location: assets/images/none.png\n',
          'themes.ocean.background.image.location: assets/images/none.png\n',
        ]) {
          final errors = await _errors(
            '${ocean}themes/file.yml\n',
            files: {'lib/resources/themes/file.yml': text},
          );
          expect(
            errors,
            allOf(
              contains('(lib/resources/themes/file.yml)'),
              contains('there is no file assets/images/none.png'),
            ),
            reason: text,
          );
        }
      },
    );

    test(
      'with several themes gives the one of its name, else the first by the '
      'name as written',
      () async {
        const file = '''
themes:
  night.background.image.location: assets/images/night.png
  Ocean.background.image.location: assets/images/ocean.png
''';
        for (final (name, read, left) in [
          ('night', 'night.png', 'ocean.png'),
          ('ocean', 'ocean.png', 'night.png'),
          ('desert', 'ocean.png', 'night.png'),
        ]) {
          final errors = await _errors(
            'spring.flutter.theme.themes.$name.location: themes/file.yml\n',
            files: {'lib/resources/themes/file.yml': file},
          );
          expect(
            errors,
            allOf(contains(read), isNot(contains(left))),
            reason: name,
          );
        }
      },
    );
  });

  group('a value of the shared theme file', () {
    // The file of the package neon names an image neon's application has.
    Future<String> checked(String yaml, {Map<String, String> own = const {}}) =>
        _errors(
          yaml,
          files: {'assets/images/mine.png': _png, ...own},
          seen: {
            'neon|pubspec.yaml': 'name: neon\n',
            'neon|lib/resources/themes/neon.yml':
                'splash.logo.source: assets/logo.png\n'
                'tokens.art.hero-image.location: assets/hero.png\n',
          },
          packages: {
            'neon': {'pubspec.yaml': 'name: neon\n'},
          },
        );
    const shared = 'spring.flutter.theme.location: resources:themes/neon.yml\n';
    const logo = 'spring.flutter.theme.splash.logo.source: ';
    const hero = 'spring.flutter.theme.tokens.art.heroImage.location: ';
    const mine = 'assets/images/mine.png\n';

    test('is not checked where the application gives its own', () async {
      final errors = await checked('$shared$logo$mine$hero$mine');
      expect(errors, isEmpty);
    });

    test('is checked where nothing lies over it', () async {
      final errors = await checked('$shared$logo$mine');
      expect(
        errors,
        allOf(contains('assets/hero.png'), isNot(contains('assets/logo.png'))),
      );
    });

    test('is checked where only a profile or one theme gives its '
        'own', () async {
      final ofAProfile = await checked(
        '$shared$hero$mine',
        own: {'lib/resources/application-prod.yml': '$logo$mine'},
      );
      expect(ofAProfile, contains('there is no file assets/logo.png'));
      final ofATheme = await checked(
        '$shared$hero$mine'
        'spring.flutter.theme.themes.dark.splash.logo.source: $mine',
      );
      expect(ofATheme, contains('there is no file assets/logo.png'));
    });

    test('is not checked where a later document replaces it in every '
        'start', () async {
      final replaced = await _errors(
        'spring.config.import: resources:themes/base.yml\n---\n$logo$mine',
        files: {
          'assets/images/mine.png': _png,
          'lib/resources/themes/base.yml': '${logo}assets/logo.png\n',
        },
      );
      expect(replaced, isEmpty);
      final ofSomeStarts = await _errors(
        'app.title: neon\n---\n'
        'spring.config.activate.on-profile: web & debug\n'
        '${logo}assets/none.png\n',
      );
      expect(ofSomeStarts, contains('there is no file assets/none.png'));
    });
  });

  test('a theme file may be one the code of an auto-configuration '
      'embeds', () async {
    final readerWriter = TestReaderWriter(
      rootPackage: 'app',
      flattenOutput: true,
    );
    await readerWriter.testing.loadIsolateSources();
    final uri = await Isolate.packageConfig;
    final workspace = await loadPackageConfigUri(uri!);
    for (final (path, builds) in [
      ('themes/neon.yml', true),
      ('themes/none.yml', false),
    ]) {
      final errors = <String>[];
      await testBuilder(
        FlutterKeysBuilder(
          packageDirectories: packagesOnDisk({
            'neon': {'pubspec.yaml': 'name: neon\n'},
          }),
        ),
        {
          'app|pubspec.yaml': _pubspec(),
          'app|lib/main.dart': '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

@SpringBootApplication()
void main() {}
''',
          'app|lib/resources/application.yml':
              'spring.flutter.theme.location: resources:$path\n',
          'neon|pubspec.yaml': 'name: neon\n',
          'neon|lib/spring_auto_configuration.dart': """
import 'package:spring_boot_dart/spring_boot_dart.dart';

@AutoConfigurationModule()
final BeanModule neonAutoConfiguration = BeanModule(
  'neonAutoConfiguration',
  const [],
  resources: const {
    'themes/neon.yml': EmbeddedResource.text('background.color: "#000000"'),
  },
);
""",
        },
        rootPackage: 'app',
        readerWriter: readerWriter,
        flattenOutput: true,
        generateFor: {r'app|$package$'},
        packageConfig: PackageConfig([
          ...workspace.packages,
          Package('app', Uri.parse('file:///app/')),
          Package('neon', Uri.parse('file:///neon/')),
        ]),
        onLog: (record) {
          if (record.level.name == 'SEVERE') {
            errors.add(record.message);
          }
        },
      );
      expect(
        errors.join('\n'),
        builds ? isEmpty : contains('there is no file themes/none.yml'),
        reason: path,
      );
    }
  });

  test('the variant of an imported file is read for its profile', () async {
    final errors = await _errors(
      'spring.config.import: theme.yml\n',
      files: {
        'lib/resources/theme.yml': 'app.title: shop\n',
        'lib/resources/theme-debug.yml': '$_location: assets/images/none.jpg\n',
      },
    );
    expect(
      errors,
      contains(
        '$_location (lib/resources/theme-debug.yml): there is no file '
        'assets/images/none.jpg',
      ),
    );
  });

  test("a package's file beside the imported one is checked when the "
      'configuration knows its profile', () async {
    const neon = {
      'pubspec.yaml': 'name: neon\n',
      'lib/resources/themes/neon.yml': 'app.title: shop\n',
      'lib/resources/themes/neon-light.yml':
          '$_location: packages/neon/assets/none.jpg\n',
    };
    for (final known in [false, true]) {
      final errors = await _errors(
        'spring.config.import: resources:themes/neon.yml\n',
        files: {if (known) 'lib/resources/application-light.yml': ''},
        seen: {
          for (final MapEntry(:key, :value) in neon.entries) 'neon|$key': value,
        },
        packages: {'neon': neon},
      );
      expect(
        errors,
        known
            ? contains('$_location (lib/resources/themes/neon-light.yml)')
            : isEmpty,
      );
    }
  });

  test('a file nothing reads is no configuration of the app', () async {
    final errors = await _errors(
      'app.title: shop\n',
      files: {
        'lib/resources/samples/theme.yml':
            '$_location: assets/your-picture.jpg\n',
      },
    );
    expect(errors, isEmpty);
  });

  test('a placeholder and an own prefix are left to the start', () async {
    final errors = await _errors(r'''
spring.flutter.theme:
  background:
    image: { location: '${BACKGROUND:assets/none.jpg}' }
  splash:
    background:
      image: { location: 'supabase-storage:themes/splash.jpg' }
''');
    expect(errors, isNot(contains('The locations of the themes')));
  });

  test('a reference is no location: the start never resolves it', () async {
    final errors = await _errors(
      r'''
spring.flutter.theme:
  background.image.location: $art.hero
  tokens.art.hero: assets/images/bg.png
''',
      files: {'assets/images/bg.png': _png},
    );
    expect(errors, contains(r'there is no file $art.hero'));
  });

  group('a library', () {
    // What the keys builder reports about the library `brand` whose theme
    // has the [location] as its background.
    Future<_Report> brand(
      String location, {
      Map<String, String> files = const {},
    }) => _reported('brand', {
      'pubspec.yaml': _pubspec(name: 'brand', dependencies: const []),
      'lib/spring_auto_configuration.dart': r'''
@AutoConfigurationModule()
@ComponentScan()
final BeanModule brandAutoConfiguration = $brandAutoConfiguration;
''',
      'lib/resources/themes/brand.yml': '$_location: $location\n',
      ...files,
    });

    test('may name what only its application has', () async {
      for (final location in [
        'assets/images/logo.png',
        'asset:assets/images/logo.png',
        'packages/other/assets/logo.png',
        'http://themes.lan/logo.png',
      ]) {
        final report = await brand(location);
        expect(report.errors, isEmpty, reason: location);
        expect(report.warnings, isEmpty, reason: location);
      }
    });

    test('has its own assets checked', () async {
      final report = await brand('packages/brand/assets/images/none.jpg');
      expect(
        report.errors,
        contains(
          'there is no file assets/images/none.jpg in the package brand',
        ),
      );
    });

    test('is one all the same when a package it depends on brings an '
        'application file', () async {
      for (final brings in [false, true]) {
        final report = await _reported(
          'brand',
          {
            'pubspec.yaml': _pubspec(
              name: 'brand',
              dependencies: const ['base'],
            ),
            'lib/brand.dart': r'''
@ComponentScan()
final BeanModule brandBeans = $brandBeans;
''',
            'lib/resources/themes/brand.yml':
                '$_location: packages/brand/assets/images/none.jpg\n',
          },
          seen: {
            'base|pubspec.yaml': 'name: base\n',
            'base|lib/spring_auto_configuration.dart': '',
            if (brings) 'base|lib/resources/application.yml': 'app.a: 1\n',
          },
        );
        expect(
          report.errors,
          contains(
            'there is no file assets/images/none.jpg in the package brand',
          ),
          reason: 'brings one: $brings',
        );
      }
    });

    test('is warned that its own asset needs the prefix', () async {
      final report = await brand(
        'assets/images/bg.jpg',
        files: {'assets/images/bg.jpg': _png},
      );
      expect(report.errors, isEmpty);
      expect(
        report.warnings,
        contains('packages/brand/assets/images/bg.jpg'),
      );
    });
  });

  test('an asset added after the build reported it builds', () async {
    final directories = packagesOnDisk({
      'app': {'pubspec.yaml': 'name: app\n'},
    });
    final readerWriter = TestReaderWriter(rootPackage: 'app');
    Future<bool> build(Map<String, String> assets) async {
      final result = await testBuilder(
        FlutterKeysBuilder(packageDirectories: directories),
        {
          'app|pubspec.yaml': _pubspec(dependencies: const []),
          'app|lib/resources/application.yml':
              '$_location: assets/images/bg.jpg\n',
          ...assets,
        },
        rootPackage: 'app',
        readerWriter: readerWriter,
        onLog: (_) {},
      );
      return result.succeeded;
    }

    final before = await build(const {});
    expect(before, isFalse);
    final after = await build(const {'app|assets/images/bg.jpg': _png});
    expect(after, isTrue);
    expect(directories.file(AssetId('app', 'pubspec.yaml')), isNotNull);
  });
}
