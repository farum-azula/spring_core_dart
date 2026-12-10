// The extensions of the SpEL of repository queries (Spring Data's
// `EvaluationContextExtension`): a package of an application that reaches
// spring_security_core and the data starter gets spring_security_core's
// glue (the bean securityEvaluationContextExtension), and the build accepts
// and compiles `principal`, `authentication`, `hasRole(...)` and the other
// members of the `@PreAuthorize` root in the `:#{...}` of a `@Query`;
// without spring_security_core such an expression is a build error naming
// it. The packages are the real ones: the generated code must compile
// against them.
//
// What the expressions give at run time is checked in the data starter's
// tests (a fake extension) and spring_security_core's (the real one).
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:spring_core_dart_generator/src/core/builder/spring_builder.dart';
import 'package:spring_core_dart_generator/src/packages.dart';
import 'package:test/test.dart';

import '../support/module_files.dart';
import '../support/real_sources.dart';

const _template =
    'spring_security_core|'
    'lib/src/data/security_evaluation_context_extension.dart.tmpl';

const _scan = r'''
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:pkg/spring_gen/src/beans.spring.dart';

@ComponentScan()
final BeanModule pkgBeans = $pkgBeans;
''';

const _notes = '''
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@Table('notes')
class Note {
  Note({this.id, required this.owner, required this.text});

  @Id()
  int? id;

  String owner;
  String text;
}
''';

String _repository(String methods) =>
    '''
abstract interface class NoteRepository implements ListCrudRepository<Note, int> {
$methods
}
''';

String _pubspec({bool security = true}) => [
  'name: pkg',
  'dependencies:',
  '  spring_boot_starter_data: any',
  if (security) '  spring_security_core: any',
].join('\n');

