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

/// The answer to an inline query: its [results] (at most 50), cached by
/// Telegram for [cacheTime] seconds (300 by default), for the user alone
/// when [personal], [nextOffset] for the next page, [button] above them
/// (a Mini App, or the bot with `/start <parameter>`).
///
/// ```dart
/// @InlineQueryMapping(query: '{text}')
/// InlineQueryAnswer find(@DestinationVariable() String text) =>
///     InlineQueryAnswer([
///       InlineQueryResultArticle(
///         id: '1',
///         title: text,
///         inputMessageContent: InputTextMessageContent(messageText: text),
///       ),
///     ]);
/// ```
final class InlineQueryAnswer {
  /// The answer of [results].
  const InlineQueryAnswer(
    this.results, {
    this.cacheTime,
    this.personal = false,
    this.nextOffset,
    this.button,
  });

  /// The results, in order.
  final List<InlineQueryResult> results;

  /// How long Telegram may keep them, in seconds.
  final int? cacheTime;

  /// Whether they are the user's alone.
  final bool personal;

  /// What the next query of the page sends as its `offset`.
  final String? nextOffset;

  /// The button above the results.
  final InlineQueryResultsButton? button;
}

/// The answer to a pre-checkout query: the payment may go on (`ok`), or
/// not, with the [error] the user reads. Telegram waits 10 seconds for it.
final class PreCheckoutAnswer {
  /// The payment goes on.
  const PreCheckoutAnswer.ok() : error = null;

  /// The payment stops, the user reading [error].
  const PreCheckoutAnswer.error(String this.error);

  /// Why the payment stops; `null` when it goes on.
  final String? error;
}

/// The answer to a shipping query: the [options] for the address, or the
/// [error] the user reads when it cannot be shipped to.
final class ShippingAnswer {
  /// The address can be shipped to, by [options].
  const ShippingAnswer.ok(List<ShippingOption> this.options) : error = null;

  /// It cannot, the user reading [error].
  const ShippingAnswer.error(String this.error) : options = null;

  /// The shipping options; `null` when it cannot be shipped to.
  final List<ShippingOption>? options;

  /// Why it cannot be shipped to; `null` when it can.
  final String? error;
}

/// A message only the user who pressed a button sees, sent as the reply
/// to the press (`EphemeralMessageParameters`); with [replace], shown in
/// place of the pressed message. The press is still answered (empty, when
/// the handler does not). Telegram waits 15 seconds for it.
final class Ephemeral {
  /// An ephemeral message of [text] (a `String` or a `FormattedText`).
  const Ephemeral(this.text, {this.replyMarkup, this.replace = false});

  /// The text: a `String`, or a `FormattedText` with its entities.
  final Object text;

  /// Its buttons.
  final InlineKeyboardMarkup? replyMarkup;

  /// Whether it is shown in place of the pressed message.
  final bool replace;
}
