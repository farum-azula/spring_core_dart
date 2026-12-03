import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// Fills the security parameters of bot handlers, from the update's
/// `SecurityContext`: `@AuthenticationPrincipal()` (the principal, a
/// `TelegramUser` by default), `@CurrentSecurityContext()`, and a
/// parameter typed `Authentication` or `TelegramAuthentication`.
///
/// The principal and the authentication are `null` for an anonymous
/// update (a channel post) or a principal of another type; with
/// `errorOnInvalidType: true` the other type fails the handler.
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
  bool supportsParameter(IntrospectedParameter parameter) =>
      parameter.annotations.any(
        (a) => a is AuthenticationPrincipal || a is CurrentSecurityContext,
      ) ||
      (parameter.annotations.isEmpty &&
          _authenticationTypes.contains(parameter.type.type));

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) {
    final context = SecurityContextHolder.getContext();
    if (parameter.annotations.any((a) => a is CurrentSecurityContext)) {
      return context;
    }
    final authentication = context.authentication;
    if (authentication == null || trustResolver.isAnonymous(authentication)) {
      return null;
    }
    final principalAnnotation = parameter.annotations
        .whereType<AuthenticationPrincipal>()
        .firstOrNull;
    final value = principalAnnotation == null
        ? authentication
        : authentication.principal;
    if (value != null && !parameter.type.isInstance(value)) {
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
}
