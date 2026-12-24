// Where the method security annotations and the security web arguments
// may go (SecurityGeneration.placements): where no proxy runs them the
// method would run unchecked, for anyone, so the build fails.
import 'package:build/build.dart';
import 'package:spring_core_dart_generator/src/core/beans/bean_scanner.dart';
import 'package:test/test.dart';

import '../support/placements.dart';
import '../support/spring_builder.dart';

// Why the build refuses a member that gives a Future in an expression.
const _cannotWait = 'an expression runs synchronously and cannot wait for it';

void main() {
  test('this on a client: the interface is described', () async {
    final result = await buildPackage({
      'lib/src/beans.dart': scanRoot,
      'lib/src/service.dart':
          "$starterImports@HttpExchange('/svc') "
          'abstract interface class Api { '
          "@PreAuthorize('this != null') @GetExchange('/a') "
          "Future<String> a(); @GetExchange('/p') Future<String> ping(); } "
          '@Configuration() @ImportHttpServices(types: [Api]) '
          'class Clients {}',
    }, proxyMode: ProxyMode.all);
    expect(result.errors, isEmpty);
    expect(
      result.readerWriter.testing.readString(
        AssetId('pkg', 'lib/spring_gen/src/beans.spring.introspection.dart'),
      ),
      contains(RegExp(r'Introspection<(\w+\.)?Api>')),
    );
  });

  // What `this` reads is compiled with the bean's type: a member that gives
  // a Future (an expression cannot wait for it, and the run time refuses
  // it), and one the type does not have, fail the build, all in one report.
  group('this reads', () {
    misplacedCases({
      'on a client, a call that gives a Future and a member it lacks': (
        "@HttpExchange('/svc') abstract interface class Api { "
            "@PreAuthorize('this.ping() != null') @GetExchange('/a') "
            'Future<String> a(); '
            "@PreAuthorize('this.nothing == 1') @GetExchange('/b') "
            'Future<String> b(); '
            "@GetExchange('/p') Future<String> ping(); } "
            '@Configuration() @ImportHttpServices(types: [Api]) '
            'class Clients {}',
        [
          "'ping' of Api gives Future<String>: $_cannotWait",
          "No property 'nothing' on type 'Api'",
        ],
      ),
      'on a repository, an inherited call that gives a Future and a member '
          'it lacks': (
        "@Table('docs') class Doc { Doc({this.id, required this.owner}); "
            '@Id() int? id; String owner; }\n'
            '@Repository() abstract interface class DocRepository '
            'implements ListCrudRepository<Doc, int> { '
            "@PreAuthorize('this.count() != null') "
            'Future<int> countByOwner(String owner); '
            "@PreAuthorize('this.nothing == 1') "
            'Future<List<Doc>> findByOwner(String owner); }',
        [
          "'count' of DocRepository gives Future<int>: $_cannotWait",
          "No property 'nothing' on type 'DocRepository'",
        ],
      ),
    });
  });

  group('misplaced', () {
    misplacedCases({
      'on a private method': (
        "@Service() class Admin { @PreAuthorize('false') void _wipe() {} "
            'void call() => _wipe(); }',
        [
          '@PreAuthorize on Admin._wipe: a private member',
          'the method would run unchecked, for anyone',
        ],
      ),
      'on a method of a @Configuration class': (
        "@Configuration() class Admin { @PreAuthorize('hasRole(\"ADMIN\")') "
            'void wipe() {} }',
        ['@PreAuthorize on Admin.wipe, a @Configuration class'],
      ),
      'on a @Bean method': (
        'class Vault {}\n'
            "@Configuration() class C { @Bean() @Secured(['ADMIN']) Vault "
            'vault() => Vault(); }',
        ['@Secured on the @Bean method C.vault'],
      ),
      'on a field': (
        "@Service() class S { @PostAuthorize('true') int count = 0; }",
        ['@PostAuthorize on the field S.count'],
      ),
      'on an operator (MS-2)': (
        "@Service() class S { @PreAuthorize('true') int operator [](int i) "
            '=> i; }',
        ['@PreAuthorize on the operator S.[]'],
      ),
      'on a class that is no bean': (
        "@PreAuthorize('true') class Plain { void run() {} }",
        ['@PreAuthorize on class Plain, and Plain is no bean'],
      ),
      'a principal off a handler': (
        '@Service() class S { void run(@AuthenticationPrincipal() Object? '
            'me) {} }',
        ['@AuthenticationPrincipal on parameter me of S.run: only a handler'],
      ),
    });
  });

  // The JSR-250 annotations are advice like @Secured: where no proxy runs
  // them, the build fails rather than leave the method open.
  group('JSR-250 misplaced', () {
    misplacedCases({
      '@RolesAllowed on a private method': (
        "@Service() class Admin { @RolesAllowed(['ADMIN']) void _wipe() {} "
            'void call() => _wipe(); }',
        [
          '@RolesAllowed on Admin._wipe: a private member',
          'the method would run unchecked, for anyone',
        ],
      ),
      '@DenyAll on a static method': (
        '@Service() class Admin { @DenyAll() static void wipe() {} }',
        ['@DenyAll on Admin.wipe: a static member'],
      ),
      '@PermitAll on a method of a @Configuration class': (
        '@Configuration() class Admin { @PermitAll() void wipe() {} }',
        ['@PermitAll on Admin.wipe, a @Configuration class'],
      ),
      '@RolesAllowed on a @Bean method': (
        'class Vault {}\n'
            "@Configuration() class C { @Bean() @RolesAllowed(['ADMIN']) "
            'Vault vault() => Vault(); }',
        ['@RolesAllowed on the @Bean method C.vault'],
      ),
      '@DenyAll on a field': (
        '@Service() class S { @DenyAll() int count = 0; }',
        ['@DenyAll on the field S.count'],
      ),
      '@RolesAllowed on an operator': (
        "@Service() class S { @RolesAllowed(['A']) int operator [](int i) "
            '=> i; }',
        ['@RolesAllowed on the operator S.[]'],
      ),
      '@RolesAllowed on a class that is no bean': (
        "@RolesAllowed(['ADMIN']) class Plain { void run() {} }",
        ['@RolesAllowed on class Plain, and Plain is no bean'],
      ),
      '@PermitAll on a method of a class that is no bean': (
        'class Plain { @PermitAll() void run() {} }',
        ['@PermitAll on Plain.run, and Plain is no bean'],
      ),
      '@DenyAll on a constructor': (
        '@Service() class S { @DenyAll() S(); }',
        ['@DenyAll on the constructor S: a constructor is not called through'],
      ),
    });
  });

  placedCase('JSR-250 on a bean, a data repository and an HTTP client', '''
@Service()
@RolesAllowed(['STAFF'])
class Desk {
  void ship() {}

  @PermitAll()
  String status() => '';

  @DenyAll()
  void burn() {}
}

@Table('docs')
class Doc {
  Doc({this.id, required this.owner});

  @Id()
  int? id;

  String owner;
}

@Repository()
abstract interface class DocRepository implements ListCrudRepository<Doc, int> {
  @RolesAllowed(['ADMIN'])
  Future<List<Doc>> findByOwner(String owner);
}

@HttpExchange('/svc')
abstract interface class Api {
  @RolesAllowed(['ADMIN'])
  @GetExchange('/a')
  Future<String> a();
}

@Configuration()
@ImportHttpServices(types: [Api])
class Clients {}
''');

  test('JSR-250 annotations make a proxy that carries them', () async {
    final result = await buildPackage({
      'lib/src/beans.dart': scanRoot,
      'lib/src/service.dart':
          '$starterImports@Service() class Desk { '
          "@RolesAllowed(['ADMIN']) void purge() {} "
          '@PermitAll() String status() => ""; '
          '@DenyAll() void burn() {} }',
    }, proxyMode: ProxyMode.all);
    expect(result.errors, isEmpty);
    final module = moduleText(result);
    expect(module, contains(r'class _$DeskProxy'));
    expect(module, contains("RolesAllowed([r'ADMIN'])"));
    expect(module, contains('PermitAll()'));
    expect(module, contains('DenyAll()'));
  });

  placedCase('in their places they build', '''
@Service()
@PreAuthorize('isAuthenticated()')
class Orders {
  @PreAuthorize("hasRole('ADMIN')")
  void wipe() {}

  @PostFilter('true')
  List<String> all() => [];
}

@RestController()
class Me {
  @GetMapping('/me')
  String me(@AuthenticationPrincipal() Object? principal) => '';
}
''');

  // The proxy of a final class is only its interfaces: it has no member
  // for a method none of them declares, so the check of that method would
  // never run.
  group('a secured method no interface of its final class declares fails '
      'the build', () {
    Future<String> errorsOf(String annotations) async {
      final result = await buildPackage({
        'lib/src/beans.dart': scanRoot,
        'lib/src/service.dart':
            '''
$starterImports
abstract interface class Printable {
  String print();
}

@Service()
final class Reports implements Printable {
  @override
  String print() => 'printed';

  $annotations
  void purge() {}
}
''',
      }, proxyMode: ProxyMode.all);
      expect(result.succeeded, isFalse);
      return result.errors.join('\n');
    }

    test('with the interface among the ways out, as nothing but a caller '
        'by the interface could reach it', () async {
      final errors = await errorsOf('''@PreAuthorize("hasRole('ADMIN')")''');
      expect(
        errors,
        contains(
          '@PreAuthorize advises Reports.purge, but the advice would never '
          'run: the proxy of Reports is only its interfaces, and none of them '
          'declares purge. Let the proxy be the class (declare Reports '
          'without final or sealed, and build without aop_proxies: '
          'interfaces), declare purge in an interface of Reports, or move the '
          'advised work to a bean this one calls.',
        ),
      );
    });

    test('naming what calls it by its description, whichever annotation '
        'comes first', () async {
      final errors = await errorsOf('''
@PreAuthorize("hasRole('ADMIN')")
  @Scheduled(fixedDelay: Duration(minutes: 1))''');
      expect(
        errors,
        contains(
          '@PreAuthorize advises Reports.purge, which is called by its '
          'description (@Scheduled), but the advice would never run: the '
          'proxy of Reports is only its interfaces, none of them declares '
          'purge, and such a call goes to the bean itself. Let the proxy be '
          'the class (declare Reports without final or sealed, and build '
          'without aop_proxies: interfaces), or move the advised work to a '
          'bean this one calls.',
        ),
      );
    });
  });
}
