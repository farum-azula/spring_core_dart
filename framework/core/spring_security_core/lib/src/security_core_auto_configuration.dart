import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_security_core/src/authentication/authentication_manager.dart';
import 'package:spring_security_core/src/authentication/events.dart';
import 'package:spring_security_core/src/authentication/password_checks.dart';
import 'package:spring_security_core/src/authorization/authorization_manager.dart';
import 'package:spring_security_core/src/config/security_core_properties.dart';
import 'package:spring_security_core/src/crypto/password_encoder.dart';
import 'package:spring_security_core/src/data/security_evaluation_context_extension.dart';
import 'package:spring_security_core/src/method/expression_handler.dart';
import 'package:spring_security_core/src/method/method_security_interceptor.dart';
import 'package:spring_security_core/src/userdetails/user_details_service.dart';

const _source = 'package:spring_security_core#SecurityCoreAutoConfiguration';

/// The position of method security among the advice wrapped around a bean
/// method: before every other advice.
///
/// So `@Cacheable`, `@Validated` and the application's own aspects run
/// only for an authorized call, and a cached result is never returned to
/// someone who may not call the method. An aspect that must run before
/// the security check needs a lower order than this value.
///
/// It is [AdvisorOrder.methodSecurity], before the retries too: a denied
/// call is checked once and never retried (unlike Spring, where the
/// retries come first).
///
/// Spring (Java): `AuthorizationInterceptorsOrder.FIRST` + 100.
const int methodSecurityAdvisorOrder = AdvisorOrder.methodSecurity;

/// Changes the prefix that role checks add, `ROLE_` by default.
///
/// `hasRole('ADMIN')` looks for the authority `ROLE_ADMIN`. When your
/// authorities are named differently, for example plain `ADMIN` from an
/// external directory, declare a bean of this type: `hasRole`,
/// `hasAnyRole` and `hasAllRoles` in method security expressions and in
/// the web starter's rules, and `@RolesAllowed`, then use your prefix.
/// `@Secured` and the `hasAuthority` checks take full names and do not
/// use it.
///
/// ```dart
/// // Roles are stored without a prefix: hasRole('ADMIN') finds 'ADMIN'.
/// @Bean()
/// GrantedAuthorityDefaults authorityDefaults() =>
///     const GrantedAuthorityDefaults('');
/// ```
///
/// Spring (Java):
/// ```java
/// @Bean
/// static GrantedAuthorityDefaults authorityDefaults() {
///   return new GrantedAuthorityDefaults("");
/// }
/// ```
final class GrantedAuthorityDefaults {
  /// Role checks add [rolePrefix] to role names.
  const GrantedAuthorityDefaults(this.rolePrefix);

  /// The prefix added to role names; `''` adds none.
  final String rolePrefix;
}

// The application has users or providers of its own to authenticate with.
final class _OnAuthenticationSources implements Condition {
  const _OnAuthenticationSources();

  @override
  bool matches(ConditionContext context) =>
      context.beanFactory.getBeanNamesForType(UserDetailsService).isNotEmpty ||
      context.beanFactory
          .getBeanNamesForType(AuthenticationProvider)
          .isNotEmpty;
}

