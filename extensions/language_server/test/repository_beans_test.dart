// Which classes are repository beans: only the abstract declarations the
// data starter's build accepts, never a concrete class (a test fake) and
// never a file of a test.
import 'package:test/test.dart';

import 'support/data_fixture.dart';

const _consumer = '''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'shop.dart';

@Service()
class Library {
  Library(this._books);

  final BookRepository _books;
}
''';

const _fake = '''
import 'package:app/shop.dart';

final class _BrokenFake() implements BookRepository {
  @override
  Future<Book?> findById(int id) => throw StateError('broken');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
''';

const _concrete = '''
import 'shop.dart';

final class InMemoryBooks implements BookRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
''';

const _stereotyped = '''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'shop.dart';

@Repository()
final class StoredBooks implements BookRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
''';

const _probe = '''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:app/shop.dart';

@Service()
class Probe {
  Probe(this._books);

  final BookRepository _books;
}
''';

void main() {
  group('repository beans', () {
    test('the abstract repository is a bean and the injection resolves', () {
      final (fixture, _) = dataFixture();
      addTearDown(fixture.dispose);
      final consumer = fixture.open('lib/library.dart', _consumer);
      expect(
        fixture.workspace.beansNamed('bookRepository').map((b) => b.typeName),
        ['BookRepository'],
      );
      expect(problemsOf(fixture.workspace, consumer), isEmpty);
    });

    test('a fake in test/ provides no bean to lib/', () {
      final (fixture, _) = dataFixture();
      addTearDown(fixture.dispose);
      final consumer = fixture.open('lib/library.dart', _consumer);
      fixture.open('test/fake_test.dart', _fake);
      final problems = problemsOf(fixture.workspace, consumer);
      expect(problems.where((m) => m.contains('Several beans')), isEmpty);
      expect(problems, isEmpty);
      expect(
        fixture.workspace.beans.where((b) => b.typeName == '_BrokenFake'),
        isEmpty,
      );
    });

    test('a concrete repository implementation in lib/ is no bean', () {
      final (fixture, _) = dataFixture();
      addTearDown(fixture.dispose);
      final consumer = fixture.open('lib/library.dart', _consumer);
      fixture.open('lib/memory.dart', _concrete);
      expect(problemsOf(fixture.workspace, consumer), isEmpty);
      expect(
        fixture.workspace.beans.where((b) => b.typeName == 'InMemoryBooks'),
        isEmpty,
      );
    });

    test('a concrete class with a stereotype is still a bean', () {
      final (fixture, _) = dataFixture();
      addTearDown(fixture.dispose);
      fixture.open('lib/stored.dart', _stereotyped);
      expect(
        fixture.workspace.beans.where((b) => b.typeName == 'StoredBooks'),
        hasLength(1),
      );
    });

    test('a test sees the beans of lib/', () {
      final (fixture, _) = dataFixture();
      addTearDown(fixture.dispose);
      final probe = fixture.open('test/library_test.dart', _probe);
      expect(problemsOf(fixture.workspace, probe), isEmpty);
    });
  });
}
