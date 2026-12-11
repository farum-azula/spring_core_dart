// The extensions of the SpEL of repository queries (spring_core_dart's
// `EvaluationContextExtension`): an application that reaches
// spring_security_core has its bean securityEvaluationContextExtension
// (registered by its auto-configuration), and the build accepts and
// compiles `principal`, `authentication`, `hasRole(...)` and the other
// members of the `@PreAuthorize` root in the `:#{...}` of a `@Query`, and
// lists the extension's id for the startup checks; without
// spring_security_core such an expression is a build error naming it. The
// names of the application's own extensions are interpreted: those it
// declares with `@SpelContributes`, or every unknown bare name when it
// declares nothing. A name two extensions give is a build error naming
// both: which one an expression reads must not depend on the order of the
// beans, and its id reaches each. A query that reads the current user,
// cached with a key that does not, is a build error too: every user would
// get the rows cached for another one. The packages are the real ones: the
// generated code must compile against them.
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

const _cacheImport =
    "import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';\n";

String _pubspec({bool security = true, bool cache = false}) => [
  'name: pkg',
  'dependencies:',
  '  spring_boot_starter_data: any',
  if (security) '  spring_security_core: any',
  if (cache) '  spring_boot_starter_cache: any',
].join('\n');

Future<TestBuilderResult> _build(
  String methods, {
  bool security = true,
  bool cache = false,
  String more = '',
}) async {
  final readerWriter = TestReaderWriter(
    rootPackage: 'pkg',
    flattenOutput: true,
  );
  await loadRealPubspecs(readerWriter);
  final own = await loadRealSources(readerWriter, {
    'pkg|pubspec.yaml': _pubspec(security: security, cache: cache),
    'pkg|lib/src/beans.dart': _scan,
    'pkg|lib/src/notes.dart':
        '${cache ? _cacheImport : ''}$_notes${_repository(methods)}$more',
  });
  return await testBuilder(
    SpringBuilder(generations: packageGenerations, proxyMode: ProxyMode.none),
    own,
    rootPackage: 'pkg',
    readerWriter: readerWriter,
    flattenOutput: true,
  );
}

Future<String> _generate(
  String methods, {
  bool cache = false,
  String more = '',
}) async {
  final result = await _build(methods, cache: cache, more: more);
  expect(result.errors, isEmpty);
  return moduleText(result);
}

Future<String> _errors(
  String methods, {
  bool security = true,
  bool cache = false,
  String more = '',
}) async {
  final result = await _build(
    methods,
    security: security,
    cache: cache,
    more: more,
  );
  expect(result.succeeded, isFalse, reason: 'the build should fail');
  return result.errors.join('\n');
}

// The code without the import prefixes and the layout.
String _flat(String code) => code
    .replaceAll(RegExp(r'\b_i\d+\.'), '')
    .replaceAll(RegExp(r'\s'), '')
    .replaceAllMapped(RegExp(r',([)\]}])'), (m) => m[1]!);

// The root of the security extension, read for [name] (with [more] the
// rest of the call: `,arguments:1`, `,qualified:true`).
String _root(String name, [String more = '']) =>
    "(input.extensionFor(r'$name',r'security'$more).rootObject"
    'asMethodSecurityExpressionRoot)';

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

  @Query('select * from notes where owner = :#{principal.username}')
  Future<List<Note>> byUsername();

  @Query('select * from notes where owner = :#{authentication?.name} or :#{#owner == authentication?.name}')
  Future<List<Note>> again(String owner);
''';

// The methods of expressions the interpreter runs.
const _interpreted = r'''
  @Query('select * from notes where :#{hasAnyRole(\'ADMIN\', \'EDITOR\')}')
  Future<List<Note>> editable();

  @Query('select * from notes where :#{hasPermission(#id, \'Note\', \'read\')}')
  Future<List<Note>> permitted(int id);
