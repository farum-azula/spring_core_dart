import 'package:spring_boot_starter_oauth2_client/spring_boot_starter_oauth2_client.dart'
    show OAuth2AuthenticationToken;
import 'package:spring_boot_starter_security/src/jwt/bearer.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// Fills the security parameters of controller methods: those marked
/// [AuthenticationPrincipal] or [CurrentSecurityContext], and those whose
/// type is `Authentication` or one of the built-in token classes.
///
/// The auto-configuration registers it with the web starter. An
/// `Authentication` parameter gets the current one, or `null` for an
/// anonymous user, no user, or a token of another class.
///
/// Spring (Java): `AuthenticationPrincipalArgumentResolver` and
/// `CurrentSecurityContextArgumentResolver`.
final class SecurityArgumentResolver implements HandlerMethodArgumentResolver {
  /// A resolver using [trustResolver] to recognise anonymous users.
  const SecurityArgumentResolver({
    this.trustResolver = const AuthenticationTrustResolverImpl(),
  });

  /// Tells anonymous users, who get `null`, from real logins.
  final AuthenticationTrustResolver trustResolver;

  static const _authenticationTypes = {
    Authentication,
    AbstractAuthenticationToken,
    UsernamePasswordAuthenticationToken,
    JwtAuthenticationToken,
    OAuth2AuthenticationToken,
    TestingAuthenticationToken,
    AnonymousAuthenticationToken,
  };

  @override
  bool supportsParameter(MethodParameter parameter) =>
      parameter.annotations.any(
        (a) => a is AuthenticationPrincipal || a is CurrentSecurityContext,
      ) ||
      _authenticationTypes.contains(parameter.type.type);

  @override
  Object? resolveArgument(
    MethodParameter parameter,
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) {
    final context = SecurityContextHolder.getContext();
    if (parameter.annotations.any((a) => a is CurrentSecurityContext)) {
      return context;
    }
    final authentication = context.authentication;
    final principalAnnotation = parameter.annotations
        .whereType<AuthenticationPrincipal>()
        .firstOrNull;
    if (principalAnnotation == null) {
      // An Authentication-typed parameter: the user, null when anonymous.
      return authentication == null ||
              trustResolver.isAnonymous(authentication) ||
              !parameter.type.isInstance(authentication)
          ? null
          : authentication;
    }
    final nullable = parameter.type.nullable;
    if (authentication == null || trustResolver.isAnonymous(authentication)) {
      return nullable ? null : throw _noPrincipal(parameter);
    }
    final principal = authentication.principal;
    if (principal == null) {
      return nullable ? null : throw _noPrincipal(parameter);
    }
    if (!parameter.type.isInstance(principal)) {
      if (!nullable) {
        throw AccessDeniedException(
          'The parameter ${parameter.name} needs a principal of type '
          '${parameter.type.type}, but the principal is a '
          '${principal.runtimeType}',
        );
      }
      if (principalAnnotation.errorOnInvalidType) {
        throw StateError(
          'The principal ${principal.runtimeType} is not a '
          '${parameter.type.type}',
        );
      }
      return null;
    }
    return principal;
  }

  static AuthenticationCredentialsNotFoundException _noPrincipal(
    MethodParameter parameter,
  ) => AuthenticationCredentialsNotFoundException(
    'The parameter ${parameter.name} needs the principal of a logged-in '
    'user, and there is none',
  );
}
