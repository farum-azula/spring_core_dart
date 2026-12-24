import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/update_interceptor.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication_converter.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';
import 'package:spring_security_core/spring_security_core.dart';

const _log = SpringLog('spring.telegram.bot.security');

/// Runs each update with its authentication in the `SecurityContext`:
/// the first answer of the [converters] (the sender's
/// `TelegramAuthentication` by default), else anonymous. The routes'
/// `from:`, `@PreAuthorize` and `SecurityContextHolder` read it, in the
/// update's zone only: two updates handled at once never see each
/// other's user.
///
/// A denial (`AccessDeniedException`, or an `AuthenticationException` such
/// as the one of a non-nullable `@AuthenticationPrincipal()` parameter
/// of an anonymous update) no `@MessageExceptionHandler` took
/// ends the update, logged at info: the user gets no answer but the
/// alert of a press ([AccessDeniedAnswer]).
///
/// The first of the update interceptors ([order]), so the others see the
/// user.
///
/// Spring (Java): `SecurityContextChannelInterceptor` of
/// spring-security-messaging, with `ExceptionTranslationFilter`'s part.
final class TelegramSecurityInterceptor implements UpdateInterceptor, Ordered {
  /// The interceptor, the authentication decided by [converters].
  TelegramSecurityInterceptor(List<TelegramAuthenticationConverter> converters)
    : converters = List.unmodifiable(converters);

  /// The order of the interceptor among the update interceptors: before
  /// the application's.
  static const int securityOrder = -100;

  /// The converters, in order.
  final List<TelegramAuthenticationConverter> converters;

  static final List<GrantedAuthority> _anonymous = [
    SimpleGrantedAuthority('ROLE_ANONYMOUS'),
  ];

  @override
  int get order => securityOrder;

  @override
  Future<bool> intercept(
    GenericMessage<Object?> message,
    Future<bool> Function() proceed,
  ) async {
    final context = BotContext.of(message);
    final authentication = await _authenticationOf(context);
    final security = SecurityContextImpl()..authentication = authentication;
    try {
      return await SecurityContextHolder.runWithContext(proceed, security);
    } on AccessDeniedException catch (denied) {
      return _denied(context, authentication, denied.message);
    } on AuthenticationException catch (missing) {
      return _denied(context, authentication, missing.message);
    }
  }

  bool _denied(BotContext context, Authentication authentication, String why) {
    _log.info(
      'The update ${context.update.updateId} of ${authentication.name} '
      'was denied: $why',
    );
    return true;
  }

  Future<Authentication> _authenticationOf(BotContext context) async {
    for (final converter in converters) {
      if (await converter.convert(context) case final authentication?) {
        return authentication;
      }
    }
    return AnonymousAuthenticationToken(
      'telegram',
      'anonymousUser',
      _anonymous,
    );
  }
}

/// Answers a press of an inline button whose handler was denied
/// (`AccessDeniedException`) with an alert, before the empty answer of
/// the presses no handler answered.
final class AccessDeniedAnswer
    with MessageInterception
    implements MessageHandlerInterceptor {
  /// The interceptor; [text] is the alert.
  const AccessDeniedAnswer([this.text = 'Access denied']);

  /// What the alert says.
  final String text;

  @override
  MessageInterception bind(MessageEndpoint endpoint, List<String> problems) =>
      this;

  @override
  Future<void> afterCompletion(
    GenericMessage<Object?> message,
    Object? error,
  ) async {
    final context = BotContext.of(message);
    final query = context.callbackQuery;
    if (error is! AccessDeniedException && error is! AuthenticationException ||
        query == null ||
        context.callbackAnswered) {
      return;
    }
    context.callbackAnswered = true;
    try {
      await context.send(
        AnswerCallbackQuery(
          callbackQueryId: query.id,
          text: text,
          showAlert: true,
        ),
      );
    } on Object catch (failure) {
      _log.debug(() => 'The answer to a denied press failed: $failure');
    }
  }
}
