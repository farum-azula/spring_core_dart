import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/telegram_bot_runner.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/update_dispatcher.dart';
import 'package:spring_boot_starter_telegram/src/updates/polling/long_polling_update_source.dart';

/// Long polling, and the runner that starts it with the application.
@Configuration()
class LongPollingConfiguration {
  /// The source: `spring.telegram.bot.polling.*`, asking for the kinds of
  /// update the handlers take.
  @Bean()
  LongPollingUpdateSource longPollingUpdateSource(
    TelegramClient client,
    TelegramBotProperties properties,
    TelegramMessageHandler handler,
  ) => LongPollingUpdateSource(
    client,
    timeout: properties.polling.timeout,
    limit: properties.polling.limit,
    dropPendingUpdates: properties.polling.dropPendingUpdates,
    allowedUpdates: () => [
      for (final kind in handler.updateKinds) kind.apiName,
    ],
  );

  /// Starts the bot with the application, stops it with it.
  @Bean()
  TelegramBotRunner telegramBotRunner(
    TelegramClient client,
    TelegramMessageHandler handler,
    UpdateDispatcher dispatcher,
    LongPollingUpdateSource source,
    TelegramBotProperties properties,
  ) => TelegramBotRunner(
    client,
    handler,
    dispatcher,
    source,
    resolveChatsAtStart: properties.chats.resolveAtStart,
  );
}
