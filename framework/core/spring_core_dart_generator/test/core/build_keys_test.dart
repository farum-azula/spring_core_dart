// What the build decides by the configuration (BuildKeys): a switch by the
// configuration every start shares, a switch of every profile by all that
// some start may read, and the cloud platform the build may be sure of.
import 'package:logging/logging.dart';
import 'package:source_gen/source_gen.dart';
import 'package:spring_core_dart/core.dart' show CloudPlatform;
import 'package:spring_core_dart_generator/src/core/builder/build_inclusion.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_documents.dart';
import 'package:test/test.dart';

const _registry = 'spring.task.scheduling.lock.registry';

BuildKeys _keys(Map<String, String> files) => BuildKeys(ConfigDocuments(files));

// Whether the module of the lock registry `jdbc` is in the build.
bool _jdbc(Map<String, String> files) =>
    _keys(files).decideNamed(
      _registry,
      'jdbc',
      whenMissing: BuildInclusion.never,
      subject: 'x',
      anyProfile: true,
    ) ==
    BuildInclusion.always;

// Whether the code of the switch `spring.ffi.enabled`, on by default, is in
// the build.
bool _ffi(Map<String, String> files) =>
    _keys(files).decide(
      'spring.ffi.enabled',
      whenMissing: BuildInclusion.always,
      subject: 'x',
    ) !=
    BuildInclusion.never;

