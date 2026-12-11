// The SpEL of the annotations of proxied members, compiled
// (member_expressions.dart): the fields a package declares with
// `@SpelAttribute` (the cache annotations, the method security ones) are
// compiled with the member's types into the functions its
// `MethodSignature` lists; a misspelled name is a build error; the names
// of the application's `EvaluationContextExtension` beans are left to the
// interpreter, and one that would shadow a name of the root is a build
// error.
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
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

    test('identical compiled expressions share one function named after '
        'the expression; another type is another function', () async {
      final result = await _build('''
@Service()
class Books {
  @Cacheable('books', key: '#isbn')
  String find(String isbn) => isbn;

  @CacheEvict('books', key: '#isbn')
  void evict(String isbn) {}

  @Cacheable('numbers', key: '#isbn')
  String byNumber(int isbn) => isbn.toString();
}
''');
      expect(result.errors, isEmpty);
      final output = result.output;
      expect(
        RegExp(r'Object\?_\$spelIsbn\(').allMatches(output),
        hasLength(1),
      );
      expect(
        RegExp(r'Object\?_\$spelIsbn2\(').allMatches(output),
        hasLength(1),
      );
      expect(RegExp(r'_\$spelIsbn\b').allMatches(output), hasLength(3));
      expect(output, isNot(contains(r'_$spelIsbn3')));
    });

    test('the functions are in the part <library>.spring.spel.dart, which '
        'a module without compiled expressions does not get', () async {
      const service = '''
@Service()
class Books {
  @Cacheable('books', key: '#isbn')
  String find(String isbn) => isbn;
}
''';
      final library = AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart');
      final spel = AssetId('pkg', 'lib/spring_gen/src/beans.spring.spel.dart');
      Future<TestBuilderResult> build(String? configuration) => buildPackage({
        'lib/src/beans.dart': scanRoot,
        'lib/src/service.dart': '$starterImports$service',
        'lib/resources/application.yml': ?configuration,
      }, proxyMode: ProxyMode.all);

      final compiled = await build(null);
      expect(compiled.errors, isEmpty);
      final module = normalize(
        compiled.readerWriter.testing.readString(library),
      );
      expect(module, contains(normalize("part 'beans.spring.spel.dart';")));
      expect(module, isNot(contains(r'Object?_$spelIsbn(')));
      final functions = compiled.readerWriter.testing.readString(spel);
      expect(functions, contains("part of 'beans.spring.dart';"));
      expect(
        functions,
        matches(RegExp(r'Object\? _\$spelIsbn\((\w+\.)?SpelInput input\)')),
      );

      final off = await build('spring.expression.compiler.mode: off\n');
      expect(off.errors, isEmpty);
      expect(off.outputs, contains(library));
      expect(off.outputs, isNot(contains(spel)));
      expect(
        off.readerWriter.testing.readString(library),
        isNot(contains('spring.spel.dart')),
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

    test(
      'a name two extensions give builds: the interpreter answers it in '
      "Spring Data's order, and the id one declares reaches it alone",
      () async {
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
        expect(result.errors, isEmpty);
        expect(result.output, isNot(contains('CompiledExpression(Cacheable')));
      },
    );

    test(
      'the names an extension shows in literal code need no declaration: '
      'they are interpreted, and a misspelled one is a build error',
      () async {
        const extension = '''
@Component()
class TimeExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'time';

  @override
  Map<String, Object?> get properties => {'now': 1};

  @override
  Map<String, Object> get functions => {'twice': (int value) => value * 2};
}
''';
        final result = await _build('''
$extension
@Service()
class Books {
  @Cacheable('books', key: "now + '-' + #isbn")
  String find(String isbn) => isbn;

  @Cacheable('books', key: "time.now + twice(1) + '-' + #isbn")
  String findOfTheTime(String isbn) => isbn;
}
''');
        expect(result.errors, isEmpty);
        expect(result.output, isNot(contains('CompiledExpression(Cacheable')));
        expect(result.output, isNot(contains('checkSpelContributions')));
        final typo = await _build('''
$extension
@Service()
class Books {
  @Cacheable('books', key: "noww + '-' + #isbn")
  String find(String isbn) => isbn;
}
''');
        expect(typo.succeeded, isFalse);
        expect(
          typo.errors,
          allOf(contains("No property 'noww'"), contains("did you mean 'now'")),
        );
      },
    );

    test('keys the code cannot show (read from the configuration) need the '
        'declaration; without it every unknown name is interpreted', () async {
      String extension(String annotation) =>
          '''
$annotation
@Component()
class SettingsExtension extends EvaluationContextExtension {
  // Read at run time, as from the configuration.
  static final _settings = <String, Object?>{'region': 'eu'};

  @override
  String get extensionId => 'settings';

  @override
  Map<String, Object?> get properties => _settings;
}
''';
      const books = '''
@Service()
class Books {
  @Cacheable('books', key: "regoin + '-' + #isbn")
  String find(String isbn) => isbn;
}
''';
      final undeclared = await _build('${extension('')}$books');
      expect(undeclared.errors, isEmpty);
      final declared = await _build(
        "${extension("@SpelContributes(names: {'region'})")}$books",
      );
      expect(declared.succeeded, isFalse);
      expect(
        declared.errors,
        allOf(
          contains("No property 'regoin'"),
          contains("did you mean 'region'"),
        ),
      );
    });

    test('a declaration of a name or a variable literal code does not give '
        'is a build error, in one report with the others', () async {
      final result = await _build('''
@SpelContributes(names: {'now', 'today'}, variables: {'limit'})
@Component()
class TimeExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'time';

  @override
  Map<String, Object?> get properties => {'now': 1};
}

@Service()
class Books {
  @Cacheable('books', key: '#isbn +')
  String find(String isbn) => isbn;
}
''');
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        allOf(
          contains(
            '@SpelContributes on TimeExtension declares names its code does '
            'not give: today. Its code gives now, time.',
          ),
          contains(
            '@SpelContributes on TimeExtension declares variables its code '
            'does not set: #limit.',
          ),
          contains("@Cacheable on Books.find: the key expression '#isbn +'"),
        ),
      );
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

    test('a property of the principal, an Object to the build, is read '
        "by its name through the advice's property accessors", () async {
      final result = await _build('''
@Service()
class Boxes {
  @PreAuthorize('principal.username == #owner')
  int open(String owner) => 1;

  @PreAuthorize('principal?.username == #owner')
  int peek(String owner) => 1;
}
''');
      expect(result.errors, isEmpty);
      expect(
        result.output,
        allOf(
          contains(
            normalize(
              'SpelOperations.equals(SpelOperations.futureFree('
              'SpelOperations.synchronous(input.property('
              'SpelOperations.synchronous((input.root as '
              "MethodSecurityExpressionRoot).principal), r'username'))), "
              '(input.arguments[0] as String))',
            ),
          ),
          contains(
            normalize(
              'SpelOperations.equals(SpelOperations.futureFree('
              'SpelOperations.synchronous(input.property('
              'SpelOperations.synchronous((input.root as '
              "MethodSecurityExpressionRoot).principal), r'username', "
              'nullSafe: true))), (input.arguments[0] as String))',
            ),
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
