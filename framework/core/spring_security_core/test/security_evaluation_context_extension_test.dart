// Spring Security's extension of the SpEL of the framework (repository
// queries, cache keys, rate limit keys), with the real security context: the
// root of each evaluation reads the user of the call it runs in (never one
// kept from another call), the functions answer as in `@PreAuthorize` with
// the handler's role hierarchy and prefix, the application's other
// extensions read the members of its principal, and an authentication given
// to the extension wins. The auto-configuration registers it as the bean
// securityEvaluationContextExtension; here an evaluation context is made as
// the data starter makes one for a query.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_security_core/spring_auto_configuration.dart';
import 'package:spring_security_core/spring_security_core.dart';
import 'package:test/test.dart';

// The principal of an application, read through an extension of its own.
final class Member {
  const Member(this.name, this.team);

  final String name;
  final String team;
}

final class _MemberExtension extends EvaluationContextExtension {
  const _MemberExtension();

  @override
  String get extensionId => 'members';

  @override
  void customize(StandardEvaluationContext context) =>
      context.addPropertyAccessor(
        FunctionPropertyAccessor<Member>(getters: {'team': (m) => m.team}),
      );
}

Authentication _user(String name, {List<String> roles = const []}) {
  final user = User.withUsername(
    name,
  ).password(null).roles(roles).build();
  return UsernamePasswordAuthenticationToken.authenticated(
    user,
    null,
    user.authorities,
  );
}

Future<T> _as<T>(Authentication? user, T Function() body) =>
    SecurityContextHolder.runWithContext(
      () async => body(),
      SecurityContextImpl(user),
    );

void main() {
  final parser = SpelExpressionParser();

  // What an expression of a query without arguments gives with [extension]
  // and [others], applied as the data starter applies them.
  Object? evaluate(
    SecurityEvaluationContextExtension extension,
    String text, {
    List<EvaluationContextExtension> others = const [],
  }) {
    final context = StandardEvaluationContext(const <Object?>[]);
    applyEvaluationContextExtensions(context, [extension, ...others]);
    return parser.parseExpression(text).getValue(context);
  }

  test('its id is security; it gives no properties and no functions', () {
    final extension = SecurityEvaluationContextExtension(
      MethodSecurityExpressionHandler.new,
    );
    expect(extension.extensionId, 'security');
    expect(extension.properties, isEmpty);
    expect(extension.functions, isEmpty);
    expect(extension.rootObject, isA<MethodSecurityExpressionRoot>());
  });

  test('each evaluation reads the user of its own call', () async {
    final extension = SecurityEvaluationContextExtension(
      MethodSecurityExpressionHandler.new,
    );
    expect(
      await _as(_user('ada'), () => evaluate(extension, 'authentication.name')),
      'ada',
    );
    expect(
      await _as(_user('bob'), () => evaluate(extension, 'authentication.name')),
      'bob',
    );
    expect(
      await _as(_user('ada'), () => evaluate(extension, 'principal.username')),
      'ada',
    );
    expect(
      await _as(null, () => evaluate(extension, 'authentication')),
      isNull,
    );
    expect(
      await _as(null, () => evaluate(extension, 'isAuthenticated()')),
      isFalse,
    );
    // A root made in one call, read in another, sees the second call's user:
    // it asks the security context when an expression reads it.
    final root = await _as(_user('ada'), () => extension.rootObject);
    expect(await _as(_user('bob'), () => root.authentication?.name), 'bob');
  });

  test('the functions of @PreAuthorize answer for the user', () async {
    final extension = SecurityEvaluationContextExtension(
      MethodSecurityExpressionHandler.new,
    );
    final editor = _user('ada', roles: ['EDITOR']);
    for (final (text, expected) in [
      ("hasRole('EDITOR')", true),
      ("hasRole('ADMIN')", false),
      ("hasAnyRole('ADMIN', 'EDITOR')", true),
      ("hasAuthority('ROLE_EDITOR')", true),
      ('isAuthenticated()', true),
      ('isFullyAuthenticated()', true),
      ('isAnonymous()', false),
      ('isRememberMe()', false),
      ("hasPermission(1, 'Note', 'read')", false),
    ]) {
      expect(
        await _as(editor, () => evaluate(extension, text)),
        expected,
        reason: text,
      );
    }
  });

  test('the role hierarchy and the prefix of the handler apply, and '
      "another extension reads the principal's members", () async {
    final extension = SecurityEvaluationContextExtension(
      () => MethodSecurityExpressionHandler(
        roleHierarchy: RoleHierarchyImpl.fromHierarchy('APP_ADMIN > APP_USER'),
        defaultRolePrefix: 'APP_',
      ),
    );
    final admin = TestingAuthenticationToken(
      const Member('ada', 'blue'),
      null,
      ['APP_ADMIN'],
    );
    expect(
      await _as(admin, () => evaluate(extension, "hasRole('USER')")),
      isTrue,
    );
    expect(
      await _as(
        admin,
        () => evaluate(
          extension,
          'principal.team',
          others: const [_MemberExtension()],
        ),
      ),
      'blue',
    );
    expect(
      await _as(admin, () => evaluate(extension, "security.hasRole('USER')")),
      isTrue,
    );
  });

  test('an authentication given to the extension is the user of every '
      'evaluation', () async {
    final extension = SecurityEvaluationContextExtension(
      MethodSecurityExpressionHandler.new,
      authentication: _user('system', roles: ['ADMIN']),
    );
    expect(
      await _as(_user('ada'), () => evaluate(extension, 'authentication.name')),
      'system',
    );
    expect(
      await _as(null, () => evaluate(extension, "hasRole('ADMIN')")),
      isTrue,
    );
  });

  test("with the auto-configuration's handler, the beans apply", () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withPropertyValues(['logging.level.root=warn'])
        .withBean<RoleHierarchy>(
          () => RoleHierarchyImpl.fromHierarchy('ROLE_ADMIN > ROLE_USER'),
        )
        .runAsync((started) async {
          final extension = started.context
              .getBean<SecurityEvaluationContextExtension>();
          expect(
            started.context.getBeanByName('securityEvaluationContextExtension'),
            same(extension),
          );
          expect(
            identical(
              extension.expressionHandler,
              started.context.getBean<MethodSecurityExpressionHandler>(),
            ),
            isTrue,
          );
          expect(
            await _as(
              _user('ada', roles: ['ADMIN']),
              () => evaluate(extension, "hasRole('USER')"),
            ),
            isTrue,
          );
        });
  });

  test('a bean of its type of the application replaces it', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withPropertyValues(['logging.level.root=warn'])
        .withUserConfiguration(
          BeanModule('app', [
            // As the generator registers a bean of the application: by its
            // class and the types it extends.
            BeanDefinition<SecurityEvaluationContextExtension>(
              name: 'systemExtension',
              types: const [
                SecurityEvaluationContextExtension,
                EvaluationContextExtension,
              ],
              create: (r) => SecurityEvaluationContextExtension(
                r.provider<MethodSecurityExpressionHandler>().getObject,
                authentication: _user('system'),
              ),
            ),
          ]),
        )
        .runAsync((started) async {
          final extensions = started.context
              .getBeansOfType<EvaluationContextExtension>()
              .values
              .whereType<SecurityEvaluationContextExtension>()
              .toList();
          expect(extensions, hasLength(1));
          expect(extensions.single.authentication?.name, 'system');
          expect(
            started.context.containsBean('securityEvaluationContextExtension'),
            isFalse,
          );
        });
  });
}
