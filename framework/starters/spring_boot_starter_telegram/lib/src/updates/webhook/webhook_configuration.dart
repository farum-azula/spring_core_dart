import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/telegram_bot_runner.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/update_dispatcher.dart';
import 'package:spring_boot_starter_telegram/src/updates/webhook/webhook_update_source.dart';
import 'package:spring_web_dart/spring_web_dart.dart' show HttpHandler;

/// The webhook, and the runner that starts it with the application.
@Configuration()
class TelegramWebhookConfiguration {
  /// The webhook: `spring.telegram.bot.webhook.*`, asking for the kinds of
  /// update the handlers take. The start stops without a secret token, or
  /// without the web starter's server to answer Telegram.
  @Bean()
  WebhookUpdateSource webhookUpdateSource(
    TelegramClient client,
    TelegramBotProperties properties,
    TelegramMessageHandler handler,
    ListableBeanFactory beanFactory,
    Environment environment,
  ) {
    final webhook = properties.webhook;
    final secret = webhook.secretToken;
    if (secret == null || secret.isEmpty) {
      throw StateError(
        'spring.telegram.bot.webhook.secret-token is not set: give the '
        'webhook a secret of 1 to 256 of A-Za-z0-9_- from an environment '
        r'variable (secret-token: ${TELEGRAM_WEBHOOK_SECRET})',
      );
    }
    if (beanFactory.getBeanNamesForType(HttpHandler).isEmpty) {
      throw StateError(
        'spring.telegram.bot.updates: webhook needs a web server to answer '
        "Telegram's calls: add spring_boot_starter_web to the dependencies",
      );
    }
    try {
      return WebhookUpdateSource(
        client,
        secretToken: secret,
        path: webhook.path,
        contextPath: _contextPath(environment),
        url: webhook.url,
        register: webhook.register,
        allowedNetworks: webhook.allowedNetworks,
        replyInResponse: webhook.replyInResponse,
        maxConnections: webhook.maxConnections,
        dropPendingUpdates: webhook.dropPendingUpdates,
        allowedUpdates: () => [
          for (final kind in handler.updateKinds) kind.apiName,
        ],
      );
    } on ArgumentError catch (error) {
      throw StateError('spring.telegram.bot.webhook: ${error.message}');
    }
  }

  // server.context-path as the web starter reads it: '' for none or '/',
  // else with a leading '/' and no trailing one.
  static String _contextPath(Environment environment) {
    var value = environment.getProperty('server.context-path')?.trim() ?? '';
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    if (value.isNotEmpty && !value.startsWith('/')) {
      value = '/$value';
    }
    return value;
  }

  /// Starts the bot with the application (and sets the webhook), stops it
  /// with it.
  @Bean()
  TelegramBotRunner telegramBotRunner(
    TelegramClient client,
    TelegramMessageHandler handler,
    UpdateDispatcher dispatcher,
    WebhookUpdateSource source,
    TelegramBotProperties properties,
  ) => TelegramBotRunner(
    client,
    handler,
    dispatcher,
    source,
    resolveChatsAtStart: properties.chats.resolveAtStart,
  );
}
