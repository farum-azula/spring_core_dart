import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/api/formatting.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_replies.dart';
import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';

/// The built-in return value handlers of the bot: a text, a method of the
/// Bot API (or a list of them), a callback's answer, a reply, an edit.
const List<MessageReturnValueHandler> botReturnValueHandlers = [
  ..._replies,
  _Streams(_replies),
];

const List<MessageReturnValueHandler> _replies = [
  _Returns<String>(_text),
  _Returns<FormattedText>(_formatted),
  _Returns<CallbackAnswer>(_callbackAnswer),
  _Returns<Reply>(_reply),
  _Returns<EditMessage>(_edit),
  _Returns<InlineQueryAnswer>(_inlineAnswer),
  _Returns<PreCheckoutAnswer>(_preCheckoutAnswer),
  _Returns<ShippingAnswer>(_shippingAnswer),
  _Returns<Ephemeral>(_ephemeral),
  _Methods(),
];

const _log = SpringLog('spring.telegram.bot');

// Warns when an answer Telegram waits for [limit] comes after [warnAfter].
void _late(
  BotContext context,
  String what, {
  required Duration warnAfter,
  required Duration limit,
}) {
  final age = context.age;
  if (age > warnAfter) {
    _log.warning(
      '$what came after ${age.inMilliseconds} ms '
      '(update ${context.update.updateId}): Telegram waits '
      '${limit.inSeconds} s',
    );
  }
}

Future<void> _inlineAnswer(Object value, BotContext context) async {
  final answer = value as InlineQueryAnswer;
  final query =
      context.update.inlineQuery ??
      (throw StateError('An InlineQueryAnswer answers an inline query only'));
  await context.send(
    AnswerInlineQuery(
      inlineQueryId: query.id,
      results: answer.results,
      cacheTime: answer.cacheTime,
      isPersonal: answer.personal ? true : null,
      nextOffset: answer.nextOffset,
      button: answer.button,
    ),
  );
}

Future<void> _preCheckoutAnswer(Object value, BotContext context) async {
  final answer = value as PreCheckoutAnswer;
  final query =
      context.update.preCheckoutQuery ??
      (throw StateError(
        'A PreCheckoutAnswer answers a pre-checkout query only',
      ));
  _late(
    context,
    'The pre-checkout answer',
    warnAfter: const Duration(seconds: 8),
    limit: const Duration(seconds: 10),
  );
  await context.send(
    AnswerPreCheckoutQuery(
      preCheckoutQueryId: query.id,
      ok: answer.error == null,
      errorMessage: answer.error,
    ),
  );
}

Future<void> _shippingAnswer(Object value, BotContext context) async {
  final answer = value as ShippingAnswer;
  final query =
      context.update.shippingQuery ??
      (throw StateError('A ShippingAnswer answers a shipping query only'));
  await context.send(
    AnswerShippingQuery(
      shippingQueryId: query.id,
      ok: answer.error == null,
      shippingOptions: answer.options,
      errorMessage: answer.error,
    ),
  );
}

Future<void> _ephemeral(Object value, BotContext context) async {
  final ephemeral = value as Ephemeral;
  final query =
      context.callbackQuery ??
      (throw StateError('An Ephemeral replies to a press of a button only'));
  _late(
    context,
    'The ephemeral reply',
    warnAfter: const Duration(seconds: 12),
    limit: const Duration(seconds: 15),
  );
  final text = ephemeral.text;
  await context.send(
    SendMessage(
      chatId: _chatOf(context).id,
      text: '$text',
      entities: text is FormattedText ? text.entities : null,
      replyMarkup: ephemeral.replyMarkup,
      ephemeralMessageParameters: EphemeralMessageParameters(
        callbackQueryId: query.id,
        replaceCallbackQueryMessage: ephemeral.replace ? true : null,
      ),
    ),
  );
}

// Whether a result declared as [type] (nullable or not) is a [T]; `Null`
// alone is no result.
bool _isA<T>(TypeInfo<Object?> type) =>
    type.type != Null && type.capture(<X>() => <X>[] is List<T?>);

// A result declared as a [T] (or a `T?`), sent by [send].
final class _Returns<T> implements MessageReturnValueHandler {
  const _Returns(this.send);

  final Future<void> Function(Object value, BotContext context) send;

  @override
  bool supportsReturnType(TypeInfo<Object?> type) => _isA<T>(type);

  @override
  Future<void> handleReturnValue(
    Object? value,
    TypeInfo<Object?> type,
    GenericMessage<Object?> message,
  ) async {
    if (value != null) {
      await send(value, BotContext.of(message));
    }
  }
}

// A text: to a press, the answer's text; else a message to the chat (in
// its topic).
Future<void> _text(Object value, BotContext context) async {
  final query = context.callbackQuery;
  if (query != null) {
    context.callbackAnswered = true;
    await context.send(
      AnswerCallbackQuery(
        callbackQueryId: query.id,
        text: value as String,
      ),
    );
    return;
  }
  final chat = _chatOf(context);
  await context.send(
    SendMessage(
      chatId: chat.id,
      text: value as String,
      messageThreadId: context.message?.messageThreadId,
    ),
  );
}

