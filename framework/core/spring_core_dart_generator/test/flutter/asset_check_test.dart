// `@Value('asset:...')` (spring_boot_starter_flutter's assets): the build
// fails when the asset is missing or not declared under `flutter: assets:`
// in pubspec.yaml, with the line to add, instead of the app failing when it
// reads the asset.
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/package_directories.dart';

const _scan = r'''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:pkg/spring_gen/src/beans.spring.dart';

@ComponentScan()
final BeanModule pkgBeans = $pkgBeans;
''';

const _assets = '''
import 'package:spring_core_dart/spring_core_dart.dart';

@Component()
class AppAssets {
  AppAssets(@Value('asset:assets/images/logo.png') this.logo);
  final Resource logo;
}
''';

const _pubspec = '''
name: pkg
flutter:
  assets:
    - assets/images/
''';

const _main = '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
''';

// A pubspec declaring an asset as a `path:` entry with flavors.
const _pathEntryPubspec =
    'name: pkg\nflutter:\n  assets:\n    - path: assets/images/\n'
    '      flavors: [prod]\n';

// [pubspec] with spring_boot_starter_flutter among the dependencies (the
// starter of `asset:`, whose part of the build checks the assets) and the
// package `icons`.
String _flutterApp(String pubspec) => pubspec.replaceFirst(
  'name: pkg\n',
  'name: pkg\ndependencies:\n  spring_boot_starter_flutter: any\n'
      '  icons: any\n',
);

// Builds an application, or a [library] of modules, with [files] and the
// class [app].
Future<TestBuilderResult> _build(
  Map<String, String> files, {
  String app = _assets,
  bool library = false,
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
      if (!library) 'pkg|lib/main.dart': _main,
      'pkg|lib/src/beans.dart': _scan,
      'pkg|lib/src/app.dart': app,
      for (final MapEntry(:key, :value) in files.entries)
        'pkg|$key': key == 'pubspec.yaml' ? _flutterApp(value) : value,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
  );
}

Future<String> _errors(
  Map<String, String> files, {
  String app = _assets,
  bool library = false,
  PackageDirectories? packageDirectories,
}) async {
  final result = await _build(
    files,
    app: app,
    library: library,
    packageDirectories: packageDirectories,
  );
  expect(result.succeeded, isFalse);
  return result.errors.join('\n');
}

void main() {
  test('a declared asset that exists builds', () async {
    final result = await _build({
      'pubspec.yaml': _pubspec,
      'assets/images/logo.png': 'png',
    });
    expect(result.errors, isEmpty);
  });

  test('a file entry and a path: entry declare it too', () async {
    for (final pubspec in [
      'name: pkg\nflutter:\n  assets:\n    - assets/images/logo.png\n',
      _pathEntryPubspec,
    ]) {
      final result = await _build({
        'pubspec.yaml': pubspec,
        'assets/images/logo.png': 'png',
      });
      expect(result.errors, isEmpty, reason: pubspec);
    }
  });

  test('an undeclared asset fails with the pubspec lines to add', () async {
    final errors = await _errors({
      'pubspec.yaml': 'name: pkg\nflutter:\n  assets:\n    - assets/texts/\n',
      'assets/images/logo.png': 'png',
    });
    expect(
      errors,
      allOf(
        contains("@Value('asset:assets/images/logo.png') in "),
        contains('assets/images/logo.png is not declared in pubspec.yaml'),
        contains('flutter:\n  assets:\n    - assets/images/'),
      ),
    );
  });

  test('a directory entry does not declare its subdirectories', () async {
    final errors = await _errors({
      'pubspec.yaml': 'name: pkg\nflutter:\n  assets:\n    - assets/\n',
      'assets/images/logo.png': 'png',
    });
    expect(errors, contains('    - assets/images/'));
  });

  test('a missing file fails', () async {
    final errors = await _errors({'pubspec.yaml': _pubspec});
    expect(
      errors,
      contains('there is no file assets/images/logo.png in the package pkg'),
    );
  });

  test('every problem in one build', () async {
    final errors = await _errors(
      {'pubspec.yaml': 'name: pkg\n', 'assets/a.txt': 'a'},
      app: '''
