// How authority checks decide, each case matched against Spring Security
// 7.2 (the Spring class named in each group): the role hierarchy (text and
// builder), the any-of and all-of managers, and the role and authority
// functions of security expressions, with the role prefix, case, factor
// authorities and broken input. The same rules through generated proxies
// are in authorities_app_test.dart, through the filter chain in the
// security starter's authority_rules_test.dart.
import 'package:spring_security_core/spring_security_core.dart';
import 'package:test/test.dart';

const _signature = MethodSignature(
  name: 'run',
  declaringType: 'Books',
  targetType: 'Books',
  parameterNames: ['shelf'],
);

/// An authenticated token with exactly the authorities [authorities].
Authentication user(List<String> authorities) =>
    TestingAuthenticationToken('ada', null, authorities);

/// A token holding [authorities] whose `isAuthenticated` flag is `false`.
Authentication unauthenticated(List<String> authorities) =>
    TestingAuthenticationToken('ada', null, authorities)
      ..isAuthenticated = false;

/// The names [hierarchy] reaches from [authorities].
Set<String> reach(RoleHierarchy hierarchy, List<String> authorities) =>
    AuthorityUtils.authorityListToSet(
      hierarchy.getReachableGrantedAuthorities(
        AuthorityUtils.createAuthorityList(authorities),
      ),
    );

/// Evaluates [expression] for [authentication], as method security does.
bool allowed(
  String expression,
  Authentication? authentication, {
  RoleHierarchy roleHierarchy = const NullRoleHierarchy(),
  String rolePrefix = 'ROLE_',
  List<Object?> args = const [],
}) {
  final handler = MethodSecurityExpressionHandler(
    roleHierarchy: roleHierarchy,
    defaultRolePrefix: rolePrefix,
  );
  final root = handler.createRoot(() => authentication);
  return handler.evaluate(
    expression,
    handler.createEvaluationContext(root, _signature, args),
  );
}

// The managers of these tests answer at once.
bool granted(AuthorizationManager<Object?> manager, Authentication? user) {
  final result = manager.authorize(() => user, null);
  return result is AuthorizationResult && result.isGranted;
}