''';

void main() {
  group('with spring_security_core', () {
    late String output;

    setUpAll(() async => output = await _generate('$_compiled$_interpreted'));

    test("no glue: the bean is spring_security_core's, and each method "
        'lists the ids its compiled expressions read', () {
      final flat = _flat(output);
      expect(
        flat,
        isNot(contains("name:r'securityEvaluationContextExtension'")),
      );
      expect(output, isNot(contains(r'_$SecurityEvaluationContextExtension')));
      expect(
        flat,
        matches(
          RegExp(
            r"QueryMethod\(r'mine',[^;]*extensionIds:const\{r'security'\}",
          ),
        ),
      );
      // An interpreted expression reads no extension the startup checks
      // must find.
      expect(
        flat,
        isNot(matches(RegExp(r"QueryMethod\(r'editable',[^;]*extensionIds"))),
      );
    });

    test('authentication, principal and the root functions compile', () {
      final flat = _flat(output);
      final authentication = _root('authentication');
      expect(
        flat,
        contains('(SpelInputinput)=>$authentication.authentication?.name'),
      );
      expect(
        flat,
        contains("${_root('hasRole', ',arguments:1')}.hasRole('ADMIN')"),
      );
      expect(
        flat,
        contains(
          '${_root('isAuthenticated', ',arguments:0')}.isAuthenticated()',
        ),
      );
      expect(
        flat,
        contains('!${_root('isAnonymous', ',arguments:0')}.isAnonymous()'),
      );
      expect(
        flat,
        contains(
          "${_root('hasAuthority', ',arguments:1')}.hasAuthority('SCOPE_read')",
        ),
      );
      // Read through the id: only the extension's own name comes first.
      expect(
        flat,
        contains(
          "${_root('authentication', ',qualified:true')}.authentication?.name",
        ),
      );
      // The principal is an Object: its username is read at run time as
      // the interpreter reads it.
      expect(
        flat,
        contains(
          'SpelInputinput)=>SpelOperations.synchronous(input.property('
          "SpelOperations.synchronous(${_root('principal')}.principal),"
          "r'username'))",
        ),
      );
      // One function for one expression, wherever it is.
      expect(
        RegExp(r'Object\?_\$spelAuthenticationName\(').allMatches(flat),
        hasLength(1),
      );
      expect(
        flat,
        matches(
          RegExp(
            r"QueryMethod\(r'again',[^;]*expressions:\[_\$spelAuthenticationName,",
          ),
        ),
      );
      // `?:` takes the right side for null and for an empty text too.
      expect(flat, contains("null||''=>$authentication.authentication?.name"));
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
      // hasAnyRole and hasPermission take any number of arguments.
      for (final method in ['editable', 'permitted']) {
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

    test('a member of a user that may be null is read with a null check, '
        "and a call without a user is the interpreter's", () async {
      final output = await _generate('''
  @Query('select * from notes where owner = :#{authentication.name}')
  Future<List<Note>> mine();
