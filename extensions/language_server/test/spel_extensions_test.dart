// The problems of the build's SpEL compiler the editor reports too: a name
// of Spring Security in a query of a package without spring_security_core,
// a name an EvaluationContextExtension must not give, one two extensions
// declare, a query that reads such a name bare, a cached query that reads
// the current user with a key that does not, a member that gives a Future,
// and `#result` where the method has not run yet.
import 'package:dart_spring_language_server/src/workspace.dart';
import 'package:test/test.dart';

import 'support/data_fixture.dart';
import 'support/editor_fixture.dart';

List<Problem> _queryProblems(String sql) {
  final (fixture, path) = dataFixture(
    source:
        '''
$dataShopSource
abstract interface class NoteRepository
    implements ListCrudRepository<Book, int> {
  @Query("$sql")
  Future<List<Book>> mine();
}
''',
  );
  addTearDown(fixture.dispose);
  return fixture.workspace.problems(path);
}

List<Problem> _problems(String source) {
  final fixture = EditorFixture.create();
  addTearDown(fixture.dispose);
  return fixture.workspace.problems(fixture.open('lib/a.dart', source));
}

void main() {
  group('a query of a package without spring_security_core', () {
    test("a name of Spring Security's extension is the build's error, with "
        'the package to add', () {
      final problems = [
        for (final problem in _queryProblems(
          'select * from {Book} where title = :#{authentication.name} '
          "and :#{hasRole('ADMIN')}",
        ))
          if (problem.message.contains("Spring Security's")) problem,
      ];
      expect(
        [for (final p in problems) p.message.split(':').first],
        [
          "'authentication' is Spring Security's",
          "'hasRole' is Spring Security's",
        ],
      );
      expect(problems.every((p) => p.error), isTrue);
      expect(
        problems.first.message,
        contains('Add spring_security_core to the dependencies'),
      );
    });

    test('a member, a parameter or a bean of that name is no such name', () {
      expect(
        [
          for (final problem in _queryProblems(
            'select * from {Book} where title = :#{#book.authentication}',
          ))
            if (problem.message.contains("Spring Security's")) problem,
        ],
        isEmpty,
      );
    });
  });

  group('@SpelContributes', () {
    test('a name of the security or the cache root is an error', () {
      final problems = _problems('''
@SpelContributes(names: {'hasRole', 'tenant', 'methodName'})
@Component()
class Tenants extends EvaluationContextExtension {
  @override
  String get extensionId => 'tenants';
}
''');
      const security =
          "'hasRole' is a name of Spring Security's method security "
          'expressions: an EvaluationContextExtension must not shadow it, '
          'and the build fails. Rename it in the extension.';
      const cache =
          "'methodName' is a name of the cache annotations' expressions "
          '(CacheExpressionRoot): an EvaluationContextExtension must not '
          'shadow it, and the build fails. Rename it in the extension.';
      final shadowing = [
        for (final problem in problems)
          if (problem.message.contains('must not shadow')) problem,
      ];
      expect([for (final p in shadowing) p.message], [security, cache]);
      expect(shadowing.every((p) => p.error), isTrue);
    });

    test('a name another extension declares too is a warning naming it, on '
        'each of them', () {
      final problems = _problems('''
@SpelContributes(names: {'tenant', 'tenants'})
@Component()
class Tenants extends EvaluationContextExtension {
  @override
  String get extensionId => 'tenants';
}

@SpelContributes(names: {'tenant'})
@Component()
class Accounts extends EvaluationContextExtension {
  @override
  String get extensionId => 'accounts';
}
''');
      final twice = [
        for (final problem in problems)
          if (problem.message.contains('too: an expression')) problem,
      ];
      String message(String other) =>
          "'tenant' is given by $other too: an expression that reads it "
          'bare is refused, whatever the order of the beans (the build '
          'fails when it knows both). Read it by the id of the extension it '
          "means (<id>.tenant), listed among the names of the extension's "
          '@SpelContributes.';
      expect(
        [for (final p in twice) p.message],
        unorderedEquals([message('Accounts'), message('Tenants')]),
      );
      expect(twice.any((p) => p.error), isFalse);
    });
  });

  group('a query that reads a name two extensions give', () {
    const tenancy = """
@SpelContributes(names: {'principal', 'tenancy'})
@Component()
class TenantExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'tenancy';
}
""";

    List<Problem> ambiguous(String sql, {String extensions = tenancy}) {
      final (fixture, path) = dataFixture(
        source:
            '''
$dataShopSource
$extensions
abstract interface class NoteRepository
    implements ListCrudRepository<Book, int> {
  @Query("$sql")
  Future<List<Book>> mine();
}
''',
        dependencies: const ['spring_security_core'],
      );
      addTearDown(fixture.dispose);
      return [
        for (final problem in fixture.workspace.problems(path))
          if (problem.message.contains('more than one EvaluationContext'))
            problem,
      ];
    }

    test("bare, Spring Security's and a bean's, is the build's error; "
        'through the id of either it is none', () {
      final problems = ambiguous(
        'select * from {Book} where title = :#{principal}',
      );
      const message =
          "'principal' is given by more than one EvaluationContextExtension: "
          "the extension 'security' and the bean 'tenantExtension' "
          '(TenantExtension). Name the one the expression means by its id '
          "(security.principal or <id>.principal, the bean's id listed in "
          'the names of its @SpelContributes)';
      expect([for (final p in problems) p.message], [message]);
      expect(problems.single.error, isTrue);
      expect(
        ambiguous(
          'select * from {Book} where title = :#{security.principal} '
          'or title = :#{tenancy.principal}',
        ),
        isEmpty,
      );
      expect(
        ambiguous(
          'select * from {Book} where title = :#{principal}',
          extensions: '',
        ),
        isEmpty,
      );
    });
  });

  group('a cached query that reads the current user', () {
    List<Problem> cachedProblems(
      String methods, {
      List<String> dependencies = const ['spring_security_core'],
    }) {
      final (fixture, path) = dataFixture(
        source:
            '''
$dataShopSource
abstract interface class NoteRepository
    implements ListCrudRepository<Book, int> {
$methods
}
''',
        dependencies: dependencies,
      );
      addTearDown(fixture.dispose);
      return [
        for (final problem in fixture.workspace.problems(path))
          if (problem.message.contains('reads the current user')) problem,
      ];
    }

    test("keyed without the user is the build's error, on the annotation; "
        'a key, a key generator or a cache resolver that reads it is '
        'none', () {
      final problems = cachedProblems("""
  @Cacheable('books')
  @Query('select * from {Book} where title = :#{authentication?.name}')
  Future<List<Book>> mine();

  @Caching(cacheable: [Cacheable('visible')])
  @Query("select * from {Book} where :#{hasRole('ADMIN')} or year = :year")
  Future<List<Book>> visible(int year);

  @CachePut('books', key: '#year')
  @Query('select * from {Book} where title = :#{security.principal} and year = :year')
  Future<List<Book>> put(int year);

  @Cacheable('books', key: 'authentication?.name')
  @Query('select * from {Book} where title = :#{authentication?.name}')
  Future<List<Book>> keyed();

  @Cacheable('books', keyGenerator: 'userKeys')
  @Query('select * from {Book} where title = :#{principal}')
  Future<List<Book>> generated();

  @Cacheable('books')
  @Query('select * from {Book} where year = :year')
  Future<List<Book>> byYear(int year);
""");
      String problem(
        String method,
        String names,
        String shown,
        String keyed,
        String key,
      ) =>
          'NoteRepository.$method: its query reads the current user '
          '($names), and $shown keys its entries by $keyed: every user would '
          'get the rows cached for another one. Read the user in the key too '
          '(key: "$key"), or name a keyGenerator or a cacheResolver that '
          'keeps the entries of the users apart';
      const alone = 'the arguments alone';
      expect(
        [for (final p in problems) p.message],
        [
          problem(
            'mine',
            'authentication',
            "@Cacheable('books')",
            alone,
            'authentication?.name',
          ),
          problem(
            'visible',
            'hasRole',
            "@Cacheable('visible')",
            alone,
            "authentication?.name + ':' + #year",
          ),
          problem(
            'put',
            'principal',
            "@CachePut('books')",
            "'#year'",
            "authentication?.name + ':' + #year",
          ),
        ],
      );
      expect(problems.every((p) => p.error), isTrue);
    });

    test("without spring_security_core the names are the missing package's "
        'error alone', () {
      expect(
        cachedProblems('''
  @Cacheable('books')
  @Query('select * from {Book} where title = :#{authentication?.name}')
  Future<List<Book>> mine();
''', dependencies: const []),
        isEmpty,
      );
    });
  });

  group('a member that gives a Future', () {
    test('is an error in method security and in a cache key, as the build '
        'reports it', () {
      final problems = _problems('''
class Shelf {
  Future<int> size() async => 1;

  int get count => 1;
}

@Service()
class Docs {
  Future<String> owner() async => 'ada';

  @PreAuthorize('this.owner() == authentication.name')
  String read() => 'doc';

  @Cacheable('shelves', key: '#shelf.size()')
  String find(Shelf shelf) => 'shelf';

  @Cacheable('counts', key: '#shelf.count')
  String count(Shelf shelf) => 'count';
}
''');
      final asynchronous = [
        for (final problem in problems)
          if (problem.message.contains('cannot wait')) problem,
      ];
      const security =
          "'owner' of Docs gives Future<String>: an expression runs "
          'synchronously and cannot wait for it. Use a synchronous member, '
          'or check it in the method body';
      const cache =
          "'size' of Shelf gives Future<int>: an expression runs "
          'synchronously and cannot wait for it. Use a synchronous member, '
          'or check it in the method body';
      expect(
        [for (final p in asynchronous) p.message],
        unorderedEquals([security, cache]),
      );
      expect(asynchronous.every((p) => p.error), isTrue);
    });

    test('is an error in a query', () {
      final (fixture, path) = dataFixture(
        source:
            '''
$dataShopSource
class Shelf {
  Future<int> size() async => 1;
}

abstract interface class ShelfBooks implements ListCrudRepository<Book, int> {
  @Query('select * from {Book} where year = :#{#shelf.size()}')
  Future<List<Book>> onShelf(Shelf shelf);
}
''',
      );
      addTearDown(fixture.dispose);
      final problems = [
        for (final problem in fixture.workspace.problems(path))
          if (problem.message.contains('cannot wait')) problem,
      ];
      const message =
          "'size' of Shelf gives Future<int>: an expression runs "
          'synchronously and cannot wait for it. Use a synchronous member, '
          'or check it in the method body';
      expect([for (final p in problems) p.message], [message]);
      expect(problems.single.error, isTrue);
    });
  });

  group('#result in a cache annotation', () {
    test('is an error in the key and the condition of @Cacheable, not in '
        'unless or in @CachePut', () {
      final problems = _problems('''
@Service()
class Books {
  @Cacheable('books', key: '#result', condition: '#result != null',
      unless: '#result == null')
  String find(String isbn) => isbn;

  @CachePut('books', key: '#result')
  String save(String isbn) => isbn;
}
''');
      final messages = [
        for (final problem in problems)
          if (problem.message.contains('#result')) problem.message,
      ];
      const key =
          "'#result' has no value in @Cacheable.key: it is evaluated before "
          'the method runs, and the build fails. Read the result in unless.';
      const condition =
          "'#result' has no value in @Cacheable.condition: it is evaluated "
          'before the method runs, and the build fails. Read the result in '
          'unless.';
      expect(messages, [key, condition]);
    });
  });
}
