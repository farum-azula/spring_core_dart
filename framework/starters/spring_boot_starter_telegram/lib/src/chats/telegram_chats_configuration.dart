import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_resolver.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';

/// The chat directory: what the bot knows of chats.
@Configuration()
class TelegramChatsConfiguration {
  /// The directory, `spring.telegram.bot.chats.*`; the application's
  /// [TelegramChatResolver]s come before the built-in ones.
  @Bean()
  TelegramChatDirectory telegramChatDirectory(
    TelegramClient client,
    TelegramBotProperties properties,
    List<TelegramChatResolver> resolvers,
  ) => TelegramChatDirectory(
    client,
    resolvers: resolvers,
    cacheTtl: properties.chats.cacheTtl,
    adminCache: properties.chats.adminCache,
  );
}