''');
      expect(
        _flat(output),
        contains(
          '(SpelInputinput)=>${_root('authentication')}.authentication!.name',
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
  String get extensionId => 'owners';

  @override
  Map<String, Object?> get properties => {'owner': 'ada'};
}
''',
      );
      // `owner` is the application's extension's: interpreted;
      // `hasRole` is still Spring Security's.
      expect(
        _flat(output),
        allOf(
          contains(r'expressions:[null,_$spelHasRoleAdmin]'),
          contains(
            r'Object?_$spelHasRoleAdmin(SpelInputinput)=>'
            "${_root('hasRole', ',arguments:1')}.hasRole('ADMIN')",
          ),
        ),
      );
    });

    test(
      'the names an extension declares are interpreted, a misspelled one '
      'is still a build error, and the start checks the declaration',
      () async {
        const extension = """

@SpelContributes(names: {'owner'})
@Component()
class OwnerExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'owners';

  @override
  Map<String, Object?> get properties => {'owner': 'ada'};
}
""";
        final output = await _generate('''
  @Query('select * from notes where owner = :#{owner}')
  Future<List<Note>> ofTheDay();
''', more: extension);
        final flat = _flat(output);
        expect(
          flat,
          matches(
            RegExp(r"QueryMethod\(r'ofTheDay',[^;]*expressions:\[null\]"),
          ),
        );
        expect(
          flat,
          contains(
            'checkSpelContributions(OwnerExtension(),'
            "constSpelContributes(names:{r'owner'}))",
          ),
        );
        final message = await _errors('''
  @Query('select * from notes where owner = :#{ownr}')
  Future<List<Note>> typo();
''', more: extension);
        expect(
          message,
          contains(
            'NoteRepository.typo: the expression :#{ownr} is invalid: No '
            "property 'ownr' on type 'List<Object?>'",
          ),
        );
      },
    );

    test('an extension whose customize declares nothing leaves every unknown '
        'name to the interpreter', () async {
      final output = await _generate(
        '''
  @Query('select * from notes where owner = :#{#owner.handle}')
  Future<List<Note>> byHandle(Note owner);
''',
        more: '''

@Component()
class HandleExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'handle';

  @override
  void customize(StandardEvaluationContext context) {}
}
''',
      );
      expect(
        _flat(output),
        matches(
          RegExp(r"QueryMethod\(r'byHandle',[^;]*expressions:\[null\]"),
        ),
      );
    });

    group('a name two extensions give', () {
      // The application's extension gives `principal` too, and declares
      // its id to be read as `tenant.principal`.
      const tenant = """

@SpelContributes(names: {'principal', 'tenant'})
@Component()
class TenantExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'tenant';

  @override
  Map<String, Object?> get properties => {'principal': 'acme'};
}
""";

      test('builds, whatever reads it: the interpreter answers it, in '
          "Spring Data's order", () async {
        final output = await _generate('''
  @Query('select * from notes where owner = :#{principal}')
  Future<List<Note>> mine();

  @Query('select * from notes where owner = :#{#owner ?: principal}')
  Future<List<Note>> ownedBy(String? owner);
''', more: tenant);
        final flat = _flat(output);
        for (final method in ['mine', 'ownedBy']) {
          expect(
            flat,
            matches(
              RegExp("QueryMethod\\(r'$method',[^;]*expressions:\\[null\\]"),
            ),
            reason: method,
          );
        }
      });

      test('read through the id of either extension builds: the build '
          "compiles Spring Security's, the interpreter reads the "
          "application's", () async {
        final output = await _generate('''
  @Query('select * from notes where owner = :#{security.principal}')
  Future<List<Note>> mine();

  @Query('select * from notes where owner = :#{tenant.principal}')
  Future<List<Note>> ofTheTenant();

  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> named();
''', more: tenant);
        final flat = _flat(output);
        expect(
          flat,
          contains(
            '(SpelInputinput)=>SpelOperations.synchronous('
            "${_root('principal', ',qualified:true')}.principal)",
          ),
        );
        expect(
          flat,
          contains(
            '(SpelInputinput)=>${_root('authentication')}.authentication?.name',
          ),
        );
        expect(
          flat,
          matches(
            RegExp(r"QueryMethod\(r'ofTheTenant',[^;]*expressions:\[null\]"),
          ),
        );
      });

      test('by two extensions of the application builds: the interpreter '
          'answers it', () async {
        final output = await _generate(
          '''
  @Query('select * from notes where owner = :#{owner}')
  Future<List<Note>> ofTheDay();

  @Query('select * from notes where owner = :#{owners.owner}')
  Future<List<Note>> ofTheOwners();
''',
          more: """

@SpelContributes(names: {'owner', 'owners'})
@Component()
class OwnerExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'owners';

  @override
  Map<String, Object?> get properties => {'owner': 'ada'};
}

@SpelContributes(names: {'owner'})
@Component()
class OtherOwnerExtension extends EvaluationContextExtension {
  @override
  String get extensionId => 'others';

  @override
  Map<String, Object?> get properties => {'owner': 'bob'};
}
""",
        );
        final flat = _flat(output);
        for (final method in ['ofTheDay', 'ofTheOwners']) {
          expect(
            flat,
            matches(
              RegExp("QueryMethod\\(r'$method',[^;]*expressions:\\[null\\]"),
            ),
            reason: method,
          );
        }
      });
    });
  });

  group('a cached query that reads the current user', () {
    test('keyed by the arguments alone, or by a key that does not read the '
        'user, is a build error with the key to write', () async {
      final message = await _errors(r'''
  @Cacheable('notes')
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> findMine();

  @Cacheable('notes')
  @Query('select * from notes where owner = :#{principal.username} and id = :id')
  Future<List<Note>> findMineById(int id);

  @CachePut('notes', key: '#owner')
  @Query('select * from notes where owner = :#{#owner ?: authentication?.name}')
  Future<List<Note>> ownedBy(String? owner);

  @Cacheable('notes', key: "hasRole('ADMIN')")
  @Query('select * from notes where owner = :#{security.principal}')
  Future<List<Note>> byRoleKey();

  @Caching(cacheable: [Cacheable('visible')])
  @Query('select * from notes where :#{hasRole(\'ADMIN\')} or owner = :owner')
  Future<List<Note>> visible(String owner);
''', cache: true);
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
      for (final expected in [
        problem(
          'findMine',
          'authentication',
          "@Cacheable('notes')",
          alone,
          'authentication?.name',
        ),
        problem(
          'findMineById',
          'principal',
          "@Cacheable('notes')",
          alone,
          "authentication?.name + ':' + #id",
        ),
        problem(
          'ownedBy',
          'authentication',
          "@CachePut('notes')",
          "'#owner'",
          "authentication?.name + ':' + #owner",
        ),
        problem(
          'byRoleKey',
          'principal',
          "@Cacheable('notes')",
          "'hasRole('ADMIN')'",
          'authentication?.name',
        ),
        problem(
          'visible',
          'hasRole',
          "@Cacheable('visible')",
          alone,
          "authentication?.name + ':' + #owner",
        ),
      ]) {
        expect(message, contains(expected));
      }
    });

    test('keyed by the user, or left to a keyGenerator or a cacheResolver, '
        'builds', () async {
      final result = await _build(r'''
  @Cacheable('notes', key: 'authentication?.name')
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> findMine();

  @Cacheable('notes', key: "principal.username + ':' + #id")
  @Query('select * from notes where owner = :#{principal.username} and id = :id')
  Future<List<Note>> findMineById(int id);

  @Cacheable('notes', key: 'security.authentication?.name')
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> byId();

  @Cacheable('visible', key: "hasRole('ADMIN')")
  @Query('select * from notes where :#{hasRole(\'ADMIN\')}')
  Future<List<Note>> visible();

  @Cacheable('notes', keyGenerator: 'userKeys')
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> generated();

  @Cacheable('notes', cacheResolver: 'userCaches')
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> resolved();

  @Cacheable('notes')
  @Query('select * from notes where owner = :owner')
  Future<List<Note>> byOwner(String owner);

  // An eviction reads no entry.
  @CacheEvict('notes', allEntries: true)
  @Modifying()
  @Query('delete from notes where owner = :#{authentication?.name}')
  Future<void> deleteMine();
''', cache: true);
      expect(result.errors, isEmpty);
    });

    test("the interface's @CacheConfig with a keyGenerator decides for its "
        'methods; one without decides nothing', () async {
      Future<TestBuilderResult> build(String config) => _build(
        '''
  @Query('select * from notes where owner = :owner')
  Future<List<Note>> byOwner(String owner);
''',
        cache: true,
        more:
            '''

$config
abstract interface class OtherNoteRepository implements ListCrudRepository<Note, int> {
  @Cacheable()
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> findMine();
}
''',
      );
      final configured = await build(
        "@CacheConfig(cacheNames: ['notes'], keyGenerator: 'userKeys')",
      );
      expect(configured.errors, isEmpty);
      final named = await build("@CacheConfig(cacheNames: ['notes'])");
      expect(
        named.errors.join('\n'),
        contains(
          'OtherNoteRepository.findMine: its query reads the current user '
          '(authentication)',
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

    test('a query without expressions builds', () async {
      final result = await _build('''
  @Query('select * from notes where owner = :owner')
  Future<List<Note>> byOwner(String owner);
''', security: false);
      expect(result.errors, isEmpty);
      expect(moduleText(result), isNot(contains('extensionIds')));
    });
  });
}
