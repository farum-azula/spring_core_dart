// Beans whose @ConditionalOnProperty annotations ask one property for
// values no setting gives both are never in one context: an injection
// point of their type is not ambiguous. Beans one setting can bring
// together still are.
import 'package:dart_spring_language_server/src/index/property_conditions.dart';
import 'package:test/test.dart';

import 'support/editor_fixture.dart';

String _store(String first, String second) =>
    '''
import 'package:spring_core_dart/spring_core_dart.dart';

abstract class Store {}

@Component()
$first
class MemoryStore implements Store {}

@Component()
$second
class DatabaseStore implements Store {}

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

  List<String> storeProblems(String first, String second) {
    final fixture = opened = EditorFixture.create();
    final path = fixture.open('lib/store.dart', _store(first, second));
    return [
      for (final problem in fixture.workspace.problems(path))
        if (problem.message.contains('Store')) problem.message,
    ];
  }

  group('beans of the source', () {
    test('one property, two values: never together, no warning', () {
      expect(
        storeProblems(
          "@ConditionalOnProperty('app.storage', havingValue: 'memory')",
          "@ConditionalOnProperty('app.storage', havingValue: 'database')",
        ),
        isEmpty,
      );
    });

    test('a prefix and relaxed names name the same property', () {
      expect(
        storeProblems(
          "@ConditionalOnProperty('storage-kind', prefix: 'app', "
              "havingValue: 'memory')",
          "@ConditionalOnProperty('app.storageKind', havingValue: 'Database')",
        ),
        isEmpty,
      );
    });

    test("any value but false against 'false': never together", () {
      expect(
        storeProblems(
          "@ConditionalOnProperty('app.cache')",
          "@ConditionalOnProperty('app.cache', havingValue: 'false', "
              'matchIfMissing: true)',
        ),
        isEmpty,
      );
    });

    test('one value for both: a warning', () {
      expect(
        storeProblems(
          "@ConditionalOnProperty('app.storage', havingValue: 'memory')",
          "@ConditionalOnProperty('app.storage', havingValue: 'memory')",
        ),
        [startsWith('Several beans of type Store')],
      );
    });

    test('both match a missing property: a warning', () {
      expect(
        storeProblems(
          "@ConditionalOnProperty('app.storage', havingValue: 'memory', "
              'matchIfMissing: true)',
          "@ConditionalOnProperty('app.storage', havingValue: 'database', "
              'matchIfMissing: true)',
        ),
        [startsWith('Several beans of type Store')],
      );
    });

    test('two properties: one setting can enable both, a warning', () {
      expect(
        storeProblems(
          "@ConditionalOnProperty('app.memory', havingValue: 'true')",
          "@ConditionalOnProperty('app.database', havingValue: 'true')",
        ),
        [startsWith('Several beans of type Store')],
      );
    });

    test('one bean without a condition: a warning naming both', () {
      final found = storeProblems(
        "@ConditionalOnProperty('app.storage', havingValue: 'memory')",
        '',
      );
      expect(found, hasLength(1));
      expect(found.single, contains('memoryStore'));
      expect(found.single, contains('databaseStore'));
    });

    test('names() asks each property', () {
      expect(
        storeProblems(
          "@ConditionalOnProperty.names(['app.on', 'app.kind'], "
              "havingValue: 'a')",
          "@ConditionalOnProperty('app.kind', havingValue: 'b')",
        ),
        isEmpty,
      );
    });
  });

  group('beans of a dependency, from its metadata', () {
    List<String> problems(String secondValue) {
      final database =
          "@ConditionalOnProperty('app.storage', "
          "havingValue: '$secondValue', matchIfMissing: true)";
      final fixture = opened = EditorFixture.create(
        starterBeans: [
          _bean('memoryStore', [
            "@ConditionalOnProperty('app.storage', havingValue: 'memory')",
          ]),
          _bean('databaseStore', [database]),
        ],
      );
      final path = fixture.open('lib/archive.dart', _consumer);
      return [
        for (final problem in fixture.workspace.problems(path))
          if (problem.message.contains('Store')) problem.message,
      ];
    }

    test('two values: no warning', () {
      expect(problems('database'), isEmpty);
    });

    test('one value: a warning', () {
      expect(problems('memory'), [startsWith('Several beans of type Store')]);
    });
  });

  group('the metadata texts', () {
    test('a name, a prefix, a value and matchIfMissing', () {
      const kind =
          "@ConditionalOnProperty('kind', prefix: 'app.', "
          "havingValue: 'A', matchIfMissing: true)";
      final conditions = PropertyCondition.ofTexts([
        kind,
        '@ConditionalOnMissingBean()',
      ]);
      expect(conditions, hasLength(1));
      expect(conditions.single.key, 'app.kind');
      expect(conditions.single.havingValue, 'a');
      expect(conditions.single.matchIfMissing, isTrue);
    });

    test('names() gives one condition per property', () {
      final conditions = PropertyCondition.ofTexts([
        "@ConditionalOnProperty.names(['a.b', 'a.c'])",
      ]);
      expect([for (final c in conditions) c.key], ['a.b', 'a.c']);
      expect(conditions.first.havingValue, isNull);
    });
  });
}
