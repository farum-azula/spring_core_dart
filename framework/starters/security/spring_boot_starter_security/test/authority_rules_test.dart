// The authority rules of authorizeHttpRequests through the filter chain,
// each case as Spring Security 7.2's AuthorizeHttpRequestsConfigurer
// decides it (its AuthorizationManagerFactory takes the RoleHierarchy and
// GrantedAuthorityDefaults beans): a hierarchy that gives permissions that
// are no roles, any-of and all-of, case, factor authorities, the role
// prefix, rules refused when the chain is built; and JWT authorities
// (SCOPE_*, authorities-claim-name, authority-prefix) with a hierarchy in
// the URL rules and in method security (test/app/authorities).
import 'dart:convert';

import 'package:spring_boot_starter_security/spring_boot_starter_security.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/authorities/authorities.dart';
import 'app/jwt/keys.dart';
import 'chain_support.dart';
import 'support.dart';

/// Users named after what they hold; every password is `pw`.
const _held = <String, List<String>>{
  'admin': ['ROLE_ADMIN'],
  'editor': ['ROLE_EDITOR'],
  'reader': ['ROLE_READER'],
  'writer': ['books:write'],
  'auditor': ['ROLE_AUDITOR'],
  'admin-auditor': ['ROLE_ADMIN', 'ROLE_AUDITOR'],
  'lower': ['role_admin'],
  'mixed-case': ['ROLE_Admin'],
  'bare': ['ADMIN'],
  'bare-auditor': ['ADMIN', 'AUDITOR'],
  'group': ['GROUP_ADMIN'],
  'factors': ['FACTOR_PASSWORD', 'FACTOR_BEARER', 'FACTOR_AUTHORIZATION_CODE'],
  'bearer': ['FACTOR_BEARER'],
};

UserDetailsService _users() => InMemoryUserDetailsManager([
  for (final MapEntry(key: name, value: authorities) in _held.entries)
    User.withUsername(name)
        .password('{noop}pw')
        .authorities(AuthorityUtils.createAuthorityList(authorities))
        .build(),
]);

const _books = '''
  ROLE_ADMIN > ROLE_EDITOR
  ROLE_EDITOR > ROLE_READER > books:read
  ROLE_ADMIN > books:write
''';

/// The rules every chain of these tests has.
AuthorizeHttpRequestsConfigurer _rules(AuthorizeHttpRequestsConfigurer auth) =>
    auth
        .requestMatchers('/write')
        .hasAuthority('books:write')
        .requestMatchers('/read')
        .hasAuthority('books:read')
        .requestMatchers('/admin')
        .hasRole('ADMIN')
        .requestMatchers('/any')
        .hasAnyAuthority(['books:audit', 'books:write'])
        .requestMatchers('/any-role')
        .hasAnyRole(['AUDITOR', 'EDITOR'])
        .requestMatchers('/all')
        .hasAllAuthorities(['books:read', 'books:write'])
        .requestMatchers('/all-roles')
        .hasAllRoles(['ADMIN', 'AUDITOR'])
        .requestMatchers('/factor')
        .hasAuthority('FACTOR_AUTHORIZATION_CODE')
        .requestMatchers('/anonymous-role')
        .hasRole('ANONYMOUS')
        .anyRequest()
        .authenticated();

/// Runs [body] with a chain of [_rules] built in an application with the
/// beans of [runner].
Future<void> _withChain(
  ApplicationContextRunner runner,
  Future<void> Function(Future<int> Function(String path, [String? user])) body,
) => runner.runAsync((started) async {
  expect(started.startupFailure, isNull);
  final chain = started.context
      .getBean<HttpSecurity>()
      .userDetailsService(_users())
      .authorizeHttpRequests(_rules)
      .httpBasic()
      .build();
  await body((path, [user]) async {
    final reply = await ChainClient(chain).get(
      path,
      accept: 'application/json',
      headers: user == null ? const {} : basicHeader(user, 'pw'),
    );
    return reply.status;
  });
});

ApplicationContextRunner _app() => securityRunner(null);

const _jwt = 'spring.security.oauth2.resourceserver.jwt';
const _secret = 'a-shared-secret-of-32-characters';

final _tokens = TokenFactory(testKeys.rsa, testKeys.ec, utf8.encode(_secret));

