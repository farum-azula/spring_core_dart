import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/api/telegram_api_exception.dart';

/// An `ok: false` answer of the Bot API, before it becomes an exception.
final class TelegramApiError {
  /// The refusal of [method].
  const TelegramApiError({
    required this.method,
    required this.errorCode,
    required this.description,
    this.parameters,
  });

  /// The method called.
  final String method;

  /// Telegram's `error_code`.
  final int errorCode;

  /// Telegram's `description`.
  final String description;

  /// Telegram's `parameters`, when it sent some.
  final ResponseParameters? parameters;
}

/// Says which exception a refusal is: the first classifier that knows
/// gives it, else the client throws a plain [TelegramApiException].
///
/// The application's beans come first, then the built-in ones
/// ([TelegramErrorClassifier.defaults]).
///
/// ```dart
/// @Component()
/// class TopicClosed implements TelegramErrorClassifier {
///   @override
///   TelegramApiException? classify(TelegramApiError error) =>
///       error.description.contains('TOPIC_CLOSED')
///           ? TopicClosedException(error)
///           : null;
/// }
/// ```
abstract interface class TelegramErrorClassifier {
  /// The exception of [error], or `null` to let the next classifier say.
  TelegramApiException? classify(TelegramApiError error);

  /// The built-in classifiers: a wait, a migrated chat, an edit that
  /// changes nothing, a message too old, a 403.
  static const List<TelegramErrorClassifier> defaults = [
    _RetryAfter(),
    _ChatMigrated(),
    _MessageNotModified(),
    _MessageTooOld(),
    _Forbidden(),
  ];
}

final class _RetryAfter implements TelegramErrorClassifier {
  const _RetryAfter();

  @override
  TelegramApiException? classify(TelegramApiError error) =>
      switch (error.parameters?.retryAfter) {
        final seconds? => TelegramRetryAfterException(
          method: error.method,
          errorCode: error.errorCode,
          description: error.description,
          parameters: error.parameters,
          retryAfter: Duration(seconds: seconds),
        ),
        null => null,
      };
}

final class _ChatMigrated implements TelegramErrorClassifier {
  const _ChatMigrated();

  @override
  TelegramApiException? classify(TelegramApiError error) =>
      switch (error.parameters?.migrateToChatId) {
        final chat? => TelegramChatMigratedException(
          method: error.method,
          errorCode: error.errorCode,
          description: error.description,
          parameters: error.parameters,
          migrateToChatId: chat,
        ),
        null => null,
      };
}

final class _MessageNotModified implements TelegramErrorClassifier {
  const _MessageNotModified();

  @override
  TelegramApiException? classify(TelegramApiError error) =>
      error.errorCode == 400 &&
          error.description.contains('message is not modified')
      ? TelegramMessageNotModifiedException(
          method: error.method,
          errorCode: error.errorCode,
          description: error.description,
          parameters: error.parameters,
        )
      : null;
}

final class _MessageTooOld implements TelegramErrorClassifier {
  const _MessageTooOld();

  static const _texts = [
    "message can't be edited",
    "message can't be deleted",
    'message to edit not found',
    'message to delete not found',
  ];

  @override
  TelegramApiException? classify(TelegramApiError error) =>
      error.errorCode == 400 && _texts.any(error.description.contains)
      ? TelegramMessageTooOldException(
          method: error.method,
          errorCode: error.errorCode,
          description: error.description,
          parameters: error.parameters,
        )
      : null;
}

final class _Forbidden implements TelegramErrorClassifier {
  const _Forbidden();

  @override
  TelegramApiException? classify(TelegramApiError error) =>
      error.errorCode == 403
      ? TelegramForbiddenException(
          method: error.method,
          errorCode: error.errorCode,
          description: error.description,
          parameters: error.parameters,
        )
      : null;
}
