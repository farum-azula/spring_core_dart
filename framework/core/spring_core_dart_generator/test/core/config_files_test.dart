// The configuration files of an application as the build sees them
// (ConfigFiles): its own, those they import from the packages it reaches,
// which of them the start reads, and whether that is all it reads.
import 'dart:async';
import 'dart:convert';

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_files.dart';
import 'package:spring_core_dart_generator/src/core/builder/package_directory.dart';
import 'package:test/test.dart';

import '../support/package_directories.dart';

// Hands the build step of `lib/app.txt` to [_read].
final class _FilesBuilder implements Builder {
  const _FilesBuilder(this._read);

  final Future<void> Function(BuildStep buildStep) _read;

  @override
  Map<String, List<String>> get buildExtensions => const {
    '.txt': ['.out'],
  };

  @override
  Future<void> build(BuildStep buildStep) => _read(buildStep);
}

// The files of an application with [texts] in lib/resources/ and
// [dependencies]; [packages] are files of others (`package|path`, a text or
// bytes), whose [directories] are on disk.
Future<ConfigFiles> _files(
  Map<String, String> texts, {
  List<String> dependencies = const [],
  Map<String, Object> packages = const {},
  PackageDirectories? directories,
}) async {
  final (files, _) = await _build(
    texts,
    dependencies: dependencies,
    packages: packages,
    directories: directories,
  );
  return files;
}

// [_files], and the files (`package|path`) whose change, or whose adding,
// runs the build again.
Future<(ConfigFiles, Set<String>)> _build(
  Map<String, String> texts, {
  List<String> dependencies = const [],
  Map<String, Object> packages = const {},
  PackageDirectories? directories,
}) async {
  final files = Completer<ConfigFiles>();
  final result = await testBuilder(
    _FilesBuilder(
      (buildStep) async => files.complete(
        await ConfigFiles.of(buildStep, texts, directories: directories),
      ),
    ),
    {
      'app|lib/app.txt': '',
      'app|pubspec.yaml': [
        'name: app',
        'dependencies:',
        for (final name in dependencies) '  $name: any',
      ].join('\n'),
      ...packages,
    },
    rootPackage: 'app',
    generateFor: {'app|lib/app.txt'},
  );
  final inputs = result.readerWriter.testing.inputsTracked;
  return (await files.future, {for (final input in inputs) '$input'});
}

// The package `kit` of [files], as the packages and the directories of
// [_files].
({Map<String, String> packages, PackageDirectories directories}) _kit(
  Map<String, String> files,
) => (
  packages: {
    for (final MapEntry(key: path, value: text) in files.entries)
      'kit|$path': text,
  },
  directories: packagesOnDisk({'kit': files}),
);

