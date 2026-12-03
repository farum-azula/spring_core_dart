import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';

/// The answer to a press of an inline button: a short notice, or an
/// alert the user closes.
final class CallbackAnswer {
  /// The answer [text]; [showAlert] shows it as an alert.
  const CallbackAnswer([
    this.text,
    this.showAlert = false,
    this.url,
    this.cacheTime,
  ]);

  /// What the user sees (0–200 characters); `null`: nothing.
  final String? text;

  /// Whether it is an alert rather than a notice at the top.
  final bool showAlert;

  /// A URL the client opens (a game, a `t.me` link).
  final String? url;

  /// How long the client may keep the answer, in seconds.
  final int? cacheTime;
}

/// A message sent as a reply to the update's message.
final class Reply {
  /// The reply [text], with an optional [replyMarkup].
  const Reply(this.text, {this.replyMarkup});

  /// The reply's text.
  final String text;

  /// Its keyboard.
  final ReplyMarkup? replyMarkup;
}

/// An edit of the message whose inline button was pressed: its text and
/// keyboard. It edits by `chat_id` and `message_id`, or by
/// `inline_message_id`, as the press came.
final class EditMessage {
  /// The message's new [text], with an optional [replyMarkup].
  const EditMessage(this.text, {this.replyMarkup});

  /// The new text.
  final String text;

  /// The new keyboard; `null` removes it.
  final InlineKeyboardMarkup? replyMarkup;
}
