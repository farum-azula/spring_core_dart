// The configuration as the build parts it (ConfigDocuments): where the
// application starts a new document, which profile or platform limits it,
// what the starts without a profile read, and what only some starts do.
import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart_generator/src/core/builder/config_documents.dart';
import 'package:test/test.dart';

List<String> _profiles(String text, {String file = 'application.yml'}) =>
    ConfigDocuments({file: text}).profiles;

// The properties a start without a profile reads of [file].
Map<String, Object?> _base(String text, {String file = 'application.yml'}) {
  final base = ConfigDocuments({file: text}).withoutProfiles[file]!;
  final loader = file.endsWith('.properties')
      ? const PropertiesPropertySourceLoader()
      : const YamlPropertySourceLoader();
  return {
    for (final source in loader.load(file, base))
      ...(source.source as Map).cast<String, Object?>(),
  };
}

// The names of the documents only some starts read of [files].
List<String> _ofSomeStarts(Map<String, String> files) => [
  for (final document in ConfigDocuments(files).ofSomeStarts) document.name,
];

void main() {
  group('a profile', () {
    test('is named by a file, and by a document however written', () {
      expect(
        ConfigDocuments({
          'application.yml': '',
          'application-dev.yml': '',
          'config/application-prod.properties': '',
          'other-lan.yml': '',
        }).profiles,
        ['dev', 'prod'],
      );
      for (final guard in [
        'spring.config.activate.on-profile: prod',
        'spring.config.activate.on-profile: "prod"',
        "spring.config.activate.on-profile: 'prod' # live",
        'spring.config.activate.onProfile: prod',
        'spring:\n  config:\n    activate:\n      on-profile: prod',
        'spring.config.activate.on-profile: [prod]',
        'spring.config.activate.on-profile:\n  - prod',
        'spring: { config: { activate: { on-profile: prod } } }',
      ]) {
        expect(_profiles('$guard\napp.a: 1\n'), ['prod'], reason: guard);
        expect(_base('app.b: 2\n---\n$guard\napp.a: 1\n'), {
          'app.b': 2,
        }, reason: guard);
      }
    });

    test('of an expression is each name in it', () {
      expect(
        _profiles('spring.config.activate.on-profile: "(dev | !lan) & eu"\n'),
        ['dev', 'eu', 'lan'],
      );
      expect(
        _profiles(r'spring.config.activate.on-profile: "${LOCKS:cloud} | a"'),
        ['a'],
      );
    });

    test('is named by the variant of an imported file', () {
      final documents = ConfigDocuments({
        'application.yml':
            'spring.config.import: [topics/mail.yml, "raw.conf[.yml]", more/]',
        'topics/mail.yml': '',
        'topics/mail-prod.yml': 'spring.config.import: beside.yml\n',
        'topics/mail-prod.properties': '',
        'topics/beside.yml': '',
        'topics/beside-eu.yml': '',
        'topics/other-lan.yml': '',
        'raw.conf': '',
        'raw.conf-dev': '',
        'raw-lan.conf': '',
        'more/application-test.yaml': '',
        'more/other-lan.yml': '',
      });
      expect(documents.profiles, ['dev', 'eu', 'prod', 'test']);
      expect(documents.files.keys.where(documents.isRead).toSet(), {
        'application.yml',
        'topics/mail.yml',
        'topics/mail-prod.yml',
        'topics/beside.yml',
        'topics/beside-eu.yml',
        'raw.conf',
        'raw.conf-dev',
        'more/application-test.yaml',
      });
    });

    test('is named by the files that a placeholder of an import has by '
        'default, however many', () {
      for (final value in [
        r'${EXTRA:topics.yml,locks.yml}',
        r'"${EXTRA:topics.yml;locks.yml}, other.yml"',
        r'other.yml, ${EXTRA:${MORE:topics.yml, resources:locks.yml}}',
        r'["${EXTRA:topics.yml,locks.yml}", other.yml]',
      ]) {
        final documents = ConfigDocuments({
          'application.yml': 'spring.config.import: $value\n',
          'topics.yml': 'app.topics: 1\n',
          'locks.yml':
              'app.locks: memory\n'
              '---\n'
              'spring.config.activate.on-profile: prod\n'
              'app.locks: jdbc\n',
        });
        expect(documents.isRead('topics.yml'), isTrue, reason: value);
        expect(documents.isRead('locks.yml'), isTrue, reason: value);
        expect(documents.profiles, ['prod'], reason: value);
        expect(documents.complete, isFalse, reason: value);
      }
    });

    test('is none of a file imported by its name', () {
      final documents = ConfigDocuments({
        'application.yml': 'spring.config.import: [mail.yml, mail-prod.yml]\n',
        'mail.yml': '',
        'mail-prod.yml': 'app.a: 1\n',
      });
      expect(documents.profiles, isEmpty);
      expect(documents.withoutProfiles, contains('mail-prod.yml'));
      expect(documents.ofSomeStarts, isEmpty);
    });

    test('is none in a text about on-profile', () {
      const text = '# on-profile: prod\napp.hint: "on-profile: prod"\n';
      expect(_profiles(text), isEmpty);
      expect(_base(text), {'app.hint': 'on-profile: prod'});
    });
  });

  test('a YAML separator may have a comment, a tab, or the first value', () {
    const prod = 'spring.config.activate.on-profile: prod\napp.a: 2\n';
    for (final separator in [
      '---',
      '--- ',
      '---\t',
      '--- # production',
      '---\t# x',
      '--- \t# x',
    ]) {
      expect(_base('app.a: 1\n$separator\n$prod---\napp.b: 3\n'), {
        'app.a': 1,
        'app.b': 3,
      }, reason: separator);
      expect(_base('$separator\napp.a: 1\n$separator\napp.b: 3\n'), {
        'app.a': 1,
        'app.b': 3,
      }, reason: separator);
    }
    expect(_base('app.a: 1\n--- {app.b: 2}\n---\n${prod}app.c: 3\n'), {
      'app.a': 1,
      'app.b': 2,
    });
    expect(_base('app.a: 1\n---\t{app.b: 2}\n---\n$prod'), {
      'app.a': 1,
      'app.b': 2,
    });
    expect(_base('app.a: 1\n----: 2\n'), {'app.a': 1, '----': 2});
  });

  test('a YAML directive is no part of a document', () {
    const prod = 'spring.config.activate.on-profile: prod\napp.a: 2\n';
    expect(_base('%YAML 1.2\n---\n$prod---\napp.b: 3\n'), {'app.b': 3});
    expect(_base('%YAML 1.2\n---\n$prod'), isEmpty);
    expect(_profiles('%YAML 1.2\n---\n$prod'), ['prod']);
  });

  group('a properties file', () {
    const prod = 'spring.config.activate.on-profile=prod\napp.a=2\n';

    Map<String, Object?> base(String text) =>
        _base(text, file: 'application.properties');

    test('is parted at #--- and !---', () {
      for (final separator in ['#---', '!---', '#---  ']) {
        expect(base('app.a=1\n$separator\n$prod$separator\napp.b=3\n'), {
          'app.a': '1',
          'app.b': '3',
        }, reason: separator);
      }
    });

    test('is not parted within a comment or a continued value', () {
      final commented = base('app.a=1\n# production\n#---\n$prod');
      expect(commented, isNot(contains('app.a')));
      expect(
        base('app.a=1\\\n#---\napp.b=2\n'),
        {'app.a': '1#---', 'app.b': '2'},
      );
      expect(base('app.a=1\n # note\n #---\napp.b=2\n'), {
        'app.a': '1',
        'app.b': '2',
      });
    });

    test('keeps its other documents apart', () {
      final files = ConfigDocuments({
        'application.properties':
            'app.a=1\n# end\n\n#---\n$prod# end\n\n#---\n'
            'spring.config.activate.on-cloud-platform=kubernetes\napp.c=3\n',
      }).withoutProfiles;
      final sources = [
        for (final source in const PropertiesPropertySourceLoader().load(
          'application.properties',
          files['application.properties']!,
        ))
          if ((source.source as Map).isNotEmpty) source,
      ];
      expect(sources, hasLength(2));
      expect(sources.first.getProperty('app.a'), '1');
      expect(sources.last.getProperty('app.c'), '3');
    });
  });

  group('without a profile', () {
    test('the files of a profile are no part of the configuration', () {
      final documents = ConfigDocuments({
        'application.yml':
            'spring.profiles.active: dev\nspring.config.import: mail.yml\n',
        'application-dev.yml': 'spring.config.import: extra.yml\n',
        'mail.yml': 'app.a: 1\n',
        'mail-dev.yml': 'app.a: 2\n',
        'extra.yml': 'app.b: 2\n',
        'samples/theme.yml': 'app.c: 3\n',
        'texts/on-profile.txt': 'on-profile: dev\n',
      });
      expect(documents.withoutProfiles.keys, [
        'application.yml',
        'mail.yml',
        'samples/theme.yml',
        'texts/on-profile.txt',
      ]);
      expect(
        documents.withoutProfiles['texts/on-profile.txt'],
        'on-profile: dev\n',
      );
    });

    test('a file with a format hint loses the documents of a profile', () {
      final documents = ConfigDocuments({
        'application.yml': 'spring.config.import: "flags.conf[.yml]"\n',
        'flags.conf':
            'app.a: 1\n---\n'
            'spring.config.activate.on-profile: dev\napp.a: 2\n',
      });
      expect(documents.profiles, ['dev']);
      expect(documents.withoutProfiles['flags.conf'], 'app.a: 1\n');
    });
  });

  group('only some starts read', () {
    test('the documents of a profile or a platform, named by it', () {
      expect(
        _ofSomeStarts({
          'application.yml':
              'app.a: 1\n---\n'
              'spring.config.activate.on-profile: "dev & !cloud"\napp.a: 2\n'
              '---\n'
              'spring.config.activate.on-cloud-platform: supabase\n'
              'spring.config.import: cloud.yml\n',
          'application-dev.yml': 'app.a: 3\n',
          'config/application.yml': 'app.b: 1\n',
          'cloud.yml': 'app.c: 1\n',
        }),
        [
          'application.yml (on-profile dev & !cloud)',
          'application.yml (on-cloud-platform supabase)',
          'application-dev.yml',
          'cloud.yml',
        ],
      );
    });

    test('a file whose name only the start knows', () {
      expect(
        _ofSomeStarts({
          'application.yml': r'spring.config.import: "topics/${REGION:eu}.yml"',
          'topics/eu.yml': 'app.a: 1\n',
          'topics/us.yml': 'app.a: 2\n',
          'other.yml': 'app.a: 3\n',
        }),
        ['eu.yml', 'us.yml'],
      );
    });
  });

  test('a property has its values by any spelling, a list item by item', () {
    final document = ConfigDocuments({
      'application.yml':
          'app.maxSize: 1\napp.names: [a, b]\napp.map: {"x.y": 1, z: {q: 2}}\n'
          'app.empty: []\n',
    }).read.single;
    expect(document.valuesOf('app.max-size'), ['1']);
    expect(document.valuesOf('app.names'), ['a', 'b']);
    expect(document.valuesOf('app.empty'), ['']);
    expect(document.valuesOf('app.other'), isEmpty);
    expect(document.keysOf('app.map'), ['x', 'z']);
  });
}