void main() {
  test('the start reads application files and what they import', () async {
    final files = await _files({
      'application.yml': 'spring.config.import: [topics/a.yml, "b.yml"]\n',
      'application-dev.properties':
          'spring.config.import=resources:topics/dev.yml\n',
      'config/application.yml': 'spring.config.import: beside.yml\n',
      'config/beside.yml': '',
      'topics/a.yml': 'spring.config.import: c.yml\n',
      'topics/c.yml': 'spring.config.import: a.yml\n',
      'topics/dev.yml': '',
      'b.yml': '',
      'samples/theme.yml': 'spring.config.import: other.yml\n',
      'samples/other.yml': '',
    });
    expect(
      files.texts.keys.where(files.isRead).toSet(),
      {
        'application.yml',
        'application-dev.properties',
        'config/application.yml',
        'config/beside.yml',
        'topics/a.yml',
        'topics/c.yml',
        'topics/dev.yml',
        'b.yml',
      },
    );
    expect(files.complete, isTrue);
  });

  test('a file of a package is added, that of the first one by name, as the '
      'start registers them', () async {
    final files = await _files(
      {'application.yml': 'spring.config.import: resources:brand/brand.yml\n'},
      dependencies: ['kit', 'colors'],
      packages: {
        'kit|pubspec.yaml': 'name: kit\ndependencies:\n  brand: any\n',
        'kit|lib/resources/other.yml': '',
        'kit|lib/resources/brand/brand.yml': 'from: kit\n',
        'brand|pubspec.yaml': 'name: brand\n',
        'brand|lib/resources/brand/brand.yml':
            'from: brand\nspring.config.import: colors.yml\n',
        'colors|pubspec.yaml': 'name: colors\n',
        'colors|lib/resources/brand/brand.yml': 'from: colors\n',
        'colors|lib/resources/brand/colors.yml': 'from: colors\n',
      },
    );
    expect(files.texts['brand/brand.yml'], startsWith('from: brand'));
    expect(files.texts['brand/colors.yml'], 'from: colors\n');
    expect(files.isRead('brand/colors.yml'), isTrue);
    expect(files.texts, isNot(contains('other.yml')));
    expect(files.complete, isTrue);
  });

  test("a package's application files are read when its auto-configuration "
      'embeds them and the application has none of the name', () async {
    const own = {'application.properties': 'app.name=own\n'};
    final kit = _kit({
      'pubspec.yaml': 'name: kit\n',
      'lib/resources/application.yml': 'app.name: kit\n',
      'lib/resources/application.properties': 'app.name=kit\n',
      'lib/resources/application-prod.yml': 'app.mode: prod\n',
    });
    for (final embeds in [true, false]) {
      final files = await _files(
        own,
        dependencies: ['kit'],
        packages: {
          ...kit.packages,
          if (embeds) 'kit|lib/spring_auto_configuration.dart': '',
        },
        directories: kit.directories,
      );
      final read = {...own, if (embeds) 'application.yml': 'app.name: kit\n'};
      expect(files.texts, read);
      // No start of the application is known to have the profile.
      expect(files.ofEveryProfile.files, {
        ...read,
        if (embeds) 'application-prod.yml': 'app.mode: prod\n',
      });
    }
  });

  test("a package's application file for a profile is read when the "
      'application knows the profile', () async {
    final kit = _kit({
      'pubspec.yaml': 'name: kit\n',
      'lib/spring_auto_configuration.dart': '',
      'lib/resources/application.yml': 'app.name: kit\n',
      'lib/resources/application-dev.yml': 'app.mode: dev\n',
      'lib/resources/application-prod.yml': 'app.mode: prod\n',
    });
    final files = await _files(
      {'application.properties': 'spring.profiles.active=prod\n'},
      dependencies: ['kit'],
      packages: kit.packages,
      directories: kit.directories,
    );
    expect(files.texts.keys, {
      'application.properties',
      'application.yml',
      'application-prod.yml',
    });
    expect(files.ofEveryProfile.files.keys, contains('application-dev.yml'));
  });

  test('a file of a package that a placeholder may name is added', () async {
    final kit = _kit({
      'pubspec.yaml': 'name: kit\n',
      'lib/resources/brand/ada.yml': 'app.a: 1\n',
      'lib/resources/brand/bob.yml': 'app.b: 1\n',
      'lib/resources/brand/deep/eve.yml': 'app.c: 1\n',
    });
    for (final name in [r'${app.brand:ada}', r'${app.brand}']) {
      final files = await _files(
        {
          'application.yml':
              'app.brand: bob\n'
              'spring.config.import: "resources:brand/$name.yml"\n',
        },
        dependencies: ['kit'],
        packages: kit.packages,
        directories: kit.directories,
      );
      expect(files.texts.keys, {
        'application.yml',
        'brand/ada.yml',
        'brand/bob.yml',
      });
      expect(files.isRead('brand/bob.yml'), isTrue, reason: name);
    }
  });

  test('a file of a package that is not UTF-8 is left to the start', () async {
    final files = await _files(
      {
        'application.yml':
            'spring.config.import: '
            '"resources:brand/brand.properties[encoding=iso-8859-1]"\n',
      },
      dependencies: ['kit'],
      packages: {
        'kit|pubspec.yaml': 'name: kit\n',
        'kit|lib/resources/brand/brand.properties': latin1.encode(
          'app.name=caf\u00e9\n',
        ),
      },
    );
    expect(files.texts.keys, ['application.yml']);
    expect(files.complete, isFalse);
  });

  test('a file added to a package runs the build again', () async {
    const own = {
      'application.yml':
          'spring.config.import: ["optional:resources:brand/brand.yml", '
          '"resources:topics/"]\n',
      'application-prod.yml': 'app.a: 1\n',
    };
    const files = [
      'kit|lib/resources/brand/brand.yml',
      'kit|lib/resources/topics/application.yml',
      'kit|lib/resources/topics/application.yaml',
    ];
    const variants = [
      'kit|lib/resources/brand/brand-prod.yml',
      'kit|lib/resources/topics/application-prod.properties',
    ];
    for (final resources in [
      <String, String>{},
      {'lib/resources/brand/colors.yml': ''},
    ]) {
      final kit = _kit({'pubspec.yaml': 'name: kit\n', ...resources});
      final (_, inputs) = await _build(
        own,
        dependencies: ['kit'],
        packages: kit.packages,
        directories: kit.directories,
      );
      expect(inputs, containsAll(files));
      expect(
        inputs,
        resources.isEmpty
            ? isNot(anyOf(variants.map(contains).toList()))
            : containsAll(variants),
      );
    }
  });

  test("a variant of a package's file is read for a profile the "
      'configuration knows', () async {
    final kit = _kit({
      'pubspec.yaml': 'name: kit\n',
      'lib/resources/brand/brand.yml': 'app.a: 1\n',
      'lib/resources/brand/brand-prod.yml':
          'spring.config.import: colors.yml\n',
      'lib/resources/brand/colors.yml': 'app.b: 1\n',
      'lib/resources/brand/other-prod.yml': 'app.c: 1\n',
      'lib/resources/topics/application.yaml': 'app.d: 1\n',
      'lib/resources/topics/application-eu.properties': 'app.e=1\n',
      'lib/resources/topics/other.yml': 'app.f: 1\n',
    });
    Future<ConfigFiles> filesWith(Map<String, String> own) => _files(
      {
        'application.yml':
            'spring.config.import: [resources:brand/brand.yml, '
            'resources:topics/]\n',
        ...own,
      },
      dependencies: ['kit'],
      packages: kit.packages,
      directories: kit.directories,
    );
    const always = {
      'application.yml',
      'brand/brand.yml',
      'topics/application.yaml',
    };
    const ofProd = {'brand/brand-prod.yml', 'brand/colors.yml'};
    const ofEu = {'topics/application-eu.properties'};

    // Nothing says `prod`: the variant may as well be another theme. Only
    // the switches of the build count it, for a start that gives the profile.
    final files = await filesWith(const {});
    expect(files.texts.keys, always);
    expect(files.documents.profiles, isEmpty);
    expect(files.complete, isTrue);
    expect(files.ofEveryProfile.files.keys, {...always, ...ofProd, ...ofEu});

    for (final own in [
      {'application-prod.yml': ''},
      {
        'mode.yml': '',
        'application-eu.yml':
            'app.a: 1\n---\nspring.config.activate.on-profile: "!prod"\n',
      },
      {'application-eu.yml': 'spring.profiles.active: prod\n'},
      {'application.properties': 'spring.profiles.include=metrics, prod\n'},
      {'application.properties': 'spring.profiles.default[0]=prod\n'},
      {'application.properties': 'spring.profiles.group.live=db,prod\n'},
    ]) {
      final files = await filesWith(own);
      final ofOwn = own.containsKey('application-eu.yml')
          ? ofEu
          : const <String>{};
      expect(
        files.texts.keys,
        {...always, ...ofProd, ...ofOwn, ...own.keys},
        reason: '$own',
      );
      expect(files.isRead('brand/brand-prod.yml'), isTrue, reason: '$own');
    }
  });

  test("a variant of a package's file is not looked for again when a file it "
      'imports names another profile', () async {
    final kit = _kit({
      'pubspec.yaml': 'name: kit\n',
      'lib/resources/brand/brand.yml': 'app.a: 1\n',
      'lib/resources/brand/brand-prod.yml':
          'spring.config.activate.on-profile: night\napp.b: 1\n',
      'lib/resources/brand/brand-night.yml': 'app.c: 1\n',
    });
    final files = await _files(
      {
        'application.yml': 'spring.config.import: resources:brand/brand.yml\n',
        'application-prod.yml': '',
      },
      dependencies: ['kit'],
      packages: kit.packages,
      directories: kit.directories,
    );
    expect(files.texts.keys, {
      'application.yml',
      'application-prod.yml',
      'brand/brand.yml',
      'brand/brand-prod.yml',
      'brand/brand-night.yml',
    });
  });

  test("an application file of a package's own, without an auto-configuration, "
      'comes when it is imported by its name', () async {
    final kit = _kit({
      'pubspec.yaml': 'name: kit\n',
      'lib/resources/application.yml': 'app.a: 1\n',
      'lib/resources/application-prod.yml': 'app.b: 1\n',
    });
    Future<Iterable<String>> readWith(String import) async {
      final files = await _files(
        {'application.properties': 'spring.config.import=$import\n'},
        dependencies: ['kit'],
        packages: kit.packages,
        directories: kit.directories,
      );
      return files.texts.keys.where(files.isRead);
    }

    final variant = await readWith('resources:application-prod.yml');
    expect(variant, {'application.properties', 'application-prod.yml'});
    final file = await readWith('resources:application.yml');
    expect(file, {'application.properties', 'application.yml'});
  });

  test('whether a package has a configuration of its own', () async {
    final base = _kit({
      'pubspec.yaml': 'name: kit\n',
      'lib/resources/application.yml': 'app.a: 1\n',
    });
    Future<bool> hasOwn(Map<String, String> own) async {
      final files = await _files(
        own,
        dependencies: ['kit'],
        packages: {
          ...base.packages,
          'kit|lib/spring_auto_configuration.dart': '',
        },
        directories: base.directories,
      );
      expect(files.texts.keys, contains('application.yml'));
      return files.hasOwnConfiguration;
    }

    for (final file in [
      'application.yml',
      'application-prod.properties',
      'config/application.yaml',
    ]) {
      final own = await hasOwn({file: ''});
      expect(own, isTrue, reason: file);
    }
    for (final file in [
      'themes/brand.yml',
      'brand.yml',
      'messages.properties',
    ]) {
      final own = await hasOwn({file: ''});
      expect(own, isFalse, reason: file);
    }
  });

  test('is not complete when only the start finds an import', () async {
    for (final import in [
      'file:/etc/app/extra.yml',
      'optional:file:./extra.yml',
      'https://config.example.com/app.yml',
      '/etc/app/extra.yml',
      r'${EXTRA}',
      r'topics/${REGION}.yml',
      r'topics/${REGION:eu}.yml',
      'none.yml',
      'optional:resources:none.yml',
    ]) {
      final files = await _files({
        'application.yml': 'spring.config.import: "$import"\n',
        'topics/eu.yml': '',
      });
      expect(files.complete, isFalse, reason: import);
      expect(
        files.isRead('topics/eu.yml'),
        import.startsWith('topics/'),
        reason: import,
      );
    }
    // Nor by an import of a file the start does not read.
    final unread = await _files({
      'application.yml': '',
      'sample.yml': 'spring.config.import: "file:/etc/app/extra.yml"\n',
    });
    expect(unread.complete, isTrue);
  });

  test('a folder and a file hint are resolved', () async {
    final files = await _files({
      'application.yml':
          'spring.config.import: ["resources:extra/", "raw.conf[.yaml]"]\n',
      'extra/application.yml': '',
      'extra/other.yml': '',
      'raw.conf': 'a: 1\n',
    });
    expect(files.isRead('extra/application.yml'), isTrue);
    expect(files.isRead('extra/other.yml'), isFalse);
    expect(files.isRead('raw.conf'), isTrue);
  });

  test('a placeholder of an import has its default', () async {
    final files = await _files({
      'application.yml': r'spring.config.import: "${EXTRA:mail}.yml"',
      'mail.yml': '',
      'mail-prod.yml': '',
      'other.yml': '',
    });
    expect(files.texts.keys.where(files.isRead), [
      'application.yml',
      'mail.yml',
      'mail-prod.yml',
    ]);
    expect(files.documents.profiles, ['prod']);
  });

  group('an address without TLS', () {
    const insecure = 'spring.remote.allow-insecure: true\n';

    test('is allowed when some start may allow it', () async {
      for (final texts in [
        {'application.yml': insecure},
        {'application-debug.yml': insecure},
        {
          'application.yml':
              'app.a: 1\n---\n'
              'spring.config.activate.on-profile: android & debug\n$insecure',
        },
        {
          'application.yml': 'spring.config.import: remote.yml\n',
          'remote.yml': 'app.a: 1\n',
          'remote-debug.yml': insecure,
        },
        {
          'application.yml':
              r'spring.remote.allow-insecure: ${ALLOW_INSECURE:false}',
        },
        {'application.yml': 'spring.config.import: "file:/etc/app.yml"\n'},
      ]) {
        final files = await _files(texts);
        expect(files.allowsInsecure, isTrue, reason: '$texts');
      }
    });

    test('is not when no start does', () async {
      for (final texts in [
        {'application.yml': 'spring.remote.allow-insecure: false\n'},
        {'application.yml': '', 'samples/remote.yml': insecure},
        {'application.yml': '', 'remote-debug.yml': insecure},
      ]) {
        final files = await _files(texts);
        expect(files.allowsInsecure, isFalse, reason: '$texts');
      }
    });
  });

  test('the keys of a map are those of every file a start reads', () async {
    final files = await _files({
      'application.yml':
          'spring.config.import: ffi.yml\n'
          'spring.ffi.modules.greeter.location: a.wasm\n---\n'
          'spring.config.activate.on-profile: a & b\n'
          'spring.ffi.modules.codec: b.wasm\n',
      'ffi.yml': 'spring.ffi.allow-downloads: true\n',
      'ffi-debug.yml': 'spring.ffi.modules: {effects: {location: c.wasm}}\n',
      'samples/ffi.yml': 'spring.ffi.modules.sample: d.wasm\n',
    });
    expect(files.keysOf('spring.ffi.modules'), {'greeter', 'codec', 'effects'});
  });
}