void main() {
  final books = RoleHierarchyImpl.fromHierarchy('''
    ROLE_ADMIN > ROLE_EDITOR
    ROLE_EDITOR > ROLE_READER > books:read
    ROLE_ADMIN > books:write
  ''');

  // Spring: RoleHierarchyImpl.fromHierarchy and getReachableGrantedAuthorities.
  group('RoleHierarchyImpl.fromHierarchy', () {
    test('maps a role to authorities that are no roles', () {
      expect(
        reach(books, ['ROLE_ADMIN']),
        containsAll(['ROLE_ADMIN', 'books:write', 'books:read']),
      );
    });

    test('never works backwards', () {
      expect(reach(books, ['books:write']), {'books:write'});
      expect(reach(books, ['ROLE_READER']), {'ROLE_READER', 'books:read'});
      expect(reach(books, ['ROLE_EDITOR']), isNot(contains('books:write')));
    });

    test('chains are followed to the end, in one line or several', () {
      expect(reach(books, ['ROLE_ADMIN']), {
        'ROLE_ADMIN',
        'ROLE_EDITOR',
        'ROLE_READER',
        'books:read',
        'books:write',
      });
      expect(reach(books, ['ROLE_EDITOR']), {
        'ROLE_EDITOR',
        'ROLE_READER',
        'books:read',
      });
    });

    test('names are compared exactly: role_admin is not ROLE_ADMIN', () {
      expect(reach(books, ['role_admin']), {'role_admin'});
      expect(reach(books, ['ROLE_Admin']), {'ROLE_Admin'});
    });

    test('a factor authority reaches nothing and nothing reaches it', () {
      // Spring 7's FACTOR_* authorities are plain names to the hierarchy.
      for (final factor in [
        'FACTOR_PASSWORD',
        'FACTOR_BEARER',
        'FACTOR_AUTHORIZATION_CODE',
      ]) {
        expect(reach(books, [factor]), {factor});
        expect(reach(books, ['ROLE_ADMIN']), isNot(contains(factor)));
      }
    });

    test('a cycle fails, direct, through others, or to itself', () {
      for (final cycle in [
        'ROLE_A > ROLE_B\nROLE_B > ROLE_A',
        'ROLE_A > ROLE_B > ROLE_C\nROLE_C > ROLE_A',
        'ROLE_X > ROLE_A\nROLE_A > ROLE_B\nROLE_B > ROLE_A',
        'ROLE_A > ROLE_A',
      ]) {
        expect(
          () => RoleHierarchyImpl.fromHierarchy(cycle),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('Cycle'),
            ),
          ),
          reason: cycle,
        );
      }
    });

    test('tabs, CR LF and blank lines are fine', () {
      final hierarchy = RoleHierarchyImpl.fromHierarchy(
        '\r\n  ROLE_A\t>\tROLE_B\r\n\r\nROLE_B  >  ROLE_C\r\n',
      );
      expect(reach(hierarchy, ['ROLE_A']), {'ROLE_A', 'ROLE_B', 'ROLE_C'});
    });

    test('a line Spring would skip without a word fails instead', () {
      // Spring splits on whitespace > whitespace and ignores a line it
      // cannot split: `ROLE_A>ROLE_B` is no rule there, never a rule here.
      for (final line in [
        'ROLE_A>ROLE_B',
        'ROLE_A >ROLE_B',
        'ROLE_A',
        'ROLE_A >',
        'ROLE_A >  > ROLE_B',
        'ROLE_A > ROLE_B',
      ]) {
        expect(
          () => RoleHierarchyImpl.fromHierarchy(line),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('Invalid role hierarchy line'),
            ),
          ),
          reason: line,
        );
      }
    });

    test('each name once; authorities without a name are all kept', () {
      final nameless1 = _Nameless(1);
      final nameless2 = _Nameless(2);
      final reached = books.getReachableGrantedAuthorities([
        SimpleGrantedAuthority('ROLE_ADMIN'),
        nameless1,
        SimpleGrantedAuthority('books:write'),
        nameless2,
        nameless1,
      ]);
      expect(reached.where((a) => a.authority == 'books:write'), hasLength(1));
      expect(reached.whereType<_Nameless>(), [nameless1, nameless2]);
      expect(books.getReachableGrantedAuthorities(const []), isEmpty);
    });
  });

  // Spring: RoleHierarchyImpl.Builder (6.3).
  group('the builder', () {
    test('adds the default prefix to every name', () {
      final hierarchy = RoleHierarchyImpl.withDefaultRolePrefix()
          .role('ADMIN')
          .implies(['STAFF', 'USER'])
          .role('STAFF')
          .implies(['GUEST'])
          .build();
      expect(reach(hierarchy, ['ROLE_ADMIN']), {
        'ROLE_ADMIN',
        'ROLE_STAFF',
        'ROLE_USER',
        'ROLE_GUEST',
      });
      expect(reach(hierarchy, ['ROLE_GUEST']), {'ROLE_GUEST'});
    });

    test('puts the prefix before a name that already has it, as Spring', () {
      final hierarchy = RoleHierarchyImpl.withDefaultRolePrefix()
          .role('ROLE_ADMIN')
          .implies(['USER'])
          .build();
      expect(reach(hierarchy, ['ROLE_ADMIN']), {'ROLE_ADMIN'});
      expect(reach(hierarchy, ['ROLE_ROLE_ADMIN']), {
        'ROLE_ROLE_ADMIN',
        'ROLE_USER',
      });
    });

    test('with no prefix, a role brings authorities that are no roles', () {
      final hierarchy = RoleHierarchyImpl.withRolePrefix('')
          .role('ROLE_ADMIN')
          .implies(['books:write'])
          .build();
      expect(reach(hierarchy, ['ROLE_ADMIN']), {'ROLE_ADMIN', 'books:write'});
      expect(reach(hierarchy, ['books:write']), {'books:write'});
    });

    test('a custom prefix, and a role given twice keeps both', () {
      final hierarchy = RoleHierarchyImpl.withRolePrefix('GROUP_')
          .role('ADMIN')
          .implies(['STAFF'])
          .role('ADMIN')
          .implies(['AUDIT'])
          .build();
      expect(reach(hierarchy, ['GROUP_ADMIN']), {
        'GROUP_ADMIN',
        'GROUP_STAFF',
        'GROUP_AUDIT',
      });
      expect(reach(hierarchy, ['ROLE_ADMIN']), {'ROLE_ADMIN'});
    });

    test('gives what the text gives', () {
      final built = RoleHierarchyImpl.withDefaultRolePrefix()
          .role('ADMIN')
          .implies(['EDITOR'])
          .role('EDITOR')
          .implies(['READER'])
          .build();
      final parsed = RoleHierarchyImpl.fromHierarchy(
        'ROLE_ADMIN > ROLE_EDITOR > ROLE_READER',
      );
      for (final start in ['ROLE_ADMIN', 'ROLE_EDITOR', 'ROLE_READER']) {
        expect(reach(built, [start]), reach(parsed, [start]), reason: start);
      }
    });

    test('refuses what Spring refuses', () {
      final builder = RoleHierarchyImpl.withDefaultRolePrefix();
      expect(() => builder.role(''), throwsArgumentError);
      expect(() => builder.role('  '), throwsArgumentError);
      expect(() => builder.role('ADMIN').implies([]), throwsArgumentError);
      expect(
        () => RoleHierarchyImpl.withRolePrefix('').role('A').implies(['']),
        throwsArgumentError,
      );
      // With a prefix, an empty role is the prefix itself, as in Spring.
      expect(
        reach(builder.role('A').implies(['']).build(), ['ROLE_A']),
        {'ROLE_A', 'ROLE_'},
      );
    });

    test('a cycle fails the build', () {
      expect(
        () => RoleHierarchyImpl.withDefaultRolePrefix()
            .role('ADMIN')
            .implies(['USER'])
            .role('USER')
            .implies(['ADMIN'])
            .build(),
        throwsArgumentError,
      );
    });
  });

  // Spring: AuthorityAuthorizationManager (any of).
  group('AuthorityAuthorizationManager', () {
    test('any one of the authorities grants, with the hierarchy', () {
      final manager = AuthorityAuthorizationManager<Object?>.hasAnyAuthority([
        'books:write',
        'books:audit',
      ], roleHierarchy: books);
      expect(granted(manager, user(['ROLE_ADMIN'])), isTrue);
      expect(granted(manager, user(['books:audit'])), isTrue);
      expect(granted(manager, user(['ROLE_EDITOR'])), isFalse);
      expect(granted(manager, null), isFalse);
    });

    test('names are compared exactly', () {
      final manager = AuthorityAuthorizationManager<Object?>.hasRole('ADMIN');
      expect(granted(manager, user(['ROLE_ADMIN'])), isTrue);
      expect(granted(manager, user(['role_admin'])), isFalse);
      expect(granted(manager, user(['ROLE_admin'])), isFalse);
      expect(granted(manager, user(['ADMIN'])), isFalse);
    });

    test('a role written with its prefix is refused', () {
      expect(
        () => AuthorityAuthorizationManager<Object?>.hasRole('ROLE_ADMIN'),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            contains('should not start with ROLE_'),
          ),
        ),
      );
      expect(
        () => AuthorityAuthorizationManager<Object?>.hasAnyRole([
          'USER',
          'ROLE_ADMIN',
        ]),
        throwsArgumentError,
      );
      // Another prefix: only that one is refused.
      expect(
        granted(
          AuthorityAuthorizationManager<Object?>.hasRole(
            'ROLE_ADMIN',
            rolePrefix: 'GROUP_',
          ),
          user(['GROUP_ROLE_ADMIN']),
        ),
        isTrue,
      );
      // No prefix: nothing is refused, nothing added.
      expect(
        granted(
          AuthorityAuthorizationManager<Object?>.hasRole(
            'ROLE_ADMIN',
            rolePrefix: '',
          ),
          user(['ROLE_ADMIN']),
        ),
        isTrue,
      );
    });

    test('no names, or a name twice, is refused (Spring: Set.of)', () {
      expect(
        () => AuthorityAuthorizationManager<Object?>.hasAnyAuthority([]),
        throwsArgumentError,
      );
      expect(
        () => AuthorityAuthorizationManager<Object?>.hasAnyRole([]),
        throwsArgumentError,
      );
      expect(
        () => AuthorityAuthorizationManager<Object?>.hasAnyAuthority([
          'a',
          'a',
        ]),
        throwsArgumentError,
      );
      expect(
        () => AuthorityAuthorizationManager<Object?>.hasAnyRole(['A', 'A']),
        throwsArgumentError,
      );
    });

    test('factor authorities satisfy only themselves', () {
      final password = user(['FACTOR_PASSWORD']);
      expect(
        granted(
          AuthorityAuthorizationManager<Object?>.hasAuthority(
            'FACTOR_PASSWORD',
          ),
          password,
        ),
        isTrue,
      );
      for (final manager in [
        AuthorityAuthorizationManager<Object?>.hasRole(
          'USER',
          roleHierarchy: books,
        ),
        AuthorityAuthorizationManager<Object?>.hasRole('PASSWORD'),
        AuthorityAuthorizationManager<Object?>.hasAuthority('FACTOR_BEARER'),
        AuthorityAuthorizationManager<Object?>.hasAuthority('books:read'),
      ]) {
        expect(granted(manager, password), isFalse, reason: '$manager');
      }
    });

    test('denies a token whose isAuthenticated flag is false (Spring 7 '
        'grants it)', () {
      expect(
        granted(
          AuthorityAuthorizationManager<Object?>.hasAuthority('a'),
          unauthenticated(['a']),
        ),
        isFalse,
      );
    });
  });

  // Spring: AllAuthoritiesAuthorizationManager (7.0).
  group('AllAuthoritiesAuthorizationManager', () {
    test('grants only with every authority, and says which are missing', () {
      final manager =
          AllAuthoritiesAuthorizationManager<Object?>.hasAllAuthorities([
            'books:read',
            'books:write',
          ], roleHierarchy: books);
      expect(granted(manager, user(['ROLE_ADMIN'])), isTrue);
      expect(granted(manager, user(['books:read', 'books:write'])), isTrue);
      expect(granted(manager, user(['ROLE_EDITOR'])), isFalse);
      final decision = manager.authorize(() => user(['ROLE_EDITOR']), null);
      expect(decision.authorities, ['books:write']);
      expect(
        manager.authorize(() => user(['ROLE_ADMIN']), null).authorities,
        isEmpty,
      );
    });

    test('denies without an authentication or an authenticated one', () {
      final manager =
          AllAuthoritiesAuthorizationManager<Object?>.hasAllAuthorities(['a']);
      expect(granted(manager, null), isFalse);
      expect(granted(manager, unauthenticated(['a'])), isFalse);
      expect(manager.authorize(() => null, null).authorities, ['a']);
    });

    test('roles get the prefix; one written with it is refused', () {
      final manager = AllAuthoritiesAuthorizationManager<Object?>.hasAllRoles(
        ['EDITOR', 'READER'],
        roleHierarchy: books,
      );
      expect(granted(manager, user(['ROLE_EDITOR'])), isTrue);
      expect(granted(manager, user(['ROLE_READER'])), isFalse);
      expect(
        () => AllAuthoritiesAuthorizationManager<Object?>.hasAllRoles([
          'ROLE_EDITOR',
        ]),
        throwsArgumentError,
      );
      expect(
        granted(
          AllAuthoritiesAuthorizationManager<Object?>.hasAllRoles([
            'ADMIN',
          ], rolePrefix: ''),
          user(['ADMIN']),
        ),
        isTrue,
      );
    });

    test('an empty list is refused: all of nothing would grant everyone', () {
      expect(
        () => AllAuthoritiesAuthorizationManager<Object?>.hasAllAuthorities(
          [],
        ),
        throwsArgumentError,
      );
      expect(
        () => AllAuthoritiesAuthorizationManager<Object?>.hasAllRoles([]),
        throwsArgumentError,
      );
    });

    test('a name twice counts once (Spring: a List)', () {
      expect(
        granted(
          AllAuthoritiesAuthorizationManager<Object?>.hasAllAuthorities([
            'a',
            'a',
          ]),
          user(['a']),
        ),
        isTrue,
      );
    });

    test('prints its authorities', () {
      expect(
        '${AllAuthoritiesAuthorizationManager<Object?>.hasAllRoles(['A'])}',
        'AllAuthoritiesAuthorizationManager[authorities=[ROLE_A]]',
      );
    });
  });

  // Spring: SecurityExpressionRoot (7.2) and
  // DefaultMethodSecurityExpressionHandler.
  group('security expressions', () {
    test('hasAuthority and @Secured-like names reach through the hierarchy, '
        'one way', () {
      expect(
        allowed(
          "hasAuthority('books:write')",
          user(['ROLE_ADMIN']),
          roleHierarchy: books,
        ),
        isTrue,
      );
      expect(
        allowed(
          "hasAuthority('books:write')",
          user(['ROLE_EDITOR']),
          roleHierarchy: books,
        ),
        isFalse,
      );
      expect(
        allowed(
          "hasRole('ADMIN')",
          user(['books:write']),
          roleHierarchy: books,
        ),
        isFalse,
      );
      expect(
        allowed(
          "hasAuthority('books:read')",
          user(['ROLE_ADMIN']),
          roleHierarchy: books,
        ),
        isTrue,
      );
    });

    test('any-of and all-of', () {
      final editor = user(['ROLE_EDITOR', 'books:audit']);
      bool check(String expression) =>
          allowed(expression, editor, roleHierarchy: books);
      expect(check("hasAnyAuthority('books:write', 'books:audit')"), isTrue);
      expect(check("hasAnyAuthority('books:write', 'x')"), isFalse);
      expect(check("hasAllAuthorities('books:read', 'books:audit')"), isTrue);
      expect(check("hasAllAuthorities('books:read', 'books:write')"), isFalse);
      expect(check("hasAllAuthorities({'books:read', 'books:audit'})"), isTrue);
      expect(check("hasAnyRole('ADMIN', 'READER')"), isTrue);
      expect(check("hasAllRoles('EDITOR', 'READER')"), isTrue);
      expect(check("hasAllRoles('EDITOR', 'ADMIN')"), isFalse);
    });

    test('and, or, not, with the arguments', () {
      final reader = user(['ROLE_READER']);
      bool check(String expression, String shelf) => allowed(
        expression,
        reader,
        roleHierarchy: books,
        args: [shelf],
      );
      const both = "hasAuthority('books:read') and #shelf == 'public'";
      expect(check(both, 'public'), isTrue);
      expect(check(both, 'vault'), isFalse);
      const either = "hasRole('ADMIN') or #shelf == 'public'";
      expect(check(either, 'public'), isTrue);
      expect(check(either, 'vault'), isFalse);
      expect(check("!hasRole('ADMIN') and hasRole('READER')", 'x'), isTrue);
      expect(check("hasRole('ADMIN') and hasRole('READER')", 'x'), isFalse);
    });

    test("hasRole('ROLE_ADMIN') takes the prefix off once, as Spring", () {
      final admin = user(['ROLE_ADMIN']);
      expect(allowed("hasRole('ROLE_ADMIN')", admin), isTrue);
      expect(allowed("hasAnyRole('ROLE_ADMIN', 'USER')", admin), isTrue);
      // Still prefixed after one strip: an error that fails the call.
      expect(
        () => allowed("hasRole('ROLE_ROLE_ADMIN')", user(['ROLE_ROLE_ADMIN'])),
        throwsArgumentError,
      );
    });

    test('hasAllRoles takes nothing off: a prefixed role is an error', () {
      expect(
        () => allowed("hasAllRoles('ROLE_ADMIN')", user(['ROLE_ADMIN'])),
        throwsArgumentError,
      );
      expect(allowed("hasAllRoles('ADMIN')", user(['ROLE_ADMIN'])), isTrue);
    });

    test('names are compared exactly', () {
      final lower = user(['role_admin']);
      expect(allowed("hasRole('ADMIN')", lower), isFalse);
      expect(allowed("hasRole('admin')", lower), isFalse);
      expect(allowed("hasAuthority('ROLE_ADMIN')", lower), isFalse);
      expect(allowed("hasAuthority('role_admin')", lower), isTrue);
      expect(allowed("hasAllAuthorities('ROLE_ADMIN')", lower), isFalse);
    });

    test('the wrong number of arguments is an error, as in Spring', () {
      final admin = user(['ROLE_ADMIN', 'a']);
      for (final expression in [
        "hasRole('ADMIN', 'USER')",
        "hasAuthority('a', 'b')",
        'hasRole()',
        "hasRole({'ADMIN'})",
        'hasAnyRole()',
        'hasAllAuthorities()',
        "isAuthenticated('x')",
        "permitAll('x')",
      ]) {
        expect(
          () => allowed(expression, admin),
          throwsArgumentError,
          reason: expression,
        );
      }
    });

    test('a name twice is an error for any-of, not for all-of', () {
      final admin = user(['ROLE_ADMIN']);
      expect(
        () => allowed("hasAnyRole('ADMIN', 'ADMIN')", admin),
        throwsArgumentError,
      );
      expect(allowed("hasAllRoles('ADMIN', 'ADMIN')", admin), isTrue);
    });

    test('no prefix: GrantedAuthorityDefaults with an empty prefix', () {
      bool check(String expression, List<String> held) =>
          allowed(expression, user(held), rolePrefix: '');
      expect(check("hasRole('ADMIN')", ['ADMIN']), isTrue);
      expect(check("hasRole('ADMIN')", ['ROLE_ADMIN']), isFalse);
      expect(check("hasRole('ROLE_ADMIN')", ['ROLE_ADMIN']), isTrue);
      expect(check("hasAnyRole('X', 'ADMIN')", ['ADMIN']), isTrue);
      expect(
        check("hasAllRoles('ADMIN', 'AUDIT')", ['ADMIN', 'AUDIT']),
        isTrue,
      );
      expect(check("hasAllRoles('ROLE_ADMIN')", ['ROLE_ADMIN']), isTrue);
    });

    test('a custom prefix', () {
      bool check(String expression, List<String> held) =>
          allowed(expression, user(held), rolePrefix: 'GROUP_');
      expect(check("hasRole('ADMIN')", ['GROUP_ADMIN']), isTrue);
      expect(check("hasRole('ADMIN')", ['ROLE_ADMIN']), isFalse);
      expect(check("hasRole('GROUP_ADMIN')", ['GROUP_ADMIN']), isTrue);
      expect(check("hasRole('ROLE_ADMIN')", ['GROUP_ROLE_ADMIN']), isTrue);
      expect(check("hasAnyRole('ADMIN')", ['GROUP_ADMIN']), isTrue);
      expect(check("hasAllRoles('ADMIN', 'X')", ['GROUP_ADMIN']), isFalse);
      expect(
        () => check("hasAllRoles('GROUP_ADMIN')", ['GROUP_ADMIN']),
        throwsArgumentError,
      );
    });

    test('factor authorities satisfy only themselves', () {
      final factors = user([
        'FACTOR_PASSWORD',
        'FACTOR_BEARER',
        'FACTOR_AUTHORIZATION_CODE',
      ]);
      bool check(String expression) =>
          allowed(expression, factors, roleHierarchy: books);
      expect(check("hasAuthority('FACTOR_PASSWORD')"), isTrue);
      expect(
        check("hasAllAuthorities('FACTOR_PASSWORD', 'FACTOR_BEARER')"),
        isTrue,
      );
      expect(check("hasRole('READER')"), isFalse);
      expect(check("hasRole('PASSWORD')"), isFalse);
      expect(check("hasRole('FACTOR_PASSWORD')"), isFalse);
      expect(check("hasAnyAuthority('books:read', 'ROLE_ADMIN')"), isFalse);
      expect(check('isAuthenticated()'), isTrue);
    });

    test('any-of ignores the isAuthenticated flag, all-of needs it, as in '
        'Spring', () {
      // AuthoritiesAuthorizationManager checks the authorities only;
      // AllAuthoritiesAuthorizationManager treats such a token as having
      // none. isAuthenticated() is false for it either way.
      final token = unauthenticated(['a']);
      expect(allowed("hasAuthority('a')", token), isTrue);
      expect(allowed("hasAllAuthorities('a')", token), isFalse);
      expect(allowed('isAuthenticated()', token), isFalse);
    });

    test('an expression that is not a boolean, or fails, never grants', () {
      final admin = user(['ROLE_ADMIN']);
      for (final expression in [
        "'yes'",
        '1',
        'null',
        "#shelf.size() > 0 and hasRole('ADMIN')",
        "hasPermission('x')",
        'hasRole(5)',
      ]) {
        expect(
          () => allowed(expression, admin, args: [null]),
          throwsArgumentError,
          reason: expression,
        );
      }
    });
  });
}

final class _Nameless implements GrantedAuthority {
  _Nameless(this.id);

  final int id;

  @override
  String? get authority => null;

  @override
  bool operator ==(Object other) => other is _Nameless && other.id == id;

  @override
  int get hashCode => id;
}
