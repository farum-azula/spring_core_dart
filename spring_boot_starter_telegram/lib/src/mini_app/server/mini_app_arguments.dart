import 'package:spring_boot_starter_telegram/src/mini_app/server/mini_app_authentication_filter.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_init_data.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_user.dart';
import 'package:spring_security_core/spring_security_core.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// The Mini App's arguments of a controller's methods (APP-5):
/// `TelegramInitData` (the request's init data), `@AuthenticationPrincipal()
/// TelegramUser` and `TelegramAuthentication` (its user, the web security
/// starter not needed). `null` outside the Mini App's path, for a
/// nullable parameter; a non-nullable one there is a `401`.
///
/// ```dart
/// @RestController()
/// @RequestMapping('/api/notes')
/// class NotesController {
///   @GetMapping()
///   List<Note> mine(@AuthenticationPrincipal() TelegramUser user) =>
///       notes.of(user.id);
/// }
/// ```
final class MiniAppArgumentResolver implements HandlerMethodArgumentResolver {
  /// The resolver.
  const MiniAppArgumentResolver();

  @override
  bool supportsParameter(MethodParameter parameter) =>
      parameter.type.type == TelegramInitData ||
      parameter.type.type == TelegramAuthentication ||
      (parameter.type.type == TelegramUser &&
          parameter.annotations.any((a) => a is AuthenticationPrincipal));

  @override
  Object? resolveArgument(
    MethodParameter parameter,
    ServerHttpRequest request,
    ServerHttpResponse response,
  ) {
    final authentication = SecurityContextHolder.getContext().authentication;
    final type = parameter.type.type;
    final Object? value;
    if (type == TelegramInitData) {
      value = request.attributes[MiniAppAuthenticationFilter.attribute];
    } else if (authentication is! TelegramAuthentication) {
      value = null;
    } else {
      value = type == TelegramAuthentication
          ? authentication
          : authentication.principal;
    }
    if (value == null && !parameter.type.nullable) {
      throw ResponseStatusException(
        HttpStatus.unauthorized,
        '${parameter.name} needs the init data of the Mini App',
      );
    }
    return value;
  }
}