void main() {
  group('a RoleHierarchy bean in the URL rules', () {
    final hierarchy = _app().withBean<RoleHierarchy>(
      () => RoleHierarchyImpl.fromHierarchy(_books),
    );

    test('a role brings permissions that are no roles, one way only', () async {
      await _withChain(hierarchy, (status) async {
        expect(await status('/write', 'admin'), 200);
        expect(await status('/read', 'admin'), 200);
        expect(await status('/read', 'editor'), 200);
        expect(await status('/read', 'reader'), 200);
        expect(await status('/write', 'editor'), 403);
        expect(await status('/write', 'writer'), 200);
        expect(await status('/admin', 'writer'), 403);
        expect(await status('/read', 'writer'), 403);
      });
    });

    test('without the bean nothing is implied', () async {
      await _withChain(_app(), (status) async {
        expect(await status('/write', 'admin'), 403);
        expect(await status('/read', 'editor'), 403);
        expect(await status('/admin', 'admin'), 200);
      });
    });

    test('any-of and all-of', () async {
      await _withChain(hierarchy, (status) async {
        expect(await status('/any', 'admin'), 200);
        expect(await status('/any', 'writer'), 200);
        expect(await status('/any', 'editor'), 403);
        expect(await status('/any-role', 'admin'), 200);
        expect(await status('/any-role', 'auditor'), 200);
        expect(await status('/any-role', 'reader'), 403);
        expect(await status('/all', 'admin'), 200);
        expect(await status('/all', 'writer'), 403);
        expect(await status('/all', 'editor'), 403);
        expect(await status('/all-roles', 'admin-auditor'), 200);
        expect(await status('/all-roles', 'admin'), 403);
        expect(await status('/all-roles', 'auditor'), 403);
      });
    });

    test('names are compared exactly', () async {
      await _withChain(hierarchy, (status) async {
        for (final user in ['lower', 'mixed-case', 'bare']) {
          expect(await status('/admin', user), 403, reason: user);
          expect(await status('/write', user), 403, reason: user);
        }
      });
    });

    // A password login (these users' HTTP Basic) adds FACTOR_PASSWORD, as
    // Spring Security 7's DaoAuthenticationProvider does; the rule asks
    // for a factor these logins do not add.
    test('factor authorities satisfy only themselves', () async {
      await _withChain(hierarchy, (status) async {
        expect(await status('/factor', 'factors'), 200);
        expect(await status('/factor', 'bearer'), 403);
        expect(await status('/factor', 'admin'), 403);
        for (final path in ['/admin', '/read', '/write', '/any-role']) {
          expect(await status(path, 'factors'), 403, reason: path);
        }
      });
    });

    test('anonymous: 401 for an authority rule, and ROLE_ANONYMOUS is an '
        'authority like any other', () async {
      await _withChain(hierarchy, (status) async {
        expect(await status('/admin'), 401);
        expect(await status('/all'), 401);
        expect(await status('/anonymous-role'), 200);
        expect(await status('/anonymous-role', 'admin'), 403);
      });
    });

    test('two RoleHierarchy beans fail the start, as in Spring (neither is '
        'picked)', () async {
      await _app()
          .withBean<RoleHierarchy>(
            () => RoleHierarchyImpl.fromHierarchy(_books),
          )
          .withBean<RoleHierarchy>(
            () => RoleHierarchyImpl.fromHierarchy('ROLE_X > ROLE_ADMIN'),
            name: 'otherHierarchy',
          )
          .runAsync((started) async {
            expect(
              '${started.startupFailure}',
              contains('2 beans of type RoleHierarchy'),
            );
          });
    });
  });

  group('the role prefix of a GrantedAuthorityDefaults bean', () {
    test("'': roles are the names as written", () async {
      await _withChain(
        _app().withBean<GrantedAuthorityDefaults>(
          () => const GrantedAuthorityDefaults(''),
        ),
        (status) async {
          expect(await status('/admin', 'bare'), 200);
          expect(await status('/admin', 'admin'), 403);
          expect(await status('/all-roles', 'bare-auditor'), 200);
          expect(await status('/all-roles', 'bare'), 403);
          expect(await status('/any-role', 'auditor'), 403);
        },
      );
    });

    test('a custom prefix', () async {
      await _withChain(
        _app().withBean<GrantedAuthorityDefaults>(
          () => const GrantedAuthorityDefaults('GROUP_'),
        ),
        (status) async {
          expect(await status('/admin', 'group'), 200);
          expect(await status('/admin', 'admin'), 403);
          // hasAuthority takes full names: no prefix.
          expect(await status('/factor', 'factors'), 200);
        },
      );
    });

    test(
      'a role written with the prefix is refused when the chain is built',
      () async {
        await _app()
            .withBean<GrantedAuthorityDefaults>(
              () => const GrantedAuthorityDefaults('GROUP_'),
            )
            .runAsync((started) async {
              final http = started.context.getBean<HttpSecurity>();
              expect(
                () => http.authorizeHttpRequests(
                  (auth) => auth.requestMatchers('/y').hasRole('GROUP_ADMIN'),
                ),
                throwsArgumentError,
              );
              // ROLE_ is no prefix here: it is part of the role.
              expect(
                () => http.authorizeHttpRequests(
                  (auth) => auth.requestMatchers('/x').hasRole('ROLE_ADMIN'),
                ),
                returnsNormally,
              );
            });
      },
    );
  });

  // Spring: AuthorityAuthorizationManager and
  // AllAuthoritiesAuthorizationManager assert their arguments.
  test('rules Spring refuses are refused when the chain is built', () {
    for (final rule
        in <AuthorizeHttpRequestsConfigurer Function(AuthorizedUrl)>[
          (url) => url.hasRole('ROLE_ADMIN'),
          (url) => url.hasAnyRole(['USER', 'ROLE_ADMIN']),
          (url) => url.hasAllRoles(['ROLE_ADMIN']),
          (url) => url.hasAnyRole([]),
          (url) => url.hasAnyAuthority([]),
          (url) => url.hasAllRoles([]),
          (url) => url.hasAllAuthorities([]),
          (url) => url.hasAnyAuthority(['a', 'a']),
          (url) => url.hasAnyRole(['A', 'A']),
        ]) {
      expect(
        () => newHttp().authorizeHttpRequests(
          (auth) => rule(auth.anyRequest()),
        ),
        throwsArgumentError,
      );
    }
  });

  group('JWT authorities with a role hierarchy, in the URL rules and in '
      'method security', () {
    Future<void> withApi(
      List<String> properties,
      Future<void> Function(Future<int> Function(String path, String? token))
      body,
    ) => withApp(
      authoritiesSecurityBeans,
      properties: ['$_jwt.secret-key=$_secret', ...properties],
      (mvc, context) => body((path, token) async {
        final result = await mvc.perform(
          request(
            HttpMethod.get,
            path,
            headers: token == null
                ? const {}
                : {'authorization': 'Bearer $token'},
          ),
        );
        return result.status;
      }),
    );

    String token(Map<String, Object?> claims) =>
        _tokens.token(alg: 'HS256', claims: claims);

    test('SCOPE_ authorities from the scope claim (the default), widened '
        'by the hierarchy', () async {
      await withApi(const [], (status) async {
        final admin = token({'scope': 'admin'});
        for (final path in [
          '/books/write',
          '/books/admin',
          '/books/all',
          '/books/method/write',
          '/books/method/secured',
          '/books/method/editor',
          '/books/method/all-roles',
        ]) {
          expect(await status(path, admin), 200, reason: path);
        }
        expect(await status('/books/scopes', admin), 403);
        expect(await status('/books/method/scope', admin), 403);

        final readWrite = token({'scope': 'read write'});
        expect(await status('/books/scopes', readWrite), 200);
        expect(await status('/books/method/scope', readWrite), 200);
        expect(await status('/books/write', readWrite), 403);
        expect(await status('/books/method/write', readWrite), 403);
        expect(await status('/books/method/editor', readWrite), 403);

        // Case counts: SCOPE_Admin is not SCOPE_admin.
        final upper = token({'scope': 'Admin'});
        expect(await status('/books/admin', upper), 403);
        expect(await status('/books/method/secured', upper), 403);

        expect(await status('/books/admin', null), 401);
      });
    });

    test('permissions without a prefix: a permission gives no role', () async {
      await withApi(
        ['$_jwt.authorities-claim-name=permissions', '$_jwt.authority-prefix='],
        (status) async {
          final writer = token({
            'permissions': ['books:write'],
          });
          expect(await status('/books/write', writer), 200);
          expect(await status('/books/method/write', writer), 200);
          expect(await status('/books/method/secured', writer), 200);
          expect(await status('/books/admin', writer), 403);
          expect(await status('/books/all', writer), 403);
          expect(await status('/books/method/editor', writer), 403);
        },
      );
    });

    // Spring Boot's authorities-claim-expressions
    // (ExpressionJwtGrantedAuthoritiesConverter); a claim inside another is
    // read with an expression, the claim name being a top-level claim.
    test('roles from authorities-claim-expressions with authority-prefix '
        'ROLE_', () async {
      await withApi(
        [
          '$_jwt.authorities-claim-expressions=[realm_access][roles]',
          '$_jwt.authority-prefix=ROLE_',
        ],
        (status) async {
          final admin = token({
            'realm_access': {
              'roles': ['ADMIN'],
            },
          });
          expect(await status('/books/write', admin), 200);
          expect(await status('/books/admin', admin), 200);
          expect(await status('/books/all', admin), 200);
          expect(await status('/books/method/secured', admin), 200);
          expect(await status('/books/method/editor', admin), 200);
          expect(await status('/books/method/all-roles', admin), 200);

          final editor = token({
            'realm_access': {
              'roles': ['EDITOR'],
            },
          });
          expect(await status('/books/method/editor', editor), 200);
          expect(await status('/books/write', editor), 403);
          expect(await status('/books/method/all-roles', editor), 403);

          // Case counts; the scope claim is not read.
          final lower = token({
            'realm_access': {
              'roles': ['admin'],
            },
          });
          expect(await status('/books/admin', lower), 403);
          expect(await status('/books/admin', token({'scope': 'admin'})), 403);
        },
      );
    });
  });
}
