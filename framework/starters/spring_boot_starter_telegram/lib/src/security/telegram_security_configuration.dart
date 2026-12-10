import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/security/security_arguments.dart';
import 'package:spring_boot_starter_telegram/src/security/sender_conditions.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication_converter.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_security_interceptor.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// The bot's security: each update runs with its sender's
/// authentication, and the expressions know `isChatAdmin()`.
@Configuration()
class TelegramSecurityConfiguration {
  /// Puts each update's authentication into the `SecurityContext`: the
  /// application's [converters] first, then the sender with `ROLE_USER`,
  /// `ROLE_ADMIN` for `spring.telegram.bot.admins`, and the authorities
  /// of the application's [mappers].
  @Bean()
  TelegramSecurityInterceptor telegramSecurityInterceptor(
    List<TelegramAuthenticationConverter> converters,
    List<TelegramAuthoritiesMapper> mappers,
    TelegramBotProperties properties,
    GrantedAuthorityDefaults? authorityDefaults,
  ) => TelegramSecurityInterceptor([
    ...converters,
    SenderAuthenticationConverter([
      ...TelegramAuthoritiesMapper.defaults(
        admins: properties.admins.toSet(),
        rolePrefix: authorityDefaults?.rolePrefix ?? 'ROLE_',
      ),
      ...mappers,
    ]),
  ]);

  /// `@AuthenticationPrincipal()`, `@CurrentSecurityContext()` and an
  /// `Authentication` parameter of the bot's handlers.
  @Bean()
  BotSecurityArgumentResolver botSecurityArgumentResolver() =>
      const BotSecurityArgumentResolver();

  /// The alert of a denied press.
  @Bean()
  AccessDeniedAnswer telegramAccessDeniedAnswer() => const AccessDeniedAnswer();

  /// The administrators fetched before a handler whose `@PreAuthorize`
  /// reads `isChatAdmin()`.
  @Bean()
  ChatAdministratorsPreload telegramChatAdministratorsPreload(
    TelegramChatDirectory directory,
  ) => ChatAdministratorsPreload(directory);

  /// The properties of a `TelegramUser` and `isChatAdmin()` in `from:`,
  /// `@PreAuthorize` and the other expressions; the directory is made when
  /// an expression first needs it, not with method security.
  @Bean()
  TelegramEvaluationContextExtension telegramEvaluationContextExtension(
    ObjectProvider<TelegramChatDirectory> directory,
  ) => TelegramEvaluationContextExtension(directory.getObject);
}
