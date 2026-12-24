import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/api/formatting.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_replies.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

/// The built-in return value handlers of the bot: a text, a method of the
/// Bot API (or a list of them), a callback's answer, a reply, an edit.
const List<MessageReturnValueHandler> botReturnValueHandlers = [
  ..._replies,
  _Streams(_replies),
];

const List<_Reply> _replies = [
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

// A built-in reply, with the types of the stream elements it sends.
abstract interface class _Reply implements MessageReturnValueHandler {
  List<TypeInfo<Object?>> get elements;
}

// A result declared as a [T] (or a `T?`), sent by [send].
final class _Returns<T> implements _Reply {
  const _Returns(this.send);

  final Future<void> Function(Object value, BotContext context) send;

  @override
  List<TypeInfo<Object?>> get elements => [ClassType<T>(nullable: true)];

  @override
  MessageReturnValueAction? bind(
    MessageReturnType returnType,
    List<String> problems,
  ) => _isA<T>(returnType.type) ? _sendValue : null;

  Future<void> _sendValue(
    Object? value,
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
final class _Methods implements _Reply {
  const _Methods();

  @override
  List<TypeInfo<Object?>> get elements => const [
    ClassType<BotApiMethod<Object?>>(nullable: true),
    ClassType<List<BotApiMethod<Object?>>>(nullable: true),
  ];

  @override
  MessageReturnValueAction? bind(
    MessageReturnType returnType,
    List<String> problems,
  ) =>
      _isA<BotApiMethod<Object?>>(returnType.type) ||
          _isA<List<BotApiMethod<Object?>>>(returnType.type)
      ? _execute
      : null;

  static Future<void> _execute(
    Object? value,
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

/// Answers a press of an inline button nobody answered, so the user's
/// client stops waiting (Telegram expects an answer to every press):
/// right after a handler that did not answer it, and after the update for
/// a press no route took (or an `UpdateInterceptor` did not pass on).
final class CallbackAutoAnswer
    with MessageInterception
    implements MessageHandlerInterceptor {
  /// The interceptor.
  const CallbackAutoAnswer();

  static const _log = SpringLog('spring.telegram.bot');

  @override
  MessageInterception bind(MessageEndpoint endpoint, List<String> problems) =>
      this;

  @override
  Future<void> afterCompletion(
    GenericMessage<Object?> message,
    Object? error,
  ) => answer(BotContext.of(message));

  /// Answers the press of [context] empty, unless it was answered or the
  /// update is no press; a failure is logged at debug.
  Future<void> answer(BotContext context) async {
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

// A stream of replies (`Stream<String>`): each element handled as it
// comes, by the reply of its type. A method's result is described with
// the stream's elements; a `BotRouter` function's only as a whole, whose
// elements are then the first type of a reply they all are.
final class _Streams implements MessageReturnValueHandler {
  const _Streams(this.replies);

  final List<_Reply> replies;

  // What is done with each element of a stream of [returnType]: the
  // reply of its type.
  MessageReturnValueAction? _elementActionOf(
    MessageReturnType returnType,
    List<String> problems,
  ) {
    final type = returnType.type;
    if (type.type == Null || !_isA<Stream<Object?>>(type)) {
      return null;
    }
    if (type case GenericType<Object?>(:final arguments)
        when arguments.isNotEmpty) {
      final element = returnType.withType(arguments.first);
      for (final reply in replies) {
        if (reply.bind(element, problems) case final action?) {
          return action;
        }
      }
      return null;
    }
    for (final reply in replies) {
      for (final element in reply.elements) {
        if (type.capture(
          <S>() => element.capture(<E>() => <S>[] is List<Stream<E>?>),
        )) {
          return reply.bind(returnType.withType(element), problems);
        }
      }
    }
    return null;
  }

  @override
  MessageReturnValueAction? bind(
    MessageReturnType returnType,
    List<String> problems,
  ) {
    final sendElement = _elementActionOf(returnType, problems);
    if (sendElement == null) {
      return null;
    }
    return (value, message) async {
      if (value is! Stream<Object?>) {
        return;
      }
      await for (final element in value) {
        await sendElement(element, message);
      }
    };
  }
}
