// The declaring parameters of a primary constructor are fields: the
// properties of an entity (derived queries, `{Entity.property}`), the
// members SpEL reads, and the keys a `@ConfigurationProperties` class binds.
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:dart_spring_language_server/src/completion.dart';
import 'package:dart_spring_language_server/src/properties/property_references.dart';
import 'package:test/test.dart';

import 'support/data_fixture.dart';
import 'support/editor_fixture.dart';

const _entities = '''
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@Table('invites')
class const Invite({
  @Id() required final String codeHash,
  required final String createdBy,
  required final DateTime expiresAt,
}) implements Persistable<String> {
  @override
  String get id => codeHash;

  @override
  bool get isNew => true;
}

@Table('points')
class Point(@Id() final int x, final int y);

@Table('empties')
class Empty {}
''';

String _source(String repositories) => '$_entities\n$repositories';

const _repositories = '''
abstract interface class InviteRepository
    implements CrudRepository<Invite, String> {
  Future<List<Invite>> deleteByCodeHashAndExpiresAtAfter(
    String codeHash,
    DateTime moment,
  );
  Future<List<Invite>> findByCreatedByOrderByExpiresAtDesc(String createdBy);

  @Query('select {Invite.codeHash} from {Invite} where {Invite.createdBy} = :by')
  Future<List<String>> codes(String by);
}

abstract interface class PointRepository implements CrudRepository<Point, int> {
  Future<List<Point>> findByXAndY(int x, int y);
}
''';

void main() {
  (EditorFixture, String) open(String repositories) {
    final (fixture, path) = dataFixture(
      source: _source(repositories),
      metadata: const {},
    );
    addTearDown(fixture.dispose);
    return (fixture, path);
  }

  List<String> check(String repositories) {
    final (fixture, path) = open(repositories);
    return [for (final p in fixture.workspace.problems(path)) p.message];
  }

  group('entity properties', () {
    test('derived queries and placeholders over them are fine', () {
      expect(check(_repositories), isEmpty);
    });

    test('a misspelled property of named parameters lists the real ones', () {
      final messages = check('''
abstract interface class InviteRepository
    implements CrudRepository<Invite, String> {
  Future<List<Invite>> findByCodeHsh(String codeHash);
}
''');
      expect(
        messages.single,
        "No property 'codeHsh' found for type 'Invite'; did you mean "
        "'codeHash'? Available properties: codeHash, createdBy, expiresAt.",
      );
    });

    test('a misspelled property of positional parameters too', () {
      final messages = check('''
abstract interface class PointRepository implements CrudRepository<Point, int> {
  Future<List<Point>> findByZ(int z);
}
''');
      expect(messages.single, contains("No property 'z' found for type"));
      expect(messages.single, contains('Available properties: x, y.'));
    });

    test('a misspelled placeholder property', () {
      final messages = check('''
abstract interface class InviteRepository
    implements CrudRepository<Invite, String> {
  @Query('select {Invite.codeHsh} from {Invite}')
  Future<List<String>> codes();
}
''');
      expect(messages.single, contains('codeHsh'));
      expect(messages.single, contains('codeHash'));
    });

    test('an entity without properties says so', () {
      final messages = check('''
abstract interface class EmptyRepository implements CrudRepository<Empty, int> {
  Future<List<Empty>> findByCode(String code);
}
''');
      expect(messages.single, contains("'Empty' has no properties."));
      expect(messages.single, isNot(contains('Available properties')));
    });

    test('hover and go to definition reach the parameter', () {
      final text = _source(_repositories);
      final (fixture, path) = open(_repositories);
      final hover = fixture.workspace.hover(
        path,
        at(text, 'deleteByCodeH|ashAnd'),
      )!;
      expect(hover, contains('**Invite.codeHash**'));
      expect(hover, contains('column `code_hash`'));
      expect(
        fixture.workspace.hover(path, at(text, '{Invite.codeH|ash} from')),
        contains('the id of `Invite`'),
      );
      final ranges = fixture.workspace.definition(
        path,
        at(text, 'deleteByCodeHashAndExpi|resAt'),
      );
      final line = text.split('\n')[ranges.single.startLine];
      expect(line, contains('required final DateTime expiresAt'));
    });
  });

  group('SpEL members', () {
    late EditorFixture fixture;

    setUp(() {
      fixture = EditorFixture.create()
        ..open('lib/models.dart', '''
class const Invite({
  required final String codeHash,
  required final String createdBy,
});

class Point(final int x, final int y);
''');
    });
    tearDown(() => fixture.dispose());

    String service(String annotation, String signature) =>
        '''
import 'models.dart';

class Invites {
  $annotation
  $signature
}
''';

    List<String> labels(String text, String marker) {
      final path = fixture.open('lib/invites.dart', text);
      return [
        for (final item
            in fixture.workspace.completion(path, at(text, marker))?.items ??
                const <Completion>[])
          item.label,
      ];
    }

    List<String> problems(String text) {
      final path = fixture.open('lib/invites.dart', text);
      return [for (final p in fixture.workspace.problems(path)) p.message];
    }

    test('completion lists the declaring parameters', () {
      expect(
        labels(
          service('@PreAuthorize("#invite.")', 'void a(Invite invite) {}'),
          '#invite.|',
        ),
        containsAll(['codeHash', 'createdBy']),
      );
      expect(
        labels(
          service('@PreAuthorize("#point.")', 'void a(Point point) {}'),
          '#point.|',
        ),
        containsAll(['x', 'y']),
      );
    });

    test('the hover shows the type', () {
      final text = service(
        '@PreAuthorize("#invite.codeHash != null")',
        'void a(Invite invite) {}',
      );
      final path = fixture.open('lib/invites.dart', text);
      final hover = fixture.workspace.hover(
        path,
        at(text, '#invite.code|Hash'),
      )!;
      expect(hover, allOf(contains('Invite.codeHash'), contains('String')));
      expect(problems(text), isEmpty);
    });

    test('a misspelled member is reported', () {
      final found = problems(
        service(
          '@PreAuthorize("#invite.codeHsh != null")',
          'void a(Invite invite) {}',
        ),
      );
      expect(found.single, contains('codeHsh'));
    });
  });

  test('a @ConfigurationProperties class binds its declaring parameters', () {
    final unit = parseString(
      content: '''
@ConfigurationProperties('shop')
class const ShopProperties({
  final int maxItems = 5,
  required final Address address,
  final String Function()? notBound,
});

class Address(final String city);
''',
    ).unit;
    final groups = ConfigurationPropertiesGroups(
      unit.declarations.whereType<ClassDeclaration>(),
    );
    final references = groups.fieldsOf(unit).toList();
    expect(
      [for (final r in references) r.key],
      containsAll(['shop.max-items', 'shop.address.city']),
    );
    expect(
      references.singleWhere((r) => r.key == 'shop.max-items').fallback,
      '5',
    );
  });
}
