// Authority checks through the generated proxies of the applications in
// test/authorities/, each case as Spring Security 7.2 decides it (the
// Spring class in each group): a role hierarchy that gives permissions
// that are no roles, any-of and all-of, case, factor authorities, the role
// prefix (none, a custom one), JSR-250 on classes and methods, the kinds
// of annotation applied together, and expressions that fail closed.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_security_core/spring_auto_configuration.dart';
import 'package:spring_security_core/spring_security_core.dart';
import 'package:test/test.dart';

import 'authorities/custom_prefix/custom_prefix.dart';
import 'authorities/hierarchy/books.dart';
import 'authorities/hierarchy/hierarchy.dart';
import 'authorities/no_prefix/no_prefix.dart';

ApplicationContextRunner _runner(BeanModule beans) =>
    const ApplicationContextRunner()
        .withUserConfiguration(beans)
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withPropertyValues(['logging.level.root=warn']);

/// Runs [body] as `ada` holding exactly [authorities].
Future<T> as<T>(List<String> authorities, Future<T> Function() body) =>
    SecurityContextHolder.runWithContext(
      body,
      SecurityContextImpl(
        UsernamePasswordAuthenticationToken.authenticated(
          'ada',
          null,
          AuthorityUtils.createAuthorityList(authorities),
        ),
      ),
    );

final Matcher _denied = throwsA(isA<AuthorizationDeniedException>());

/// Runs [body] with the application of [beans] started.
Future<void> _started(
  BeanModule beans,
  Future<void> Function(ApplicationContext context) body,
) => _runner(beans).runAsync((started) async {
  final failure = started.startupFailure;
  if (failure != null) {
    fail('The application failed to start: $failure');
  }
  await body(started.context);
});