Future<TestBuilderResult> _build(
  String methods, {
  bool security = true,
  bool template = true,
  String more = '',
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await loadRealPubspecs(readerWriter);
  final own = await loadRealSources(readerWriter, {
    'pkg|pubspec.yaml': _pubspec(security: security),
    'pkg|lib/src/beans.dart': _scan,
    'pkg|lib/src/notes.dart': '$_notes${_repository(methods)}$more',
  });
  if (!template) {
    readerWriter.testing.delete(AssetId.parse(_template));
  }
  return await testBuilder(
    SpringBuilder(generations: packageGenerations, proxyMode: ProxyMode.none),
    own,
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
  );
}

Future<String> _generate(String methods, {String more = ''}) async {
  final result = await _build(methods, more: more);
  expect(result.errors, isEmpty);
  return moduleText(result);
}

Future<String> _errors(
  String methods, {
  bool security = true,
  bool template = true,
}) async {
  final result = await _build(methods, security: security, template: template);
  expect(result.succeeded, isFalse, reason: 'the build should fail');
  return result.errors.join('\n');
}

// The code without the import prefixes and the layout.
String _flat(String code) => code
    .replaceAll(RegExp(r'\b_i\d+\.'), '')
    .replaceAll(RegExp(r'\s'), '')
    .replaceAllMapped(RegExp(r',([)\]}])'), (m) => m[1]!);

const _root =
    "(context.extension(r'security').rootObjectasMethodSecurityExpressionRoot)";

// The methods of [_compiled], each with expressions the build compiles.
const _compiled = r'''
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> mine();

  @Query('select * from notes where :#{hasRole(\'ADMIN\')} or owner = :#{authentication?.name}')
  Future<List<Note>> visible();

  @Query('select * from notes where :#{isAuthenticated()} and :#{!isAnonymous()}')
  Future<List<Note>> signedIn();

  @Query('select * from notes where :#{hasAuthority(\'SCOPE_read\')}')
  Future<List<Note>> readable();

  @Query('select * from notes where owner = :#{security.authentication?.name}')
  Future<List<Note>> byId();

  @Query('select * from notes where owner = :#{#owner ?: authentication?.name}')
  Future<List<Note>> ownedBy(String? owner);
''';

// The methods of expressions the interpreter runs.
const _interpreted = r'''
  @Query('select * from notes where owner = :#{principal.username}')
  Future<List<Note>> byUsername();

  @Query('select * from notes where :#{hasAnyRole(\'ADMIN\', \'EDITOR\')}')
  Future<List<Note>> editable();

  @Query('select * from notes where :#{hasPermission(#id, \'Note\', \'read\')}')
  Future<List<Note>> permitted(int id);
''';

void main() {
  group('with spring_security_core', () {
    late String output;

    setUpAll(() async => output = await _generate('$_compiled$_interpreted'));

    test('the glue is written with the bean of the extension', () {
      expect(output, contains(r'class _$SecurityEvaluationContextExtension'));
      final flat = _flat(output);
      expect(
        flat,
        contains(
          'BeanDefinition<EvaluationContextExtension>('
          "name:r'securityEvaluationContextExtension'",
        ),
      );
      // No handler (spring_security_core's auto-configuration left out):
      // the factory gives null, and there is no extension.
      expect(
        flat,
        contains(
          r'_$securityEvaluationContextExtension('
          'r.optionalDependency<MethodSecurityExpressionHandler>())',
        ),
      );
      expect(
        flat,
        contains(
          'MethodSecurityExpressionHandler?expressionHandler)=>'
          'expressionHandler==null?null:',
        ),
      );
      expect(
        flat,
        contains(
          'ConditionalOnMissingBean.named('
          "r'securityEvaluationContextExtension')",
        ),
      );
      expect(
        flat,
        contains(
          r'class_$SecurityEvaluationContextExtension'
          'extendsSecurityEvaluationContextExtension'
          'implementsEvaluationContextExtension',
        ),
      );
      expect(output, isNot(contains('{{')));
    });

    test('authentication, principal and the root functions compile', () {
      final flat = _flat(output);
      expect(
        flat,
        contains('(arguments,context)=>$_root.authentication?.name'),
      );
      expect(flat, contains("$_root.hasRole('ADMIN')"));
      expect(flat, contains('$_root.isAuthenticated()'));
      expect(flat, contains('!$_root.isAnonymous()'));
      expect(flat, contains("$_root.hasAuthority('SCOPE_read')"));
      // `?:` takes the right side for null and for an empty text too.
      expect(flat, contains("null||''=>$_root.authentication?.name"));
    });

    test('the generated code compiles against the packages', () async {
      final errors = await resolveSources<List<String>>(
        {
          'pkg|pubspec.yaml': _pubspec(),
          'pkg|lib/src/beans.dart': _scan,
          'pkg|lib/src/notes.dart':
              '$_notes${_repository('$_compiled$_interpreted')}',
          ...moduleSources(output),
        },
        (resolver) async {
          final library = await resolver.libraryFor(
            AssetId('pkg', 'lib/spring_gen/src/beans.spring.dart'),
          );
          final result = await moduleErrors(library);
          return [
            if (result case ErrorsResult(:final diagnostics))
              for (final diagnostic in diagnostics)
                if (diagnostic.severity == Severity.error) diagnostic.message,
          ];
        },
        rootPackage: 'pkg',
        resolverFor: 'pkg|lib/spring_gen/src/beans.spring.dart',
        readAllSourcesFromFilesystem: true,
      );
      expect(errors, isEmpty);
    });

    test('an expression the build cannot type is interpreted', () {
      final flat = _flat(output);
      // principal is an Object?; hasAnyRole and hasPermission take any
      // number of arguments.
      for (final method in ['byUsername', 'editable', 'permitted']) {
        expect(
          flat,
          matches(
            RegExp("QueryMethod\\(r'$method',[^;]*expressions:\\[null\\]"),
          ),
          reason: method,
        );
      }
    });

    test('a misspelled member is a build error with a suggestion', () async {
      final message = await _errors(r'''
  @Query('select * from notes where owner = :#{principl}')
  Future<List<Note>> typo();

  @Query('select * from notes where owner = :#{security.principl}')
  Future<List<Note>> typoById();

  @Query('select * from notes where :#{hasRol(\'A\')}')
  Future<List<Note>> typoCall();
''');
      expect(
        message,
        contains(
          'NoteRepository.typo: the expression :#{principl} is invalid: No '
          "property 'principl' on type 'List<Object?>'; did you mean "
          "'principal'?",
        ),
      );
      expect(
        message,
        contains(
          'NoteRepository.typoById: the expression :#{security.principl} is '
          "invalid: No property 'principl' in the extension 'security'; did "
          "you mean 'principal'?",
        ),
      );
      expect(
        message,
        contains(
          "NoteRepository.typoCall: the expression :#{hasRol('A')} is "
          "invalid: No method 'hasRol' on type 'List<Object?>'; did you mean "
          "'hasRole'?",
        ),
      );
    });

    test('a member of a user that may be null needs ?.', () async {
      final message = await _errors('''
  @Query('select * from notes where owner = :#{authentication.name}')
  Future<List<Note>> mine();
''');
      expect(
        message,
        contains(
          'NoteRepository.mine: the expression :#{authentication.name} is '
          "invalid: Cannot read property 'name' on Authentication?, which can "
          'be null: use ?.',
        ),
      );
    });

    test("an extension of the application's own leaves its names to the "
        'interpreter', () async {
      final output = await _generate(
        r'''
  @Query('select * from notes where owner = :#{owner} or :#{hasRole(\'ADMIN\')}')
  Future<List<Note>> ofTheDay();
''',
        more: '''

@Component()
class OwnerExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'owner';

  @override
  Map<String, Object?> get properties => {'owner': 'ada'};
}
''',
      );
      // `owner` is the application's extension's: interpreted;
      // `hasRole` is still Spring Security's.
      expect(
        _flat(output),
        contains(
          "expressions:[null,(arguments,context)=>$_root.hasRole('ADMIN')]",
        ),
      );
    });
  });

  group('without spring_security_core', () {
    test('a name of the security extension is a build error naming the '
        'package', () async {
      final message = await _errors(r'''
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> mine();

  @Query('select * from notes where :#{hasRole(\'ADMIN\')}')
  Future<List<Note>> admin();

  @Query('select * from notes where owner = :#{security.principal}')
  Future<List<Note>> byId();
''', security: false);
      for (final (method, expression, name) in [
        ('mine', 'authentication?.name', 'authentication'),
        ('admin', "hasRole('ADMIN')", 'hasRole'),
        ('byId', 'security.principal', 'security'),
      ]) {
        expect(
          message,
          contains(
            'NoteRepository.$method: the expression :#{$expression} is '
            "invalid: '$name' is Spring Security's: its "
            'SecurityEvaluationContextExtension gives query expressions '
            'authentication, principal and the functions of @PreAuthorize. '
            'Add spring_security_core to the dependencies of the package '
            '(spring_boot_starter_security brings it)',
          ),
          reason: method,
        );
      }
    });

    test('no glue is written', () async {
      final result = await _build('''
  @Query('select * from notes where owner = :owner')
  Future<List<Note>> byOwner(String owner);
''', security: false);
      expect(result.errors, isEmpty);
      expect(
        moduleText(result),
        isNot(contains('securityEvaluationContextExtension')),
      );
    });
  });

  test('without the template, the extension is not known', () async {
    final message = await _errors('''
  @Query('select * from notes where owner = :#{principal}')
  Future<List<Note>> mine();
''', template: false);
    expect(message, contains("invalid: 'principal' is Spring Security's"));
  });
}
