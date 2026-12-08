import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';

/// A call the Bot API refused: its answer had `ok: false`.
///
/// A subtype says what the refusal means when the client knows
/// ([TelegramRetryAfterException], [TelegramChatMigratedException], ...);
/// which one is chosen by the `TelegramErrorClassifier` chain, so an
/// application can add its own.
///
/// ```dart
/// try {
///   await client.sendMessage(chatId: chatId, text: 'Saved');
/// } on TelegramForbiddenException {
///   await subscribers.remove(chatId); // the user blocked the bot
/// }
/// ```
class TelegramApiException implements Exception {
  /// The refusal of [method] with [errorCode] and [description].
  TelegramApiException({
    required this.method,
    required this.errorCode,
    required this.description,
    this.parameters,
  });

  /// The method called: `sendMessage`.
  final String method;

  /// Telegram's `error_code`: an HTTP status (400, 403, 429, ...).
  final int errorCode;

  /// Telegram's `description`: `Bad Request: chat not found`.
  final String description;

  /// What Telegram adds to some refusals (a wait, a migrated chat).
  final ResponseParameters? parameters;

  @override
  String toString() =>
      'TelegramApiException: $method failed with $errorCode: $description';
}

/// Too many requests: the call may be repeated after [retryAfter].
final class TelegramRetryAfterException extends TelegramApiException {
  /// The refusal of [method], to be repeated after [retryAfter].
  TelegramRetryAfterException({
    required super.method,
    required super.errorCode,
    required super.description,
    required this.retryAfter,
    super.parameters,
  });

  /// How long Telegram asks to wait.
  final Duration retryAfter;
}

/// The group became a supergroup: the chat is now [migrateToChatId].
final class TelegramChatMigratedException extends TelegramApiException {
  /// The refusal of [method] for a chat now known as [migrateToChatId].
  TelegramChatMigratedException({
    required super.method,
    required super.errorCode,
    required super.description,
    required this.migrateToChatId,
    super.parameters,
  });

  /// The supergroup's id.
  final int migrateToChatId;
}

/// An edit that changes nothing: the message already is so.
final class TelegramMessageNotModifiedException extends TelegramApiException {
  /// The refusal of [method].
  TelegramMessageNotModifiedException({
    required super.method,
    required super.errorCode,
    required super.description,
    super.parameters,
  });
}

/// The message cannot be edited or deleted any more (too old, or gone).
final class TelegramMessageTooOldException extends TelegramApiException {
  /// The refusal of [method].
  TelegramMessageTooOldException({
    required super.method,
    required super.errorCode,
    required super.description,
    super.parameters,
  });
}

/// 403: the bot may not write there (the user blocked it, it was removed
/// from the group).
final class TelegramForbiddenException extends TelegramApiException {
  /// The refusal of [method].
  TelegramForbiddenException({
    required super.method,
    required super.errorCode,
    required super.description,
    super.parameters,
  });
}
