import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/telegram_bot_runner.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/server/telegram_mini_app.dart';

const _log = SpringLog('spring.telegram.mini-app');

/// Sets the bot's menu button to open the Mini App at the start
/// (`spring.telegram.mini-app.menu-button: true`), where it differs from
/// Telegram's; without `spring.telegram.mini-app.url` the start stops.
/// Telegram out of reach is a warning; a bot without routes sets nothing.
final class MiniAppMenuButtonRegistrar
    implements InitializingBean, ApplicationRunner, Ordered {
  /// The registrar of [miniApp]'s menu button, its text [text].
  MiniAppMenuButtonRegistrar(
    this.handler,
    this.miniApp, {
    this.enabled = false,
    this.text = 'Open',
  });

  /// The bot's handlers (its client; without routes, no bot).
  final TelegramMessageHandler handler;

  /// The Mini App's address.
  final TelegramMiniApp miniApp;

  /// Whether the menu button opens the Mini App.
  final bool enabled;

  /// The button's text.
  final String text;

  @override
  int get order => TelegramBotRunner.runnerOrder + 3;

  @override
  void afterPropertiesSet() {
    if (enabled && miniApp.url == null) {
      throw StateError(
        'spring.telegram.mini-app.menu-button: true needs '
        'spring.telegram.mini-app.url, the public address of the Mini App',
      );
    }
  }

  @override
  Future<void> run(ApplicationArguments arguments) async {
    if (!enabled || !handler.hasRoutes) {
      return;
    }
    final wanted = miniApp.menuButton(text);
    try {
      final current = await handler.client.getChatMenuButton();
      if (current
          case MenuButtonWebApp(
            text: final shown,
            webApp: WebAppInfo(:final url),
          )
          when shown == wanted.text && url == wanted.webApp.url) {
        return;
      }
      await handler.client.setChatMenuButton(menuButton: wanted);
      _log.info('The menu button opens the Mini App: ${wanted.webApp.url}');
    } on Object catch (error) {
      _log.warning('The menu button is not set: $error');
    }
  }
}