import 'package:spring_core_dart/spring_core_dart.dart';

@Component()
class Texts {
  Texts(
    @Value('asset:/assets/a.txt') this.a,
    @Value('asset:assets/b.txt') this.b,
  );
  final Resource a;
  final Resource b;
}
''',
    );
    expect(errors, contains('assets/a.txt is not declared'));
    expect(errors, contains('there is no file assets/b.txt'));
  });

  test('placeholders and SpEL are not checked', () async {
    final result = await _build(
      {'pubspec.yaml': 'name: pkg\n'},
      app: r'''
import 'package:spring_core_dart/spring_core_dart.dart';

@Component()
class Sounds {
  Sounds(
    @Value(r'asset:${sound.file:assets/tap.mp3}') this.tap,
    @Value("asset:#{'assets/' + 'tap.mp3'}") this.spoken,
  );
  final Resource tap;
  final Resource spoken;
}
''',
    );
    expect(result.errors, isEmpty);
  });

  test('a shader, a font and a file Flutter adds are assets', () async {
    final result = await _build(
      {
        'pubspec.yaml': '''
name: pkg
flutter:
  shaders:
    - shaders/ink.frag
  fonts:
    - family: Own
      fonts:
        - asset: fonts/Own.ttf
''',
        'shaders/ink.frag': 'void main() {}',
        'fonts/Own.ttf': 'ttf',
      },
      app: '''
import 'package:spring_core_dart/spring_core_dart.dart';

@Component()
class Files {
  Files(
    @Value('asset:shaders/ink.frag') this.shader,
    @Value('asset:fonts/Own.ttf') this.font,
    @Value('asset:FontManifest.json') this.fonts,
  );
  final Resource shader;
  final Resource font;
  final Resource fonts;
}
''',
    );
    expect(result.errors, isEmpty);
  });

  group('the prefix packages/<package>/', () {
    final prefixed = _assets.replaceFirst('asset:', 'asset:packages/pkg/');
    const files = {'pubspec.yaml': _pubspec, 'assets/images/logo.png': 'png'};

    test("is wrong for an app's own asset", () async {
      final errors = await _errors(files, app: prefixed);
      expect(
        errors,
        contains(
          "an application's own asset has no prefix: assets/images/logo.png",
        ),
      );
    });

    test('is the only key a library has for its own', () async {
      final result = await _build(files, app: prefixed, library: true);
      expect(result.errors, isEmpty);
      final missing = await _errors(
        files,
        app: prefixed.replaceFirst('logo.png', 'none.png'),
        library: true,
      );
      expect(missing, contains('there is no file assets/images/none.png'));
    });

    test("is one of two that a package's tests have for its own", () async {
      for (final asset in [prefixed, _assets]) {
        final result = await _build({
          ...files,
          'test/app/main.dart': _main,
          'test/app/images.dart': asset,
        }, app: '');
        expect(result.errors, isEmpty);
      }
    });
  });

  test('the root of the assets, for createRelative, builds', () async {
    for (final root in ['asset:', 'asset:/']) {
      final result = await _build({
        'pubspec.yaml': _pubspec,
      }, app: _assets.replaceFirst('asset:assets/images/logo.png', root));
      expect(result.errors, isEmpty, reason: root);
    }
  });

  test('a variant without its image is no asset', () async {
    final variant = _assets.replaceFirst('logo.png', '3.0x/logo.png');
    const files = {
      'pubspec.yaml': _pubspec,
      'assets/images/3.0x/logo.png': 'png',
    };
    final errors = await _errors(files, app: variant);
    expect(
      errors,
      contains(
        'assets/images/3.0x/logo.png is a variant of '
        'assets/images/logo.png, which is not there',
      ),
    );
    final result = await _build({
      ...files,
      'assets/images/logo.png': 'png',
    }, app: variant);
    expect(result.errors, isEmpty);
  });

  test('a pubspec.yaml the build does not watch says how to go on', () async {
    const undeclared = 'name: pkg\nflutter:\n  assets:\n    - assets/texts/\n';
    final watched = await _errors({
      'pubspec.yaml': undeclared,
      'assets/images/logo.png': 'png',
    });
    expect(
      watched,
      allOf(
        contains('is not declared in pubspec.yaml'),
        isNot(contains('build_runner clean')),
      ),
    );
    final unwatched = await _errors(
      {'assets/images/logo.png': 'png'},
      packageDirectories: packagesOnDisk({
        'pkg': {'pubspec.yaml': undeclared, 'assets/images/logo.png': 'png'},
      }),
    );
    expect(
      unwatched,
      allOf(
        contains('is not declared in pubspec.yaml'),
        contains('dart run build_runner clean'),
      ),
    );
  });

  group("another package's asset", () {
    const star = '''
