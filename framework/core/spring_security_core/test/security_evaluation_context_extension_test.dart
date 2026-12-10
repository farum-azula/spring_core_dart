// Spring Security's extension of the SpEL of repository queries, with the
// real security context: the root of each evaluation reads the user of the
// call it runs in (never one kept from another call), the functions answer
// as in `@PreAuthorize` with the handler's role hierarchy, prefix and
// customizers, and an authentication given to the extension wins. The data
// starter applies it to a query (the build writes the glue); here an
// evaluation context is made as the starter makes one for the root.
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_security_core/spring_auto_configuration.dart';
import 'package:spring_security_core/spring_security_core.dart';
import 'package:test/test.dart';

// The principal of an application, read through a customizer.
final class Member {
  const Member(this.name, this.team);

  final String name;
  final String team;
}

final class _Customizer implements SecurityExpressionContextCustomizer {
  const _Customizer();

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

  // What an expression of a query gives with [extension]: its root, and
  // what it customizes, as the data starter applies them.
  Object? evaluate(SecurityEvaluationContextExtension extension, String text) {
    final context = StandardEvaluationContext(extension.rootObject);
    extension.customize(context);
    return parser.parseExpression(text).getValue(context);
  }

  test('its id is security; it gives no properties and no functions', () {
    final extension = SecurityEvaluationContextExtension(
      MethodSecurityExpressionHandler(),
    );
    expect(extension.extensionId, 'security');
    expect(extension.properties, isEmpty);
    expect(extension.functions, isEmpty);
    expect(extension.rootObject, isA<MethodSecurityExpressionRoot>());
  });

  test('each evaluation reads the user of its own call', () async {
    final extension = SecurityEvaluationContextExtension(
      MethodSecurityExpressionHandler(),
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
      MethodSecurityExpressionHandler(),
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

  test('the role hierarchy, the prefix and the customizers of the '
      'handler apply', () async {
    final extension = SecurityEvaluationContextExtension(
      MethodSecurityExpressionHandler(
        roleHierarchy: RoleHierarchyImpl.fromHierarchy('APP_ADMIN > APP_USER'),
        defaultRolePrefix: 'APP_',
        customizers: const [_Customizer()],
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
      await _as(admin, () => evaluate(extension, 'principal.team')),
      'blue',
    );
  });

  test('an authentication given to the extension is the user of every '
      'evaluation', () async {
    final extension = SecurityEvaluationContextExtension(
      MethodSecurityExpressionHandler(),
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
          final extension = SecurityEvaluationContextExtension(
            started.context.getBean<MethodSecurityExpressionHandler>(),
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
}