/// The beans this package adds to every application that depends on it;
/// they switch method security and password logins on without any setup.
///
/// - **Method security**: the interceptor behind `@PreAuthorize`,
///   `@PostAuthorize`, `@Secured`, `@PreFilter`, `@PostFilter` and the
///   JSR-250 `@RolesAllowed`, `@PermitAll` and `@DenyAll`, its advisor,
///   and a startup check that every expression parses and every bean with
///   such annotations is proxied. The application can add a
///   `RoleHierarchy`, a `PermissionEvaluator`, `GrantedAuthorityDefaults`
///   and `EvaluationContextExtension` instances as beans, or replace the
///   `MethodSecurityExpressionHandler`.
/// - **The user in the other expressions**: the
///   `SecurityEvaluationContextExtension`, which gives the queries, the
///   cache annotations and the rate limit keys `principal`,
///   `authentication` and the functions of `@PreAuthorize`.
/// - **Authentication events**: an `AuthenticationEventPublisher` that
///   publishes `AuthenticationSuccessEvent` and the failure events as
///   application events, unless the application declares its own.
/// - **An `AuthenticationManager`**, when the application declares a
///   `UserDetailsService` or `AuthenticationProvider` instances and no manager.
///   With providers, a `ProviderManager` over all of them. Otherwise a
///   `DaoAuthenticationProvider` over the user service, with the
///   `PasswordEncoder` bean (the delegating encoder without one), storing
///   upgraded hashes through a `UserDetailsPasswordService` bean or the
///   user service itself when it is one.
/// - **A `PasswordCheckLimiter`**: the password checks running at once
///   (`spring.security.password-checks.max-concurrent`, half the
///   processors by default) and waiting
///   (`spring.security.password-checks.max-queued`, eight times that);
///   above them a login is refused at once (503 from the security
///   starter). Not in Spring Boot.
///
/// Spring (Java): parts of `@EnableMethodSecurity` and
/// `AuthenticationConfiguration`. Spring needs `@EnableMethodSecurity`,
/// with `securedEnabled` and `jsr250Enabled` for `@Secured` and the
/// JSR-250 annotations; here the dependency is enough for all of them, so
/// an annotation is never silently ignored.
final securityCoreAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<PasswordCheckLimiter>(
    name: 'passwordCheckLimiter',
    factoryMethodName: 'passwordCheckLimiter',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.passwordCheckLimiter', [
        ConditionalOnMissingBean(PasswordCheckLimiter),
      ]),
    ],
    create: (r) {
      final checks = r.dependency<PasswordChecksProperties>();
      return PasswordCheckLimiter(
        maxConcurrent: checks.maxConcurrent,
        maxQueued: checks.maxQueued,
      );
    },
  ),
  BeanDefinition<MethodSecurityExpressionHandler>(
    name: 'methodSecurityExpressionHandler',
    factoryMethodName: 'methodSecurityExpressionHandler',
    types: const [MethodSecurityExpressionHandler, SmartInitializingSingleton],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.methodSecurityExpressionHandler', [
        ConditionalOnMissingBean(MethodSecurityExpressionHandler),
      ]),
    ],
    create: (r) => MethodSecurityExpressionHandler(
      introspector: r.optionalDependency<Introspector>(),
      beanFactory: r.dependency<BeanFactory>(),
      roleHierarchy:
          r.optionalDependency<RoleHierarchy>() ?? const NullRoleHierarchy(),
      permissionEvaluator:
          r.optionalDependency<PermissionEvaluator>() ??
          const DenyAllPermissionEvaluator(),
      defaultRolePrefix:
          r.optionalDependency<GrantedAuthorityDefaults>()?.rolePrefix ??
          'ROLE_',
      // Read at the first expression and at the end of the start: an
      // extension's beans are not made with the advice.
      extensions: lazyEvaluationContextExtensions(
        r.provider<EvaluationContextExtension>(),
      ),
    ),
  ),
  BeanDefinition<SecurityEvaluationContextExtension>(
    name: 'securityEvaluationContextExtension',
    types: const [
      SecurityEvaluationContextExtension,
      EvaluationContextExtension,
    ],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.securityEvaluationContextExtension', [
        ConditionalOnMissingBean(SecurityEvaluationContextExtension),
      ]),
    ],
    create: (r) => SecurityEvaluationContextExtension(
      r.provider<MethodSecurityExpressionHandler>().getObject,
    ),
  ),
  BeanDefinition<MethodSecurityInterceptor>(
    name: 'methodSecurityInterceptor',
    types: const [MethodSecurityInterceptor, MethodInterceptor],
    source: _source,
    create: (r) => MethodSecurityInterceptor(
      r.dependency<MethodSecurityExpressionHandler>(),
    ),
  ),
  BeanDefinition<MethodSecurityValidator>(
    name: 'methodSecurityValidator',
    types: const [
      MethodSecurityValidator,
      BeanPostProcessor,
      BeanFactoryAware,
      Ordered,
    ],
    source: _source,
    create: (r) {
      final factory = r.dependency<BeanFactory>();
      return MethodSecurityValidator(
        () => factory.getBean<MethodSecurityInterceptor>(),
      );
    },
  ),
  BeanDefinition<DefaultPointcutAdvisor>(
    name: 'methodSecurityAdvisor',
    types: const [DefaultPointcutAdvisor, PointcutAdvisor, Advisor, Ordered],
    source: _source,
    create: (r) => DefaultPointcutAdvisor(
      const MethodSecurityPointcut(),
      r.dependency<MethodSecurityInterceptor>(),
      order: methodSecurityAdvisorOrder,
    ),
  ),
  BeanDefinition<AuthenticationEventPublisher>(
    name: 'authenticationEventPublisher',
    factoryMethodName: 'authenticationEventPublisher',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.authenticationEventPublisher', [
        ConditionalOnMissingBean(AuthenticationEventPublisher),
      ]),
    ],
    create: (r) => DefaultAuthenticationEventPublisher(
      r.dependency<ApplicationEventPublisher>(),
    ),
  ),
  BeanDefinition<AuthenticationManager>(
    name: 'authenticationManager',
    factoryMethodName: 'authenticationManager',
    source: _source,
    conditions: const [
      ConditionGroup('$_source.authenticationManager', [
        ConditionalOnMissingBean(AuthenticationManager),
        _OnAuthenticationSources(),
      ]),
    ],
    create: (r) {
      final providers =
          r.optionalDependencyList<AuthenticationProvider>() ?? const [];
      final List<AuthenticationProvider> all;
      if (providers.isNotEmpty) {
        all = providers;
      } else {
        final users = r.dependency<UserDetailsService>();
        all = [
          DaoAuthenticationProvider(
            users,
            passwordEncoder: r.optionalDependency<PasswordEncoder>(),
            passwordCheckLimiter: r.optionalDependency<PasswordCheckLimiter>(),
            userDetailsPasswordService:
                r.optionalDependency<UserDetailsPasswordService>() ??
                (users is UserDetailsPasswordService
                    ? users as UserDetailsPasswordService
                    : null),
          ),
        ];
      }
      return ProviderManager(
        all,
        eventPublisher: r.dependency<AuthenticationEventPublisher>(),
      );
    },
  ),
];