void main() {
  group('a switch of every profile is on when some start turns it on:', () {
    test('with a profile given from outside, whatever the files activate', () {
      const prod = {'application-prod.yml': '$_registry: jdbc\n'};
      for (final active in [
        'spring.profiles.active: debug\n',
        'spring.profiles.default: debug\n',
        '',
      ]) {
        expect(
          _jdbc({
            'application.yml': active,
            'application-debug.yml': '$_registry: memory\n',
            ...prod,
          }),
          isTrue,
          reason: active,
        );
      }
    });

    test('in a document of any profile expression', () {
      for (final expression in [
        'prod',
        '!debug',
        '!debug & !test',
        'prod & eu',
        '(prod | test) & !debug',
        r'${APP_LOCKS:cloud}',
        r'${APP_LOCKS}',
      ]) {
        String config(String registry) =>
            'app.a: 1\n---\n'
            'spring.config.activate.on-profile: debug\n'
            '$_registry: memory\n---\n'
            'spring.config.activate.on-profile: "$expression"\n'
            '$_registry: $registry\n';
        expect(
          _jdbc({'application.yml': config('jdbc')}),
          isTrue,
          reason: expression,
        );
        expect(
          _jdbc({'application.yml': config('memory')}),
          isFalse,
          reason: expression,
        );
      }
    });

    test('in a document of a cloud platform', () {
      const config =
          '$_registry: memory\n---\n'
          'spring.config.activate.on-cloud-platform: kubernetes\n'
          '$_registry: jdbc\n';
      expect(_jdbc({'application.yml': config}), isTrue);
    });

    test('in the variant of an imported file, one of a package or with a '
        'format hint', () {
      for (final (import, variant) in [
        ('locks.yml', 'locks-prod.yml'),
        ('"locks.conf[.yml]"', 'locks.conf-prod'),
        ('locks/', 'locks/application-prod.yaml'),
      ]) {
        expect(
          _jdbc({
            'application.yml': 'spring.config.import: $import\n',
            'locks.yml': '$_registry: memory\n',
            'locks.conf': '$_registry: memory\n',
            variant: '$_registry: jdbc\n',
          }),
          isTrue,
          reason: variant,
        );
      }
    });

    test('by a placeholder that a document of the same profile resolves', () {
      expect(
        _jdbc({
          'application.yml': 'app.locks: memory\n$_registry: \${app.locks}\n',
          'application-prod.yml': 'app.locks: jdbc\n',
        }),
        isTrue,
      );
      expect(
        _jdbc({
          'application.yml': 'spring.config.import: locks.yml\n',
          'application-prod.yml': '$_registry: \${app.locks}\n',
          'locks.yml': 'app.locks: memory\n',
          'locks-prod.yml': 'app.locks: jdbc\n',
        }),
        isTrue,
      );
    });

    test('by a placeholder that only the files of a profile give a value', () {
      const files = {
        'application.yml':
            '$_registry: \${app.locks}\nspring.ffi.enabled: \${app.ffi}\n',
        'application-dev.yml': 'app.locks: memory\napp.ffi: false\n',
        'application-prod.yml': 'app.locks: jdbc\napp.ffi: true\n',
      };
      expect(_jdbc(files), isTrue);
      BuildInclusion ffi(Map<String, String> files) => _keys(files).decide(
        'spring.ffi.enabled',
        whenMissing: BuildInclusion.never,
        subject: 'x',
        anyProfile: true,
      );
      expect(ffi(files), BuildInclusion.always);
      // One that nothing gives still fails the build.
      const unknown = {
        'application.yml':
            '$_registry: \${LOCKS}\nspring.ffi.enabled: \${FFI}\n',
        'application-prod.yml': 'app.locks: jdbc\n',
      };
      expect(
        () => _jdbc(unknown),
        throwsA(isA<InvalidGenerationSourceError>()),
      );
      expect(() => ffi(unknown), throwsA(isA<InvalidGenerationSourceError>()));
    });

    test('by a placeholder of a document that not every start reads, for what '
        'only its starts define', () {
      const base = '$_registry: memory\nspring.ffi.enabled: false\n';
      const open = '$_registry: \${LOCKS}\nspring.ffi.enabled: \${FFI}\n';
      for (final files in [
        for (final limit in [
          'on-cloud-platform: supabase',
          'on-profile: prod & eu',
          'on-profile: prod',
        ])
          {
            'application.yml': '$base---\nspring.config.activate.$limit\n$open',
          },
        {'application.yml': base, 'application-prod.yml': open},
      ]) {
        expect(_jdbc(files), isTrue, reason: '$files');
        expect(
          _keys(files).decide(
            'spring.ffi.enabled',
            whenMissing: BuildInclusion.never,
            subject: 'x',
            anyProfile: true,
          ),
          BuildInclusion.always,
          reason: '$files',
        );
      }
    });

    test('by the name in any letter case', () {
      expect(_jdbc({'application.yml': '$_registry: JDBC\n'}), isTrue);
      expect(_jdbc({'application-prod.yml': '$_registry: Jdbc\n'}), isTrue);
    });

    test('by a list over a value', () {
      expect(
        _jdbc({
          'application.yml': '$_registry: memory\n',
          'application-prod.yml': '$_registry:\n  - jdbc\n',
        }),
        isTrue,
      );
    });

    test('not when only a file that nothing reads does', () {
      expect(
        _jdbc({
          'application.yml': '$_registry: memory\n',
          'samples/application-prod.yml': '$_registry: jdbc\n',
          'locks-prod.yml': '$_registry: jdbc\n',
        }),
        isFalse,
      );
    });
  });

  group('any other switch is decided without a profile:', () {
    late List<String> warnings;

    setUp(() {
      warnings = [];
      final records = Logger.root.onRecord
          .where((record) => record.level >= Level.WARNING)
          .listen((record) => warnings.add(record.message));
      addTearDown(records.cancel);
    });

    test('a document of one is not read, and the warning names it', () {
      for (final files in [
        {
          'application.yml': 'spring.profiles.active: debug\n',
          'application-debug.yml': 'spring.ffi.enabled: false\n',
        },
        {
          'application.yml':
              'spring.profiles.active: debug\n'
              'spring.config.import: resources:ffi.yml\n',
          'ffi.yml': 'app.x: 1\n',
          'ffi-debug.yml': 'spring.ffi.enabled: false\n',
        },
        {
          'application.yml':
              'spring.profiles.active: debug\n---\n'
              'spring.config.activate.on-profile: "!prod"\n'
              'spring.ffi.enabled: false\n',
        },
      ]) {
        warnings.clear();
        expect(_ffi(files), isTrue, reason: '$files');
        expect(warnings.single, contains('spring.ffi.enabled is set only in '));
      }
    });

    test('a file imported with a format hint decides, not its documents of a '
        'profile', () {
      final built = _ffi({
        'application.yml':
            'spring.profiles.active: debug\n'
            'spring.config.import: "resources:ffi.conf[.yml]"\n',
        'ffi.conf':
            'spring.ffi.enabled: false\n---\n'
            'spring.config.activate.on-profile: debug\n'
            'spring.ffi.enabled: true\n',
      });
      expect(built, isFalse);
      expect(warnings, isEmpty);
    });
  });

  test('a key that its library does not write in kebab-case is read as it '
      'is', () {
    final keys = _keys({
      'application.yml': 'kit.cacheEnabled: false\nkit.cacheItems: a, b\n',
      'application-prod.yml': 'app.name: prod\n',
    });
    for (final anyProfile in [false, true]) {
      expect(
        keys.decide(
          'kit.cacheEnabled',
          whenMissing: BuildInclusion.always,
          subject: 'x',
          anyProfile: anyProfile,
        ),
        BuildInclusion.never,
      );
      expect(
        keys.decideNamed(
          'kit.cacheItems',
          'b',
          whenMissing: BuildInclusion.never,
          subject: 'x',
          anyProfile: anyProfile,
        ),
        BuildInclusion.always,
      );
      expect(
        keys.decide(
          'kit.cacheSize',
          whenMissing: BuildInclusion.debugOnly,
          subject: 'x',
          anyProfile: anyProfile,
        ),
        BuildInclusion.debugOnly,
      );
    }
  });

  test('the items of a list stay whole, one value is parted at its commas', () {
    const key = 'spring.resources.embed.exclude';
    for (final (written, items) in [
      (
        '["images/*.{png,jpg}", " content/** ", ""]',
        ['images/*.{png,jpg}', 'content/**'],
      ),
      (r'["${app.images}", b]', ['images/*.{png,jpg}', 'b']),
      ('a/**, b/**', ['a/**', 'b/**']),
      ('""', <String>[]),
    ]) {
      final keys = _keys({
        'application.yml': 'app.images: "images/*.{png,jpg}"\n$key: $written\n',
      });
      expect(keys.list(key), items, reason: written);
    }
    expect(_keys({'application.yml': 'a: b\n'}).list(key), isNull);
  });

  group('the cloud platform', () {
    CloudPlatform? platform(Map<String, String> files) =>
        _keys(files).cloudPlatform();

    test('is sure when no profile gives another', () {
      expect(
        platform({
          'application.yml':
              'spring.main.cloud-platform: supabase\n---\n'
              'spring.config.activate.on-profile: prod\napp.x: 1\n',
        }),
        CloudPlatform.supabase,
      );
    });

    test('is not when one does, in any document and spelling', () {
      for (final files in [
        {
          'application.yml':
              'spring.main.cloud-platform: supabase\n---\n'
              'spring.config.activate.on-profile: prod\n'
              'spring.main.cloudPlatform: kubernetes\n---\n'
              'spring.config.activate.on-profile: prod\napp.x: 1\n',
        },
        {
          'application.yml': 'spring.config.import: cloud.yml\n',
          'cloud.yml': 'spring.main.cloud-platform: supabase\n',
          'cloud-prod.yml': 'spring.main.cloud-platform: kubernetes\n',
        },
      ]) {
        expect(platform(files), isNull, reason: '$files');
      }
    });
  });
}
