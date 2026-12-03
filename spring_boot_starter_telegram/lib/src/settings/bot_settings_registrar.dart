import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_messages.dart';
import 'package:spring_boot_starter_telegram/src/bot/telegram_message_handler.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_bot_properties.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/dispatch/telegram_bot_runner.dart';

const _log = SpringLog('spring.telegram.bot.settings');

/// One text of the profile: its property, its limit, how it is read and
/// set.
typedef _ProfileText = ({
  String property,
  int limit,
  String? Function(TelegramProfileProperties profile) value,
  Future<String> Function(TelegramClient client, String? language) read,
  Future<void> Function(TelegramClient client, String text, String? language)
  write,
});

final List<_ProfileText> _texts = [
  (
    property: 'name',
    limit: 64,
    value: (profile) => profile.name,
    read: (client, language) async =>
        (await client.getMyName(languageCode: language)).name,
    write: (client, text, language) =>
        client.setMyName(name: text, languageCode: language),
  ),
  (
    property: 'description',
    limit: 512,
    value: (profile) => profile.description,
    read: (client, language) async =>
        (await client.getMyDescription(languageCode: language)).description,
    write: (client, text, language) =>
        client.setMyDescription(description: text, languageCode: language),
  ),
  (
    property: 'short-description',
    limit: 120,
    value: (profile) => profile.shortDescription,
    read: (client, language) async => (await client.getMyShortDescription(
      languageCode: language,
    )).shortDescription,
    write: (client, text, language) => client.setMyShortDescription(
      shortDescription: text,
      languageCode: language,
    ),
  ),
];

/// Sets the bot's profile (`spring.telegram.bot.profile.*`: its name and
/// descriptions, in the default language and in each of
/// `spring.telegram.bot.languages` when one is a message key) where it
/// differs from Telegram's, and its settings (`spring.telegram.bot
/// .settings.*`, `setMySettings`) when one is set, at the start, right
/// after the bot's runner. A text over Telegram's limit stops the start;
/// Telegram out of reach is a warning. A bot without routes sets nothing.
final class BotSettingsRegistrar
    implements InitializingBean, ApplicationRunner, Ordered {
  /// The registrar of [properties], for the bot of [handler].
  BotSettingsRegistrar(this.handler, this.properties, this.messages);

  /// The bot's handlers (its client; without routes, no bot).
  final TelegramMessageHandler handler;

  /// The bot's properties.
  final TelegramBotProperties properties;

  /// Reads the texts that are message keys.
  final BotMessages messages;

  // Each text set and each language it is set in: a message key in the
  // default one and in each of `spring.telegram.bot.languages`, another
  // text in the default one.
  Iterable<(_ProfileText, String, String?)> get _wanted sync* {
    for (final text in _texts) {
      final value = text.value(properties.profile);
      if (value == null) {
        continue;
      }
      yield (text, value, null);
      if (BotMessages.isKey(value)) {
        for (final language in properties.languages) {
          yield (text, value, language);
        }
      }
    }
  }

  @override
  int get order => TelegramBotRunner.runnerOrder + 2;

  /// A text over Telegram's limit, or a message key without a message
  /// (or without a message source), in any language, stops the start.
  @override
  void afterPropertiesSet() {
    final problems = <String>[];
    for (final (text, value, language) in _wanted) {
      final property = 'spring.telegram.bot.profile.${text.property}';
      final where = language == null ? '' : ' in $language';
      final String resolved;
      try {
        resolved = messages.text(value, language: language);
      } on NoSuchMessageException {
        problems.add('$property$where: no message $value');
        continue;
      } on StateError {
        problems.add(
          '$property: $value is a message key, and there is no message '
          'source',
        );
        continue;
      }
      if (resolved.length > text.limit) {
        problems.add(
          '$property$where has ${resolved.length} characters (at most '
          '${text.limit})',
        );
      }
    }
    if (problems.isNotEmpty) {
      throw StateError('Invalid bot profile:\n  - ${problems.join('\n  - ')}');
    }
  }

  @override
  Future<void> run(ApplicationArguments arguments) async {
    if (handler.handler.handlers.isEmpty) {
      return;
    }
    final client = handler.client;
    try {
      for (final (text, value, language) in _wanted) {
        final wanted = messages.text(value, language: language);
        if (await text.read(client, language) != wanted) {
          await text.write(client, wanted, language);
          _log.info(
            "The bot's ${text.property}"
            '${language == null ? '' : ' ($language)'}: $wanted',
          );
        }
      }
    } on Object catch (error) {
      _log.warning("The bot's profile is not set: $error");
    }
    await _applySettings(client);
  }

  Future<void> _applySettings(TelegramClient client) async {
    final settings = properties.settings;
    if (!settings.isSet) {
      return;
    }
    try {
      await client.execute(
        SetMySettings(
          supportsInlineQueries: settings.supportsInlineQueries,
          inlineQueryPlaceholder: settings.inlineQueryPlaceholder,
          needsInlineQueryLocation: settings.needsInlineQueryLocation,
          inlineFeedbackShareDenominator:
              settings.inlineFeedbackShareDenominator,
          canJoinGroups: settings.canJoinGroups,
          canReadAllGroupMessages: settings.canReadAllGroupMessages,
          canConnectToBusiness: settings.canConnectToBusiness,
          canManageBots: settings.canManageBots,
          supportsGuestQueries: settings.supportsGuestQueries,
          supportsJoinRequestQueries: settings.supportsJoinRequestQueries,
          hasTopicsEnabled: settings.hasTopicsEnabled,
          allowsUsersToCreateTopics: settings.allowsUsersToCreateTopics,
          hasTopicSidebar: settings.hasTopicSidebar,
          canCommunicateWithBots: settings.canCommunicateWithBots,
          callbackQueryMode: settings.callbackQueryMode,
        ),
      );
      _log.info("The bot's settings are set");
    } on Object catch (error) {
      _log.warning("The bot's settings are not set: $error");
    }
  }
}