void main() {
  // ROLE_ADMIN > ROLE_EDITOR, ROLE_EDITOR > ROLE_READER > books:read,
  // ROLE_ADMIN > books:write (HierarchyConfig).
  group('a role hierarchy with permissions that are no roles', () {
    // Spring: RoleHierarchyImpl through PrePostMethodSecurityConfiguration
    // and SecuredMethodSecurityConfiguration (the RoleHierarchy bean).
    test('the admin passes hasAuthority and @Secured of a permission; '
        'others do not', () async {
      await _started(hierarchyBeans, (context) async {
        final books = context.getBean<Books>();
        await as(['ROLE_ADMIN'], () async {
          expect(books.write(), 'write');
          expect(books.securedWrite(), 'securedWrite');
        });
        for (final held in [
          ['ROLE_EDITOR'],
          ['ROLE_READER'],
          ['ROLE_USER'],
          <String>[],
        ]) {
          await as(held, () async {
            expect(books.write, _denied, reason: '$held');
            expect(books.securedWrite, _denied, reason: '$held');
          });
        }
      });
    });

    test('the rule never works backwards', () async {
      await _started(hierarchyBeans, (context) async {
        final books = context.getBean<Books>();
        await as(['books:write'], () async {
          expect(books.write(), 'write');
          expect(books.admin, _denied);
          expect(books.prefixed, _denied);
        });
        await as(['books:read'], () async {
          expect(books.read(), 'read');
          expect(context.getBean<Desk>().edit, _denied);
        });
      });
    });

    test('chains are followed to the end', () async {
      await _started(hierarchyBeans, (context) async {
        final books = context.getBean<Books>();
        await as(['ROLE_ADMIN'], () async => expect(books.read(), 'read'));
        await as(['ROLE_EDITOR'], () async => expect(books.read(), 'read'));
        await as(['ROLE_READER'], () async => expect(books.read(), 'read'));
      });
    });

    test('names are compared exactly', () async {
      await _started(hierarchyBeans, (context) async {
        final books = context.getBean<Books>();
        for (final held in [
          ['role_admin'],
          ['ROLE_Admin'],
          ['ADMIN'],
          ['BOOKS:WRITE'],
        ]) {
          await as(held, () async {
            expect(books.admin, _denied, reason: '$held');
            expect(books.write, _denied, reason: '$held');
            expect(books.securedWrite, _denied, reason: '$held');
            expect(context.getBean<Desk>().purge, _denied, reason: '$held');
          });
        }
      });
    });

    test('a cycle fails the start', () async {
      await _runner(noPrefixBeans)
          .withBean<RoleHierarchy>(
            () => RoleHierarchyImpl.fromHierarchy(
              'ROLE_A > ROLE_B\nROLE_B > ROLE_C\nROLE_C > ROLE_A',
            ),
          )
          .runAsync((started) async {
            expect(started.startupFailure, isNotNull);
            expect('${started.startupFailure}', contains('Cycle'));
          });
    });
  });

  group('any-of and all-of', () {
    // Spring: SecuredAuthorizationManager (any of its names).
    test('@Secured is any-of', () async {
      await _started(hierarchyBeans, (context) async {
        final books = context.getBean<Books>();
        await as(['ROLE_AUDITOR'], () async => expect(books.audit(), 'audit'));
        await as(['ROLE_ADMIN'], () async => expect(books.audit(), 'audit'));
        await as(['ROLE_EDITOR'], () async => expect(books.audit, _denied));
      });
    });

    // Spring: SecurityExpressionRoot.hasAnyAuthority / hasAllAuthorities /
    // hasAllRoles (AllAuthoritiesAuthorizationManager).
    test('hasAnyAuthority is any-of, hasAllAuthorities and hasAllRoles '
        'all-of', () async {
      await _started(hierarchyBeans, (context) async {
        final books = context.getBean<Books>();
        await as(['books:audit'], () async {
          expect(books.anyOf(), 'anyOf');
          expect(books.allOf, _denied);
        });
        await as(['ROLE_ADMIN'], () async {
          expect(books.anyOf(), 'anyOf');
          expect(books.allOf(), 'allOf');
          expect(books.allRoles, _denied);
        });
        await as(['ROLE_EDITOR'], () async {
          expect(books.anyOf, _denied);
          expect(books.allOf, _denied);
        });
        await as(['ROLE_ADMIN', 'ROLE_AUDITOR'], () async {
          expect(books.allRoles(), 'allRoles');
        });
        await as(['ROLE_AUDITOR'], () async {
          expect(books.allRoles, _denied);
        });
      });
    });

    test('and / or with the arguments', () async {
      await _started(hierarchyBeans, (context) async {
        final books = context.getBean<Books>();
        await as(['ROLE_READER'], () async {
          expect(books.shelf('public'), 'shelf public');
          expect(() => books.shelf('vault'), _denied);
          expect(books.own('ada'), 'own ada');
          expect(() => books.own('bob'), _denied);
        });
        await as(['ROLE_ADMIN'], () async {
          expect(books.own('bob'), 'own bob');
          expect(books.shelf('public'), 'shelf public');
        });
        await as(['ROLE_USER'], () async {
          expect(() => books.shelf('public'), _denied);
        });
      });
    });
  });

  group('the role prefix', () {
    // Spring: SecurityExpressionRoot.hasRole strips the prefix once.
    test("hasRole('ROLE_ADMIN') is hasRole('ADMIN'); a role still prefixed "
        'after that, or in hasAllRoles, fails the call', () async {
      await _started(hierarchyBeans, (context) async {
        final books = context.getBean<Books>();
        await as(['ROLE_ADMIN'], () async {
          expect(books.prefixed(), 'prefixed');
          expect(books.doublePrefixed, throwsArgumentError);
          expect(books.prefixedAll, throwsArgumentError);
        });
        await as(['ROLE_ROLE_ADMIN'], () async {
          expect(books.doublePrefixed, throwsArgumentError);
        });
      });
    });

    // Spring: GrantedAuthorityDefaults read by PrePostMethodSecurity-
    // Configuration and Jsr250MethodSecurityConfiguration.
    test(
      "GrantedAuthorityDefaults(''): roles are the names as written",
      () async {
        await _started(noPrefixBeans, (context) async {
          final plain = context.getBean<Plain>();
          await as(['ADMIN'], () async {
            expect(plain.role(), 'role');
            expect(plain.anyRole(), 'anyRole');
            expect(plain.allowed(), 'allowed');
            expect(plain.secured(), 'secured');
            expect(plain.allRoles, _denied);
            expect(plain.rolePrefixed, _denied);
          });
          await as(['ADMIN', 'AUDITOR'], () async {
            expect(plain.allRoles(), 'allRoles');
          });
          await as(['ROLE_ADMIN'], () async {
            expect(plain.role, _denied);
            expect(plain.anyRole, _denied);
            expect(plain.allowed, _denied);
            expect(plain.secured, _denied);
            expect(plain.rolePrefixed(), 'rolePrefixed');
          });
        });
      },
    );

    test("GrantedAuthorityDefaults('GROUP_') with a builder hierarchy of "
        'the same prefix', () async {
      await _started(customPrefixBeans, (context) async {
        final groups = context.getBean<Groups>();
        await as(['GROUP_ADMIN'], () async {
          expect(groups.member(), 'member');
          expect(groups.prefixed(), 'prefixed');
          expect(groups.anyRole(), 'anyRole');
          expect(groups.allRoles(), 'allRoles');
          expect(groups.allowed(), 'allowed');
          expect(groups.rolePrefixed, _denied);
        });
        await as(['GROUP_MEMBER'], () async {
          expect(groups.member(), 'member');
          expect(groups.allRoles, _denied);
        });
        await as(['ROLE_MEMBER', 'ROLE_ADMIN'], () async {
          expect(groups.member, _denied);
          expect(groups.allowed, _denied);
        });
        await as(['GROUP_ROLE_MEMBER'], () async {
          expect(groups.rolePrefixed(), 'rolePrefixed');
        });
      });
    });
  });

  // Spring 7's FACTOR_* authorities (FactorGrantedAuthority) are plain
  // names to every check.
  test('factor authorities satisfy only themselves', () async {
    await _started(hierarchyBeans, (context) async {
      final books = context.getBean<Books>();
      await as(
        [
          'FACTOR_PASSWORD',
          'FACTOR_BEARER',
          'FACTOR_AUTHORIZATION_CODE',
        ],
        () async {
          expect(books.factor(), 'factor');
          expect(books.admin, _denied);
          expect(books.read, _denied);
          expect(books.securedWrite, _denied);
          expect(context.getBean<Desk>().edit, _denied);
        },
      );
      await as(['FACTOR_BEARER'], () async => expect(books.factor, _denied));
      await as(['ROLE_ADMIN'], () async => expect(books.factor, _denied));
    });
  });

  // Spring: Jsr250AuthorizationManager.
  group('JSR-250', () {
    test('the method wins over the class', () async {
      await _started(hierarchyBeans, (context) async {
        final desk = context.getBean<Desk>();
        await as(['ROLE_EDITOR'], () async {
          expect(desk.edit(), 'edit');
          expect(desk.purge, _denied);
          expect(desk.status(), 'status');
          expect(desk.burn, _denied);
        });
        await as(['ROLE_ADMIN'], () async {
          expect(desk.edit(), 'edit');
          expect(desk.purge(), 'purge');
          expect(desk.burn, _denied);
        });
        await as(['ROLE_USER'], () async {
          expect(desk.edit, _denied);
          expect(desk.status(), 'status');
        });
      });
    });

    test('@PermitAll opens one method of a @DenyAll class; @RolesAllowed '
        'another', () async {
      await _started(hierarchyBeans, (context) async {
        final vault = context.getBean<Vault>();
        await as(['ROLE_ADMIN'], () async {
          expect(vault.open, _denied);
          expect(vault.peek(), 'peek');
          expect(vault.take(), 'take');
        });
        await as(['ROLE_USER'], () async {
          expect(vault.peek(), 'peek');
          expect(vault.take, _denied);
        });
      });
    });

    test('a role is prefixed as written; an empty list denies', () async {
      await _started(hierarchyBeans, (context) async {
        final desk = context.getBean<Desk>();
        await as(['ROLE_EDITOR', 'ROLE_ADMIN'], () async {
          expect(desk.prefixed, _denied);
          expect(desk.nobody, _denied);
        });
        await as(['ROLE_ROLE_EDITOR'], () async {
          expect(desk.prefixed(), 'prefixed');
        });
      });
    });

    test('the annotation of a superclass covers the subclass bean', () async {
      await _started(hierarchyBeans, (context) async {
        final archive = context.getBean<Archive>();
        await as(['ROLE_ADMIN'], () async {
          expect(archive.browse(), 'browse');
          expect(archive.guarded(), 'guarded');
        });
        await as(['ROLE_EDITOR'], () async {
          expect(archive.browse, _denied);
          expect(archive.guarded, _denied);
        });
      });
    });
  });

  // Spring: one interceptor per kind; every one that applies must grant.
  test('a class @PreAuthorize applies next to a method @Secured or '
      '@PermitAll', () async {
    await _started(hierarchyBeans, (context) async {
      final mixed = context.getBean<Mixed>();
      await as(['ROLE_AUDITOR'], () async {
        expect(mixed.audited, _denied);
        expect(mixed.open, _denied);
        expect(mixed.plain, _denied);
      });
      await as(['ROLE_ADMIN'], () async {
        expect(mixed.audited, _denied);
        expect(mixed.open(), 'open');
        expect(mixed.plain(), 'plain');
      });
      await as(['ROLE_ADMIN', 'ROLE_AUDITOR'], () async {
        expect(mixed.audited(), 'audited');
      });
    });
  });

  group('expressions fail closed', () {
    test(
      'a result that is no boolean, null, or an error never grants',
      () async {
        await _started(hierarchyBeans, (context) async {
          final books = context.getBean<Books>();
          await as(['ROLE_ADMIN'], () async {
            expect(books.notBoolean, throwsArgumentError);
            // Spring abstains on null and lets the call through.
            expect(books.nullResult, throwsArgumentError);
            expect(books.failing, throwsArgumentError);
          });
        });
      },
    );

    test('no authentication at all fails before any expression', () async {
      await _started(hierarchyBeans, (context) async {
        await SecurityContextHolder.runWithContext(() async {
          for (final call in [
            context.getBean<Books>().notBoolean,
            context.getBean<Books>().write,
            context.getBean<Desk>().status,
            context.getBean<Vault>().peek,
          ]) {
            expect(
              call,
              throwsA(isA<AuthenticationCredentialsNotFoundException>()),
            );
          }
        });
      });
    });
  });
}
