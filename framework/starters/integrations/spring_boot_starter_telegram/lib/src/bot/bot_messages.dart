import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';

/// The application's messages in the language of the update's sender
/// (`BotContext.language`, their client's `language_code`), read from
/// the message source (`lib/resources/messages*.properties`), falling back
/// as it does (`pt-br`, `pt`, the default file).
///
/// ```dart
/// @BotController()
/// class NotesBot {
///   NotesBot(this.messages);
///
///   final BotMessages messages;
///
///   @CommandMapping('/start')
///   String start(User user) =>
///       messages.get('start.greeting', args: [user.firstName]);
/// }
/// ```
///
/// Spring (Java): `MessageSourceAccessor`, its locale the user's.
final class BotMessages {
  /// The messages of [messages].
  const BotMessages([this.messages]);

  /// The message source; `null` when the application has none.
  final MessageSource? messages;

  /// The message [code] with [args] in [language] (the sender's of the
  /// update being handled by default); [defaultMessage] when it has none.
  String get(
    String code, {
    List<Object?> args = const [],
    String? defaultMessage,
    String? language,
  }) {
    final source = messages;
    if (source == null) {
      return MessageFormat.format(
        defaultMessage ??
            (throw StateError(
              'No message source for the message $code: add '
              'lib/resources/messages.properties',
            )),
        args,
        locale: language ?? BotContext.current?.language,
      );
    }
    return source.getMessage(
      code,
      args: args,
      defaultMessage: defaultMessage,
      locale: language ?? BotContext.current?.language,
    );
  }

  /// [text] as it is, or, when it is a message key in braces
  /// (`{bot.name}`), the message in [language].
  String text(String text, {String? language}) => isKey(text)
      ? get(text.substring(1, text.length - 1), language: language)
      : text;

  /// Whether [text] is a message key in braces.
  static bool isKey(String text) =>
      text.length > 2 && text.startsWith('{') && text.endsWith('}');
}
