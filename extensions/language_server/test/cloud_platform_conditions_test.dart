// Beans whose @ConditionalOnCloudPlatform annotations name different
// platforms are never in one context (an application runs on one
// platform): an injection point of their type is not ambiguous. Beans of
// one platform, or one bean without the condition, still are.
import 'package:dart_spring_language_server/src/index/cloud_platform_conditions.dart';
import 'package:test/test.dart';

import 'support/editor_fixture.dart';

String _store(String first, String second, {String configuration = ''}) =>
    '''
import 'package:spring_boot_dart/spring_boot_dart.dart';

abstract class Store {}

@Component()
$first
class KvStore implements Store {}

@Component()
$second
class BlobStore implements Store {}

$configuration

@Service()
class Archive {
  Archive(this._store);

  final Store _store;
}
''';

Map<String, Object?> _bean(String name, List<String> conditions) => {
  'name': name,
  'type': 'Store',
  'types': ['Store'],
  'scope': 'singleton',
  'primary': false,
  'qualifiers': <String>[],
  'profiles': <String>[],
  'conditions': conditions,
  'source': 'package:starter/src/$name.dart',
  'line': 3,
  'injects': <Object?>[],
  'members': <Object?>[],
};

const _consumer = '''
import 'package:spring_core_dart/spring_core_dart.dart';

abstract class Store {}

@Service()
class Archive {
  Archive(this._store);

  final Store _store;
}
''';

void main() {
  EditorFixture? opened;

  tearDown(() {
    opened?.dispose();
    opened = null;
  });

  List<String> storeProblems(
    String first,
    String second, {
    String configuration = '',
  }) {
    final fixture = opened = EditorFixture.create();
    final path = fixture.open(
      'lib/store.dart',
      _store(first, second, configuration: configuration),
    );
    return [
      for (final problem in fixture.workspace.problems(path))
        if (problem.message.contains('Store')) problem.message,
    ];
  }

  group('beans of the source', () {
    test('two platforms: never together, no warning', () {
      expect(
        storeProblems(
          '@ConditionalOnCloudPlatform(CloudPlatform.denoDeploy)',
          '@ConditionalOnCloudPlatform(CloudPlatform.cloudflare)',
        ),
        isEmpty,
      );
    });

    test('one platform for both: a warning', () {
      expect(
        storeProblems(
          '@ConditionalOnCloudPlatform(CloudPlatform.supabase)',
          '@ConditionalOnCloudPlatform(CloudPlatform.supabase)',
        ),
        [startsWith('Several beans of type Store')],
      );
    });

    test('one bean without the condition: a warning naming both', () {
      final found = storeProblems(
        '@ConditionalOnCloudPlatform(CloudPlatform.supabase)',
        '',
      );
      expect(found, hasLength(1));
      expect(found.single, contains('kvStore'));
      expect(found.single, contains('blobStore'));
    });

    test('a @Bean method of a configuration class of another platform', () {
      expect(
        storeProblems(
          '@ConditionalOnCloudPlatform(CloudPlatform.denoDeploy)',
          '@ConditionalOnCloudPlatform(CloudPlatform.denoDeploy)',
          configuration: '''
@Configuration()
@ConditionalOnCloudPlatform(CloudPlatform.vercel)
class VercelStores {
  @Bean()
  Store vercelStore() => KvStore();
}
''',
        ),
        [
          allOf(
            contains('kvStore'),
            contains('blobStore'),
            isNot(contains('vercelStore')),
          ),
        ],
      );
    });
  });

  group('beans of a dependency, from its metadata', () {
    List<String> problems(String second) {
      final fixture = opened = EditorFixture.create(
        starterBeans: [
          _bean('kvStore', [
            '@ConditionalOnCloudPlatform(CloudPlatform.denoDeploy)',
          ]),
          _bean('blobStore', [
            '@ConditionalOnCloudPlatform(CloudPlatform.$second)',
          ]),
        ],
      );
      final path = fixture.open('lib/archive.dart', _consumer);
      return [
        for (final problem in fixture.workspace.problems(path))
          if (problem.message.contains('Store')) problem.message,
      ];
    }

    test('two platforms: no warning', () {
      expect(problems('vercel'), isEmpty);
    });

    test('one platform: a warning', () {
      expect(problems('denoDeploy'), [
        startsWith('Several beans of type Store'),
      ]);
    });
  });

  group('the metadata texts', () {
    test('the platform of the condition, other conditions skipped', () {
      expect(
        cloudPlatformsOfTexts([
          '@ConditionalOnCloudPlatform(CloudPlatform.awsLambda)',
          "@ConditionalOnProperty('app.kind')",
          '@ConditionalOnMissingBean()',
        ]),
        {'awsLambda'},
      );
    });

    test('platforms exclude each other only when they differ', () {
      expect(cloudPlatformsExclude({'supabase'}, {'vercel'}), isTrue);
      expect(cloudPlatformsExclude({'supabase'}, {'supabase'}), isFalse);
      expect(cloudPlatformsExclude({'supabase'}, const {}), isFalse);
    });
  });
}
