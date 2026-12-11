// The SpEL of the annotated methods of beans, compiled
// (annotated_method_expressions.dart): what a starter reads from the
// method it calls, as a part declares it for another package's annotation
// (`SpelAttributeIn`: the web part's `@RateLimiter` key on a controller's
// handler, an expression about the request), goes into the method's
// `IntrospectedMethod`; a misspelled name is a build error, all of them in
// one report; `spring.expression.compiler.mode: off` writes no compiled
// expression at all.
import 'package:build/build.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:test/test.dart';

import '../support/placements.dart';
import '../support/spring_builder.dart';

// A build of [source] with the starters; [configuration] is its
// `application.yml`, [pubspec] lets it read the beans of the packages it
// lists.
Future<({bool succeeded, String errors, String output})> _build(
  String source, {
  String? configuration,
  String? pubspec,
}) async {
  final result = await buildPackage({
    'lib/src/beans.dart': scanRoot,
    'lib/src/service.dart': '$starterImports$source',
    'lib/resources/application.yml': ?configuration,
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
  spring_boot_starter_security: any
  spring_security_core: any
''';

void main() {
  group("a @RateLimiter's key on a controller's handler", () {
    test("is compiled with the request as its root, into the handler's "
        'IntrospectedMethod', () async {
      final result = await _build('''
@RestController()
@RateLimiter('100/1m', key: '#{address}')
class Reports {
  @GetMapping('/reports')
  @RateLimiter('10/1m', key: '#{authentication?.name}')
  List<String> list() => const [];

  @PostMapping('/reports')
  @RateLimiter('5/1m', key: "#{path}:#{headers['X-Tenant']}")
  String add() => '';
}
''');
      expect(result.errors, isEmpty);
      for (final code in [
        "CompiledExpression(RateLimiter, r'key', r'authentication?.name'",
        '(input.root as RateLimitKeyRoot).authentication?.name',
        "CompiledExpression(RateLimiter, r'key', r'address'",
        '(input.root as RateLimitKeyRoot).address',
        "CompiledExpression(RateLimiter, r'key', r'path'",
        "CompiledExpression(RateLimiter, r'key', \"headers['X-Tenant']\"",
        "(input.root as RateLimitKeyRoot).headers['X-Tenant']",
      ]) {
        expect(result.output, contains(normalize(code)), reason: code);
      }
    });

    test('the compiled code compiles', () async {
      final errors = await compileErrors({
        'lib/src/service.dart': '''
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

@RestController()
class Reports {
  @GetMapping('/reports')
  @RateLimiter('10/1m', key: "#{authentication?.name ?: address}")
  List<String> list() => const [];
}
''',
      });
      expect(errors, isEmpty);
    });

    test("what is read on the request is the interpreter's: the build "
        'writes no compiled form of it', () async {
      final result = await _build('''
@RestController()
class Reports {
  @GetMapping('/reports')
  @RateLimiter('10/1m', key: '#{request.path}')
  List<String> list() => const [];
}
''');
      expect(result.errors, isEmpty);
      expect(result.output, isNot(contains('CompiledExpression(RateLimiter')));
    });

    test("the proxy's expressions (method security) are not the "
        "handler's", () async {
      final result = await _build('''
@RestController()
class Reports {
  @GetMapping('/reports')
  @PreAuthorize("hasRole('ADMIN')")
  @RateLimiter('10/1m', key: '#{address}')
  List<String> list() => const [];
}
''', pubspec: _pubspec);
      expect(result.errors, isEmpty);
      final method = result.output.substring(
        result.output.indexOf("IntrospectedMethod<Reports>(r'list'"),
      );
      // The method's own list, up to the class's annotations after it.
      final expressions = method.substring(
        method.indexOf('expressions:['),
        method.indexOf('annotations:const[RestController'),
      );
      expect(
        expressions,
        contains(normalize("CompiledExpression(RateLimiter, r'key'")),
      );
      expect(expressions, isNot(contains('PreAuthorize')));
    });

    test('a key of a resolver (user, ip) holds no expression', () async {
      final result = await _build('''
@RestController()
class Reports {
  @GetMapping('/reports')
  @RateLimiter('10/1m', key: 'ip')
  List<String> list() => const [];
}
''');
      expect(result.errors, isEmpty);
      expect(result.output, isNot(contains('CompiledExpression(RateLimiter')));
    });

    test("a misspelled name is a build error with a suggestion, every key's "
        'in one report', () async {
      final result = await _build('''
@RestController()
class Reports {
  @GetMapping('/reports')
  @RateLimiter('10/1m', key: '#{authentication?.nmae}')
  List<String> list() => const [];

  @GetMapping('/reports/{id}')
  @RateLimiter('10/1m', key: '#{adress}')
  String one(@PathVariable() String id) => id;
}
''');
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        allOf(
          contains(
            '@RateLimiter on Reports.list: the key expression '
            '#{authentication?.nmae} is invalid',
          ),
          contains("did you mean 'name'?"),
          contains(
            '@RateLimiter on Reports.one: the key expression #{adress} is '
            'invalid',
          ),
          contains("did you mean 'address'?"),
        ),
      );
    });

    test("the handler's arguments are no variables of the key", () async {
      final result = await _build('''
@RestController()
class Reports {
  @GetMapping('/reports/{id}')
  @RateLimiter('10/1m', key: '#{#id}')
  String one(@PathVariable() String id) => id;
}
''');
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        contains('@RateLimiter on Reports.one: the key expression #{#id}'),
      );
    });

    test("Spring Security's principal does not shadow the request's: the "
        'root keeps its names, and no build error', () async {
      final result = await _build('''
@RestController()
class Reports {
  @GetMapping('/reports')
  @RateLimiter('10/1m', key: '#{principal?.name}')
  List<String> list() => const [];

  @GetMapping('/admin')
  @RateLimiter('10/1m', key: "#{hasRole('ADMIN') ? 'admin' : address}")
  List<String> admin() => const [];
}
''', pubspec: _pubspec);
      expect(result.errors, isEmpty);
      expect(
        result.output,
        contains(normalize('(input.root as RateLimitKeyRoot).principal?.name')),
      );
      // hasRole is the extension's: interpreted.
      expect(
        result.output,
        isNot(
          contains(
            normalize("CompiledExpression(RateLimiter, r'key', \"hasRole"),
          ),
        ),
      );
    });
  });

  group('spring.expression.compiler.mode', () {
    const source = '''
@RestController()
class Reports {
  @GetMapping('/reports')
  @RateLimiter('10/1m', key: '#{address}')
  List<String> list() => const [];
}

@Service()
class Books {
  @Cacheable('books', key: '#isbn')
  String find(String isbn) => isbn;
}
''';

    test('off: the build writes no compiled expression, and still checks '
        'them', () async {
      final result = await _build(
        source,
        configuration: '''
spring:
  expression:
    compiler:
      mode: off
''',
      );
      expect(result.errors, isEmpty);
      expect(result.output, isNot(contains('CompiledExpression(')));
      expect(result.output, isNot(contains(r'_$spel')));

      final misspelled = await _build(
        source.replaceFirst('#{address}', '#{adress}'),
        configuration: 'spring.expression.compiler.mode: off\n',
      );
      expect(misspelled.succeeded, isFalse);
      expect(misspelled.errors, contains("did you mean 'address'?"));
    });

    test('mixed, the default, writes them', () async {
      final result = await _build(
        source,
        configuration: 'spring.expression.compiler.mode: mixed\n',
      );
      expect(result.errors, isEmpty);
      expect(
        result.output,
        allOf(
          contains(normalize("CompiledExpression(RateLimiter, r'key'")),
          contains(normalize("CompiledExpression(Cacheable, r'key'")),
        ),
      );
    });

    test('another value is a build error', () async {
      final result = await _build(
        source,
        configuration: 'spring.expression.compiler.mode: immediate\n',
      );
      expect(result.succeeded, isFalse);
      expect(
        result.errors,
        contains(
          'spring.expression.compiler.mode: "immediate" is no mode of the '
          'build',
        ),
      );
    });
  });

  group("an application's extension bean under bin/", () {
    // An application whose extension is declared in bin/main.dart, and the
    // metadata of the package an earlier build wrote, which lists it with
    // its source as a path (`bin/main.dart`).
    const application = """
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_security_core/spring_security_core.dart';

import 'spring_gen/main.spring.dart';

class Note {
  Note(this.owner, this.title);
  String owner;
  String title;
}

@Component()
class RegionExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'deployment';

  @override
  Map<String, Object?> get properties => {'region': 'eu'};
}

@Service()
class NoteService {
  @Cacheable('notes', key: '#note.titel')
  String titleOf(Note note) => note.title;

  @Cacheable('notes', key: '#result')
  String load(String id) => id;

  @Cacheable('notes', key: 'regoin')
  String inRegion(String id) => id;

  @PreAuthorize('#owner == authentication.nme')
  void rename(String owner) {}

  @PreAuthorize("hasRol('ADMIN')")
  void purge() {}

  @Cacheable('notes', key: 'region + #id')
  String byRegion(String id) => id;
}

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
""";
    const metadata = '''
{
  "version": 1,
  "package": "pkg",
  "properties": [],
  "hints": [],
  "beans": [
    {
      "name": "regionExtension",
      "type": "RegionExtension",
      "types": ["RegionExtension", "EvaluationContextExtension"],
      "source": "bin/main.dart",
      "line": 17
    }
  ]
}
''';
    const pubspec = '''
name: pkg
publish_to: none
environment:
  sdk: ^3.13.0
dependencies:
  spring_core_dart: any
  spring_boot_dart: any
  spring_boot_starter_cache: any
  spring_security_core: any
''';

    for (final (name, files) in [
      ('without the metadata of the package', <String, Object>{}),
      (
        "with the package's metadata listing it",
        <String, Object>{'lib/spring_gen/spring_metadata.json': metadata},
      ),
    ]) {
      test('$name, the build reports every misspelled name', () async {
        final result = await buildPackage({
          'bin/main.dart': application,
          'pubspec.yaml': pubspec,
          ...files,
        }, proxyMode: ProxyMode.all);
        expect(result.succeeded, isFalse);
        expect(
          result.errors.join('\n'),
          allOf([
            contains('NoteService.titleOf'),
            contains("did you mean 'title'?"),
            contains('NoteService.load'),
            contains('NoteService.inRegion'),
            contains("did you mean 'region'?"),
            contains('NoteService.rename'),
            contains("did you mean 'name'?"),
            contains('NoteService.purge'),
            isNot(contains('NoteService.byRegion')),
          ]),
        );
      });
    }
  });

  test('the generated metadata of a module without expressions is the '
      'same', () async {
    final result = await buildPackage({
      'lib/src/beans.dart': scanRoot,
      'lib/src/service.dart': '$starterImports@Service() class Plain {}\n',
    });
    expect(result.errors, isEmpty);
    expect(
      result.readerWriter.testing.readString(
        AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
      ),
      isNot(contains('CompiledExpression(')),
    );
  });
}
