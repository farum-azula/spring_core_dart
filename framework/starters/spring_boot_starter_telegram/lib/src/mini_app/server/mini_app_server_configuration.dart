import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_token.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/properties/telegram_mini_app_properties.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/mini_app_arguments.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/mini_app_authentication.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/mini_app_authentication_filter.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/mini_app_menu_button.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_init_data_verifier.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_mini_app.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_authentication_converter.dart';
import 'package:spring_boot_starter_telegram/src/security/telegram_security_interceptor.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

const _log = SpringLog('spring.telegram.mini-app');

/// The Mini App's server side: its endpoints' authentication, their
/// arguments, its address and buttons, its menu button and its front's
/// files.
@Configuration()
class TelegramMiniAppServerConfiguration {
  /// How a request of the Mini App is authenticated: its init data
  /// checked with the bot's token and `spring.telegram.mini-app
  /// .auth-max-age`, its user with the bot's authorities. Without the
  /// token every request is refused, and the start says so.
  @Bean()
  MiniAppAuthentication miniAppAuthentication(
    TelegramBotProperties bot,
    TelegramSecurityInterceptor security,
    TelegramMiniAppProperties miniApp,
  ) {
    final token = bot.token?.trim() ?? '';
    if (token.isEmpty) {
      _log.error(
        "spring.telegram.bot.token is not set: the Mini App's requests are "
        'refused (401), their init data cannot be checked',
      );
    }
    return MiniAppAuthentication(
      token.isEmpty
          ? null
          : TelegramInitDataVerifier(
              BotToken(token),
              maxAge: miniApp.authMaxAge,
            ),
      security.converters.whereType<SenderAuthenticationConverter>().last,
      path: miniApp.path,
    );
  }

  /// The filter of the Mini App's requests (`401` without valid init
  /// data), on the server's filters: only without Spring Security's chain
  /// (the web security starter), where the generator puts it instead.
  @Bean()
  @ConditionalOnMissingBean.named('securityFilterChain')
  MiniAppAuthenticationFilter miniAppAuthenticationFilter(
    MiniAppAuthentication authentication,
  ) => MiniAppAuthenticationFilter(authentication);

  /// `TelegramInitData`, `@AuthenticationPrincipal() TelegramUser` and
  /// `TelegramAuthentication` in the controllers.
  @Bean()
  MiniAppArgumentResolver miniAppArgumentResolver() =>
      const MiniAppArgumentResolver();

  /// The Mini App's address and buttons.
  @Bean()
  TelegramMiniApp telegramMiniApp(TelegramMiniAppProperties miniApp) =>
      TelegramMiniApp(switch (miniApp.url?.trim()) {
        final url? when url.isNotEmpty => url,
        _ => null,
      });

  /// `spring.telegram.mini-app.menu-button`.
  @Bean()
  MiniAppMenuButtonRegistrar miniAppMenuButton(
    TelegramMessageHandler handler,
    TelegramMiniApp miniApp,
    TelegramMiniAppProperties properties,
  ) => MiniAppMenuButtonRegistrar(
    handler,
    miniApp,
    enabled: properties.menuButton,
    text: properties.menuButtonText,
  );

  /// The front's build (`spring.telegram.mini-app.static-location`),
  /// served by the web starter after its own static resources.
  @Bean()
  StaticResourceLocations miniAppFront(TelegramMiniAppProperties miniApp) =>
      StaticResourceLocations([
        'file:${miniApp.staticLocation.replaceFirst(RegExp(r'/*$'), '')}/',
      ]);
}
