import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';

/// Brings the bot's updates: long polling, a webhook, Telegram
/// Serverless's calls. Each update goes to the callback given to [start],
/// whose future completes when the update was handled; the source
/// confirms it then.
abstract interface class UpdateSource {
  /// Starts bringing updates to [deliver]; completes once started.
  Future<void> start(Future<void> Function(Update update) deliver);

  /// Stops bringing updates; completes when the delivered ones were
  /// handled.
  Future<void> stop();
}