import 'package:spring_core_dart/spring_core_dart.dart';

@Component()
class Icons {
  Icons(@Value('asset:packages/icons/assets/star.png') this.star);
  final Resource star;
}
''';

    // The package `icons` with [files], on disk.
    PackageDirectories icons(Map<String, String> files) =>
        packagesOnDisk({'icons': files});

    test('declared in its own pubspec builds', () async {
      final result = await _build(
        {'pubspec.yaml': 'name: pkg\n'},
        app: star,
        packageDirectories: icons({
          'pubspec.yaml': 'name: icons\nflutter:\n  assets:\n    - assets/\n',
          'assets/star.png': 'png',
        }),
      );
      expect(result.errors, isEmpty);
    });

    test('missing from it, or undeclared there, fails', () async {
      final missing = await _build(
        {'pubspec.yaml': 'name: pkg\n'},
        app: star,
        packageDirectories: icons({
          'pubspec.yaml': 'name: icons\nflutter:\n  assets:\n    - assets/\n',
        }),
      );
      expect(
        missing.errors.join('\n'),
        contains('there is no file assets/star.png in the package icons'),
      );
      final undeclared = await _build(
        {'pubspec.yaml': 'name: pkg\n'},
        app: star,
        packageDirectories: icons({
          'pubspec.yaml': 'name: icons\n',
          'assets/star.png': 'png',
        }),
      );
      expect(
        undeclared.errors.join('\n'),
        contains(
          'assets/star.png is not declared in the pubspec.yaml of icons',
        ),
      );
    });

    test('a font its pubspec declares under fonts: builds', () async {
      final result = await _build(
        {'pubspec.yaml': 'name: pkg\n'},
        app: star.replaceFirst('assets/star.png', 'fonts/star.ttf'),
        packageDirectories: icons({
          'pubspec.yaml': '''
name: icons
flutter:
  fonts:
    - family: Star
      fonts:
        - asset: fonts/star.ttf
''',
          'fonts/star.ttf': 'ttf',
        }),
      );
      expect(result.errors, isEmpty);
    });

    test('a declared folder, for createRelative, builds', () async {
      final result = await _build(
        {'pubspec.yaml': 'name: pkg\n'},
        app: star.replaceFirst('assets/star.png', 'assets/'),
        packageDirectories: icons({
          'pubspec.yaml': 'name: icons\nflutter:\n  assets:\n    - assets/\n',
          'assets/star.png': 'png',
        }),
      );
      expect(result.errors, isEmpty);
    });

    test('of a package the app does not have fails', () async {
      final errors = await _errors({'pubspec.yaml': 'name: pkg\n'}, app: star);
      expect(errors, contains('there is no package icons'));
    });
  });
}
