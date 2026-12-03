import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/commands/command_menu.dart';

/// The command menu.
@Configuration()
class TelegramCommandsConfiguration {
  /// The menu of the handlers' commands, `spring.telegram.bot.commands.*`;
  /// the descriptions that are keys read from the message source.
  @Bean()
  CommandMenuRegistrar telegramCommandMenu(
    TelegramMessageHandler handler,
    TelegramBotProperties properties,
    MessageSource? messages,
  ) => CommandMenuRegistrar(
    handler,
    messages: messages,
    languages: properties.commands.languages,
  );
}
