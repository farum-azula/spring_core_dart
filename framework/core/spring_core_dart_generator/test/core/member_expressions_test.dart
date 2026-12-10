// The SpEL of the annotations of proxied members, compiled
// (member_expressions.dart): the fields a package declares with
// `@SpelAttribute` (the cache annotations, the method security ones) are
// compiled with the member's types into the functions its
// `MethodSignature` lists; a misspelled name is a build error; the names
// of the application's `EvaluationContextExtension` beans are left to the
// interpreter, and one that would shadow a name of the root is a build
// error.
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:test/test.dart';

import '../support/placements.dart';
import '../support/spring_builder.dart';

// A build of [source] with the starters, in `pkg`'s scanned directory;
// with [pubspec], the build reads the beans of the packages it lists.
Future<({bool succeeded, String errors, String output})> _build(
  String source, {
  String? pubspec,
}) async {
  final result = await buildPackage({
    'lib/src/beans.dart': scanRoot,
    'lib/src/service.dart': '$starterImports$source',
    'pubspec.yaml': ?pubspec,
  }, proxyMode: ProxyMode.all);
  return (
    succeeded: result.succeeded,
    errors: result.errors.join('\n'),
    output: result.succeeded ? normalize(moduleText(result)) : '',
  );
}

// A package that lists the starters it imports: the build knows the
// EvaluationContextExtension beans they register (Spring Security's).
const _pubspec = '''
name: pkg
publish_to: none
environment:
  sdk: ^3.13.0
dependencies:
  spring_core_dart: any
  spring_boot_starter_web: any
  spring_boot_starter_data: any
  spring_boot_starter_cache: any
  spring_boot_starter_security: any
  spring_security_core: any
  spring_boot_starter_scheduling: any
  spring_boot_starter_restclient: any
  spring_boot_starter_websocket: any
  spring_boot_actuator: any
  spring_boot_starter_supabase: any
  spring_boot_starter_ai: any
''';

const _book = '''
@Introspected()
class Book {
  Book(this.isbn, this.title);
  final String isbn;
  final String title;
}
''';

