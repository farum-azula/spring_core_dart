// spring.resources.embed.exclude: the files it names are left out of the
// module's resources, the configuration never; a file left out that is no
// Flutter asset is reported with the lines for pubspec.yaml. A file too
// large to embed is reported only when the app cannot read it otherwise.
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';

const _main = '''
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'spring_gen/main.spring.dart';

@SpringBootApplication()
void main(List<String> args) => springApplication.run(args);
''';

Future<(String, List<String>)> _module(
  String pubspec, {
  Map<String, String> resources = const {},
}) async {
  final (result, logs) = await _build(pubspec, resources: resources);
  expect(result.errors, isEmpty);
  return (
    moduleText(result, AssetId('pkg', 'lib/spring_gen/main.spring.dart')),
    logs,
  );
}

Future<(TestBuilderResult, List<String>)> _build(
  String pubspec, {
  Map<String, String> resources = const {},
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await readerWriter.testing.loadIsolateSources();
  final logs = <String>[];
  final result = await testBuilder(
    SpringBuilder(generations: packageGenerations),
    {
      'pkg|pubspec.yaml': pubspec,
      'pkg|lib/main.dart': _main,
      'pkg|lib/resources/application.yml': '''
spring:
  resources:
    embed:
      exclude: [content/**, '*.yml']
''',
      'pkg|lib/resources/messages.properties': 'hello=Hello',
      'pkg|lib/resources/content/a.md': '# A',
      'pkg|lib/resources/content/deep/b.md': '# B',
      'pkg|lib/resources/banner.txt': 'BANNER',
      for (final MapEntry(:key, :value) in resources.entries)
        'pkg|lib/resources/$key': value,
    },
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
    onLog: (record) => logs.add(record.message),
  );
  return (result, logs);
}

void main() {
  test('the files named are left out; the configuration stays', () async {
    final (module, _) = await _module('name: pkg\n');
    expect(module, isNot(contains("r'content/a.md'")));
    expect(module, isNot(contains("r'content/deep/b.md'")));
    expect(module, contains("r'banner.txt'"));
    // '*.yml' cannot leave the configuration out.
    expect(module, contains("r'application.yml'"));
    expect(module, contains("r'messages.properties'"));
  });

  test('a glob of the list may have alternatives with a comma', () async {
    final (module, _) = await _module(
      'name: pkg\n',
      resources: {
        'application.yml':
            'spring.resources.embed.exclude: ["images/*.{png,jpg}"]\n',
        'images/a.png': 'A',
        'images/b.jpg': 'B',
        'images/c.svg': 'C',
      },
    );
    expect(module, isNot(contains("r'images/a.png'")));
    expect(module, isNot(contains("r'images/b.jpg'")));
    expect(module, contains("r'images/c.svg'"));
  });

  test('a glob the build cannot know fails it: the files it keeps out would '
      'get into the program', () async {
    final (result, _) = await _build(
      'name: pkg\n',
      resources: {
        'application.yml':
            r'spring.resources.embed.exclude: [private/*, "${app.drafts}"]',
        'private/prices.txt': 'PRICES',
      },
    );
    expect(result.succeeded, isFalse);
    expect(result.errors.join('\n'), contains('app.drafts'));
  });

  test('a file left out that is no Flutter asset is reported', () async {
    final (_, logs) = await _module('''
name: pkg
flutter:
  assets:
    - lib/resources/content/
''');
    final warning = logs.singleWhere(
      (m) => m.contains('spring.resources.embed.exclude'),
    );
    // The subdirectory: an asset directory has its own files only.
    expect(warning, contains('    - lib/resources/content/deep/'));
    expect(warning, isNot(contains('    - lib/resources/content/\n')));
  });

  group('a file too large to embed', () {
    final large = 'x' * (1024 * 1024 + 1);
    String flutterAssets(List<String> assets) => [
      'name: pkg',
      'flutter:',
      '  assets:',
      for (final asset in assets) '    - $asset',
      '',
    ].join('\n');
    Iterable<String> tooLarge(List<String> logs) =>
        logs.where((m) => m.contains('is larger than'));
    Matcher warning(String path) => endsWith(
      '\n$path is larger than 1048576 bytes and is not embedded; ship it '
      'as a Flutter asset or a file instead.',
    );

    test('excluded, a Flutter asset: no warning', () async {
      final (_, logs) = await _module(
        flutterAssets([
          'lib/resources/content/',
          'lib/resources/content/deep/',
        ]),
        resources: {'content/background.jpg': large},
      );
      expect(tooLarge(logs), isEmpty);
      expect(logs.where((m) => m.contains('embed.exclude')), isEmpty);
    });

    test('excluded, without Flutter: no warning', () async {
      final (_, logs) = await _module(
        'name: pkg\n',
        resources: {'content/background.jpg': large},
      );
      expect(tooLarge(logs), isEmpty);
    });

    test('excluded, but no Flutter asset: warned about', () async {
      final (_, logs) = await _module(
        flutterAssets(['lib/resources/content/deep/']),
        resources: {'content/background.jpg': large},
      );
      expect(tooLarge(logs), [
        warning('lib/resources/content/background.jpg'),
      ]);
    });

    test('not excluded: warned about, unless it is a Flutter asset', () async {
      for (final (pubspec, warned) in [
        ('name: pkg\n', true),
        (flutterAssets(['lib/resources/content/']), true),
        (flutterAssets(['lib/resources/images/']), false),
        (flutterAssets(['lib/resources/images/background.jpg']), false),
      ]) {
        final (_, logs) = await _module(
          pubspec,
          resources: {'images/background.jpg': large},
        );
        expect(
          tooLarge(logs),
          warned ? [warning('lib/resources/images/background.jpg')] : isEmpty,
          reason: pubspec,
        );
      }
    });
  });

  test('every file left out an asset: no warning', () async {
    final (_, logs) = await _module('''
name: pkg
flutter:
  assets:
    - lib/resources/content/
    - lib/resources/content/deep/
''');
    expect(logs.where((m) => m.contains('embed.exclude')), isEmpty);
  });
}