// A formatted text: to a press, its text (an answer has no formatting);
// else a message with its entities to the chat (in its topic).
Future<void> _formatted(Object value, BotContext context) async {
  final formatted = value as FormattedText;
  final query = context.callbackQuery;
  if (query != null) {
    context.callbackAnswered = true;
    await context.send(
      AnswerCallbackQuery(callbackQueryId: query.id, text: formatted.text),
    );
    return;
  }
  await context.send(
    SendMessage(
      chatId: _chatOf(context).id,
      text: formatted.text,
      entities: formatted.entities,
      messageThreadId: context.message?.messageThreadId,
    ),
  );
}

Future<void> _callbackAnswer(Object value, BotContext context) async {
  final answer = value as CallbackAnswer;
  final query =
      context.callbackQuery ??
      (throw StateError('A CallbackAnswer answers a press of a button only'));
  context.callbackAnswered = true;
  await context.send(
    AnswerCallbackQuery(
      callbackQueryId: query.id,
      text: answer.text,
      showAlert: answer.showAlert ? true : null,
      url: answer.url,
      cacheTime: answer.cacheTime,
    ),
  );
}

Future<void> _reply(Object value, BotContext context) async {
  final reply = value as Reply;
  await context.send(
    SendMessage(
      chatId: _chatOf(context).id,
      text: reply.text,
      messageThreadId: context.message?.messageThreadId,
      replyParameters: switch (context.message) {
        final message? => ReplyParameters(messageId: message.messageId),
        null => null,
      },
      replyMarkup: reply.replyMarkup,
    ),
  );
}

Future<void> _edit(Object value, BotContext context) async {
  final edit = value as EditMessage;
  final query =
      context.callbackQuery ??
      (throw StateError('An EditMessage edits the message of a press only'));
  final message = context.message;
  await context.send(
    EditMessageText(
      chatId: message?.chat.id,
      messageId: message?.messageId,
      inlineMessageId: message == null ? query.inlineMessageId : null,
      text: edit.text,
      replyMarkup: edit.replyMarkup,
    ),
  );
}

Chat _chatOf(BotContext context) =>
    context.chat ??
    (throw StateError(
      'The update has no chat to answer in (${context.kind?.apiName})',
    ));

// A method of the Bot API, or a list of them: executed in order.
final class _Methods implements MessageReturnValueHandler {
  const _Methods();

  @override
  bool supportsReturnType(TypeInfo<Object?> type) =>
      _isA<BotApiMethod<Object?>>(type) ||
      _isA<List<BotApiMethod<Object?>>>(type);

  @override
  Future<void> handleReturnValue(
    Object? value,
    TypeInfo<Object?> type,
    GenericMessage<Object?> message,
  ) async {
    final context = BotContext.of(message);
    final methods = switch (value) {
      final BotApiMethod<Object?> method => [method],
      final List<BotApiMethod<Object?>> list => list,
      _ => const <BotApiMethod<Object?>>[],
    };
    for (final method in methods) {
      if (method is AnswerCallbackQuery) {
        context.callbackAnswered = true;
      }
      await context.send(method);
    }
  }
}

/// Answers a press of an inline button the handler did not answer, so
/// the user's client stops waiting (Telegram expects an answer to every
/// press).
final class CallbackAutoAnswer with MessageHandlerInterceptor {
  /// The interceptor.
  const CallbackAutoAnswer();

  static const _log = SpringLog('spring.telegram.bot');

  @override
  Future<void> afterCompletion(
    GenericMessage<Object?> message,
    MessageEndpoint endpoint,
    Object? error,
  ) async {
    final context = BotContext.of(message);
    final query = context.callbackQuery;
    if (query == null || context.callbackAnswered) {
      return;
    }
    context.callbackAnswered = true;
    try {
      await context.send(AnswerCallbackQuery(callbackQueryId: query.id));
    } on Object catch (failure) {
      _log.debug(() => 'The empty answer to a press failed: $failure');
    }
  }
}

// A stream of replies, declared with the type of its elements
// (`Stream<String>`): each element handled as it comes, by the reply of
// that type.
final class _Streams implements MessageReturnValueHandler {
  const _Streams(this.replies);

  final List<MessageReturnValueHandler> replies;

  MessageReturnValueHandler? _replyOf(TypeInfo<Object?> type) {
    if (type is! GenericType<Object?> ||
        !type.isSubtypeOf<Stream<Object?>?>() ||
        type.arguments.isEmpty) {
      return null;
    }
    final element = type.arguments.first;
    for (final reply in replies) {
      if (reply.supportsReturnType(element)) {
        return reply;
      }
    }
    return null;
  }

  @override
  bool supportsReturnType(TypeInfo<Object?> type) => _replyOf(type) != null;

  @override
  Future<void> handleReturnValue(
    Object? value,
    TypeInfo<Object?> type,
    GenericMessage<Object?> message,
  ) async {
    if (value is! Stream<Object?>) {
      return;
    }
    final reply = _replyOf(type)!;
    final element = (type as GenericType<Object?>).arguments.first;
    await for (final item in value) {
      await reply.handleReturnValue(item, element, message);
    }
  }
}