void main() {
  group('the cache annotations', () {
    test('are compiled with the types of the method', () async {
      final result = await _build('''
$_book
@Service()
class Books {
  String get prefix => 'p';

  @Cacheable('books', key: "#isbn + '-' + methodName",
      condition: '#isbn.length == 13', unless: '#result == null')
  Book? find(String isbn) => null;

  @CachePut('books', key: '#result.isbn')
  Book save(Book book) => book;

  @CacheEvict('books', key: "target.prefix + #p0")
  void delete(String isbn) {}
}
''');
      expect(result.errors, isEmpty);
      final output = result.output;
      const keyCode =
          'SpelOperations.concat(SpelOperations.concat('
          "(input.arguments[0] as String), '-'), "
          '(input.root as CacheExpressionRoot).methodName)';
      const evictCode =
          'SpelOperations.concat((input.target as Books).prefix, '
          '(input.arguments[0] as String))';
      for (final code in [
        "CompiledExpression(Cacheable, r'key', \"#isbn + '-' + methodName\"",
        "CompiledExpression(Cacheable, r'condition', r'#isbn.length == 13'",
        "CompiledExpression(Cacheable, r'unless', r'#result == null'",
        "CompiledExpression(CachePut, r'key', r'#result.isbn'",
        "CompiledExpression(CacheEvict, r'key', r'target.prefix + #p0'",
        keyCode,
        '(input.arguments[0] as String).length == 13',
        '(input.result as Book?) == null',
        '(input.result as Book).isbn',
        evictCode,
      ]) {
        expect(output, contains(normalize(code)), reason: code);
      }
    });

    test('the compiled code compiles', () async {
      final errors = await compileErrors({
        'lib/src/service.dart':
            '''
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
$_book
@Service()
class Books {
  @Cacheable('books', key: "#isbn + '-' + methodName + caches[0]",
      unless: '#result?.title == null')
  Future<Book?> find(String isbn) async => null;
}
''',
      });
      expect(errors, isEmpty);
    });

    test('a misspelled name is a build error with a suggestion', () async {
      final result = await _build('''
$_book
@Service()
class Books {
  @Cacheable('books', key: '#book.titel')
  Book find(Book book) => book;
}
''');
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        allOf(
          contains(
            "@Cacheable on Books.find: the key expression '#book.titel'",
          ),
          contains("did you mean 'title'?"),
        ),
      );
    });

    test('#result where the call has not run yet is a build error', () async {
      final result = await _build('''
@Service()
class Books {
  @Cacheable('books', key: '#result')
  String find(String isbn) => isbn;
}
''');
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        contains("@Cacheable on Books.find: the key expression '#result'"),
      );
    });

    test('a syntax error is reported once', () async {
      final result = await _build('''
@Service()
class Books {
  @Cacheable('books', key: '#isbn +')
  String find(String isbn) => isbn;
}
''');
      expect(result.succeeded, isFalse);
      expect(
        "@Cacheable on Books.find: the key expression '#isbn +'".allMatches(
          result.errors,
        ),
        hasLength(1),
        reason: result.errors,
      );
    });

    test('the names of an extension are interpreted, and its declaration is '
        'checked when it is made', () async {
      const source = '''
@SpelContributes(names: {'tenant'})
@Component()
class Tenants extends EvaluationContextExtension {
  @override
  String get extensionId => 'tenants';

  @override
  Map<String, Object?> get properties => {'tenant': 'acme'};
}

@Service()
class Books {
  @Cacheable('books', key: "tenant + '-' + #isbn")
  String find(String isbn) => isbn;
}
''';
      final result = await _build(source);
      expect(result.errors, isEmpty);
      // Interpreted: no compiled function for the key.
      expect(result.output, isNot(contains('CompiledExpression(Cacheable')));
      // The declaration is checked when the bean is made.
      expect(
        result.output,
        contains(
          normalize(
            'checkSpelContributions(Tenants(), '
            "const SpelContributes(names: {r'tenant'}))",
          ),
        ),
      );
    });

    test('a name two extensions give is a build error naming both; the id '
        'one declares reaches it alone', () async {
      final result = await _build('''
@SpelContributes(names: {'tenant', 'tenants'})
@Component()
class Tenants extends EvaluationContextExtension {
  @override
  String get extensionId => 'tenants';

  @override
  Map<String, Object?> get properties => {'tenant': 'acme'};
}

@SpelContributes(names: {'tenant'})
@Component()
class Accounts extends EvaluationContextExtension {
  @override
  String get extensionId => 'accounts';

  @override
  Map<String, Object?> get properties => {'tenant': 'other'};
}

@Service()
class Books {
  @Cacheable('books', key: "tenant + '-' + #isbn")
  String find(String isbn) => isbn;

  @Cacheable('books', key: "tenants.tenant + '-' + #isbn")
  String findOfTheTenants(String isbn) => isbn;
}
''');
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        allOf(
          contains("@Cacheable on Books.find: the key expression 'tenant + "),
          contains(
            "'tenant' is given by more than one EvaluationContextExtension: "
            "the bean 'tenants' (Tenants) and the bean 'accounts' (Accounts). "
            'Name the one the expression means by its id (<id>.tenant, the '
            "bean's id listed in the names of its @SpelContributes)",
          ),
        ),
      );
      expect(result.errors, isNot(contains('Books.findOfTheTenants')));
    });

    test("Spring Security's names are the interpreter's in a key: a cached "
        'call keyed by the user who makes it builds', () async {
      final result = await _build('''
@Service()
class Notes {
  @Cacheable('notes', key: 'authentication?.name')
  List<String> mine() => const [];

  @Cacheable('notes', key: "principal.username + ':' + #id",
      condition: "hasRole('USER')", unless: '#result.isEmpty')
  List<String> mineById(int id) => const [];
}
''', pubspec: _pubspec);
      expect(result.errors, isEmpty);
      // The keys read the extension's names: interpreted, with the
      // extensions applied; `#result.isEmpty` compiles.
      expect(
        result.output,
        isNot(contains(normalize("CompiledExpression(Cacheable, r'key'"))),
      );
      expect(
        result.output,
        contains(normalize("CompiledExpression(Cacheable, r'unless'")),
      );
    });

    test(
      'an extension that shadows a name of the root is a build error',
      () async {
        final result = await _build('''
@SpelContributes(names: {'methodName'})
@Component()
class Methods extends EvaluationContextExtension {
  @override
  String get extensionId => 'methods';

  @override
  Map<String, Object?> get properties => {'methodName': 'x'};
}

@Service()
class Books {
  @Cacheable('books', key: '#isbn')
  String find(String isbn) => isbn;
}
''');
        expect(result.succeeded, isFalse);
        expect(
          result.errors,
          allOf(
            contains(
              "gives the name 'methodName' to the expressions of "
              '@Cacheable.key',
            ),
            contains('an EvaluationContextExtension must not shadow it'),
          ),
        );
      },
    );
  });

  group('method security', () {
    test('compiles the expressions of @PreAuthorize', () async {
      final result = await _build('''
@Service()
class Orders {
  @PreAuthorize("hasRole('ADMIN') and #id > 0")
  int find(int id) => id;
}
''');
      expect(result.errors, isEmpty);
      expect(
        result.output,
        contains(normalize("CompiledExpression(PreAuthorize, r'value'")),
      );
      expect(
        result.output,
        contains(
          normalize(
            "(input.root as MethodSecurityExpressionRoot).hasRole('ADMIN') && "
            '(input.arguments[0] as int).compareTo(0) > 0',
          ),
        ),
      );
    });

    test('an extension that declares a name of Spring Security is a build '
        'error', () async {
      final result = await _build('''
@SpelContributes(names: {'hasRole'})
@Component()
class Roles extends EvaluationContextExtension {
  @override
  String get extensionId => 'roles';

  @override
  Map<String, Object> get functions => {'hasRole': (String role) => true};
}

@Service()
class Orders {
  @PreAuthorize("hasRole('ADMIN')")
  int find(int id) => id;
}
''');
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        allOf(
          contains(
            "gives the name 'hasRole' to the expressions of "
            '@PreAuthorize.value',
          ),
          contains('must not shadow it'),
        ),
      );
    });

    test('an extension that declares nothing leaves unknown bare names to '
        'the interpreter, not a typo of a member', () async {
      const extension = '''
@Component()
class Tenants extends EvaluationContextExtension {
  @override
  String get extensionId => 'tenants';

  @override
  Map<String, Object?> get properties => {'tenant': 'acme'};
}
''';
      final open = await _build('''
$extension
@Service()
class Orders {
  @PreAuthorize("tenant == 'acme'")
  int find(int id) => id;
}
''');
      expect(open.errors, isEmpty);
      final typo = await _build('''
$extension
$_book
@Service()
class Orders {
  @PreAuthorize("#book.titel == 'x'")
  int find(Book book) => 1;
}
''');
      expect(typo.succeeded, isFalse);
      expect(typo.errors, contains("did you mean 'title'?"));
    });
  });
}
