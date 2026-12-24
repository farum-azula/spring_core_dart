import 'package:spring_boot_starter_telegram/src/security/telegram_authentication.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// Fills the security parameters of bot handlers, from the update's
/// `SecurityContext`: `@AuthenticationPrincipal()` (the principal, a
/// `TelegramUser` by default), `@CurrentSecurityContext()`, and a
/// parameter typed `Authentication` or `TelegramAuthentication`.
///
/// The principal and the authentication are `null` for an anonymous
/// update (a channel post) or a principal of another type; with
/// `errorOnInvalidType: true` the other type fails the handler. A
/// non-nullable parameter cannot take `null`, so there an anonymous
/// update (or no principal) throws `AuthenticationCredentialsNotFoundException`
/// and a principal of another type `AccessDeniedException`, which the
/// security interceptor ends as a denied update.
///
/// Spring (Java): `AuthenticationPrincipalArgumentResolver` and
/// `CurrentSecurityContextArgumentResolver` of spring-security-messaging.
final class BotSecurityArgumentResolver implements MessageArgumentResolver {
  /// The resolver; [trustResolver] tells anonymous updates.
  const BotSecurityArgumentResolver({
    this.trustResolver = const AuthenticationTrustResolverImpl(),
  });

  /// Tells anonymous updates, which get `null`.
  final AuthenticationTrustResolver trustResolver;

  static const _authenticationTypes = {Authentication, TelegramAuthentication};

  @override
  MessageArgument? bind(
    IntrospectedParameter parameter,
    List<String> problems,
  ) {
    if (parameter.annotations.any((a) => a is CurrentSecurityContext)) {
      return _securityContext;
    }
    final principalAnnotation = parameter.annotations
        .whereType<AuthenticationPrincipal>()
        .firstOrNull;
    final isAuthentication =
        parameter.annotations.isEmpty &&
        _authenticationTypes.contains(parameter.type.type);
    if (principalAnnotation == null && !isAuthentication) {
      return null;
    }
    return (message) => _authenticated(parameter, principalAnnotation);
  }

  static Object? _securityContext(GenericMessage<Object?> message) =>
      SecurityContextHolder.getContext();

  // The principal when [parameter] has [principalAnnotation], else the
  // authentication.
  Object? _authenticated(
    IntrospectedParameter parameter,
    AuthenticationPrincipal? principalAnnotation,
  ) {
    final authentication = SecurityContextHolder.getContext().authentication;
    final nullable = parameter.type.nullable;
    if (authentication == null || trustResolver.isAnonymous(authentication)) {
      return nullable ? null : throw _noPrincipal(parameter);
    }
    final value = principalAnnotation == null
        ? authentication
        : authentication.principal;
    if (value == null) {
      return nullable ? null : throw _noPrincipal(parameter);
    }
    if (!parameter.type.isInstance(value)) {
      if (!nullable) {
        throw AccessDeniedException(
          'The parameter ${parameter.name} needs a principal of type '
          '${parameter.type.type}, but the principal is a '
          '${value.runtimeType}',
        );
      }
      if (principalAnnotation?.errorOnInvalidType ?? false) {
        throw StateError(
          'The principal ${value.runtimeType} is not a '
          '${parameter.type.type}',
        );
      }
      return null;
    }
    return value;
  }

  static AuthenticationCredentialsNotFoundException _noPrincipal(
    IntrospectedParameter parameter,
  ) => AuthenticationCredentialsNotFoundException(
    'The parameter ${parameter.name} needs the principal of a logged-in '
    'user, and there is none',
  );
}
