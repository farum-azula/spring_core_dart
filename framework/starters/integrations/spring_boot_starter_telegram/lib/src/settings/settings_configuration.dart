import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_messages.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/settings/bot_settings_registrar.dart';

/// The bot's profile and settings.
@Configuration()
class TelegramSettingsConfiguration {
  /// Sets `spring.telegram.bot.profile.*` and `settings.*` at the start.
  @Bean()
  BotSettingsRegistrar telegramSettings(
    TelegramMessageHandler handler,
    TelegramBotProperties properties,
    BotMessages messages,
  ) => BotSettingsRegistrar(handler, properties, messages);
}
