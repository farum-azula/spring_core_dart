import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart' show SimpleMapScope;
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/media_group.dart';
import 'package:spring_boot_starter_telegram/src/bot/webhook_reply.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';

/// A command of a message: `/note milk` is [name] `/note` and [payload]
/// `milk`.
final class BotCommandCall {
  /// The command [name] with what follows it.
  const BotCommandCall(this.name, this.payload);

  /// The command, lower case, without `@bot`: `/note`.
  final String name;

  /// The text after it, trimmed.
  final String payload;
}

/// What a bot handler knows of the update it handles: the update, its
/// kind, its chat and sender, its command, and the client to answer with.
/// A handler takes it as a parameter; the return value handlers use it.
final class BotContext {
  /// The context of [update], of [kind], answered through [client].
  BotContext({
    required this.update,
    required this.kind,
    required this.client,
    this.chat,
    this.from,
    this.command,
    this.message,
    this.reply,
    this.text,
    this.mediaGroup,
    Stopwatch? received,
  }) : _age = received ?? (Stopwatch()..start());

  /// The header of the context in a handled message.
  static const String header = 'telegramBotContext';

  static final Object _zone = Object();

  /// The context of a handled [message].
  static BotContext of(GenericMessage<Object?> message) =>
      message.headers[header]! as BotContext;

  /// The context of the update handled in the current zone; `null`
  /// outside the handling of an update.
  static BotContext? get current => Zone.current[_zone] as BotContext?;

  /// Runs [body] with this context as [current], then ends the beans of
  /// the update's scope ([scopedBeans]).
  Future<R> runAsCurrent<R>(Future<R> Function() body) =>
      runZoned(body, zoneValues: {_zone: this}).whenComplete(
        () => _scopedBeans?.destroy(),
      );

  /// The beans of the update's scope made for this update.
  SimpleMapScope get scopedBeans =>
      _scopedBeans ??= SimpleMapScope(conversationId: 'update');
  SimpleMapScope? _scopedBeans;

  /// The update.
  final Update update;

  /// Its kind; `null` for a kind newer than the model.
  final UpdateKind? kind;

  /// The client of the Bot API.
  final TelegramClient client;

  /// The chat the update is from, when it has one.
  final Chat? chat;

  /// Its sender, when it has one (a channel post has none).
  final User? from;

  /// Its command, when it is a message with one.
  final BotCommandCall? command;

  /// The message it is or is about (a message update's, a callback's
  /// message when it can be read).
  final Message? message;

  /// The webhook response the update came in, when it may carry the
  /// last call of the answer (`webhook.reply-in-response`).
  final WebhookReply? reply;

  /// The text the routes match: a command's rest, a press's data, a
  /// message's text (or caption), an inline query's query.
  final String? text;

  /// The variables of the route that took the update (`{id}` of
  /// `delete:{id}`); empty before a route took it, or for a route without
  /// variables.
  Map<String, String> variables = const {};

  /// The variable [name] of the route that took the update; `null` when
  /// it has none of that name.
  String? variable(String name) => variables[name];

  /// Whether the callback query was answered already.
  bool callbackAnswered = false;

  final Stopwatch _age;

  /// The album handled as this update (its first message's); `null` for
  /// one update.
  final MediaGroup? mediaGroup;

  /// How long since the update came (its time in its chat's queue too):
  /// an answer Telegram waits for (a pre-checkout query's, an ephemeral
  /// reply's) is warned about when it comes late.
  Duration get age => _age.elapsed;

  /// Makes [method], the answer's: a call deferred into the webhook's
  /// response ([reply]) is made first, then [method] is deferred there
  /// when it can be, else made now. The return value handlers send
  /// through it, so the calls keep their order; a handler's own calls
  /// through [client] are made at once.
  Future<void> send(BotApiMethod<Object?> method) async {
    await flush();
    if (reply?.offer(method) ?? false) {
      return;
    }
    await client.execute(method);
  }

  /// Makes the call deferred into the webhook's response now, if any.
  Future<void> flush() async {
    if (reply?.take() case final pending?) {
      await client.execute(pending);
    }
  }

  /// The language of the update's sender (`en`, `pt-br`), as their client
  /// says; `null` when unknown. `BotMessages` reads messages in it.
  String? get language => from?.languageCode;

  /// The payload of the update's kind (a `Message`, a `CallbackQuery`).
  Object? get payload => kind?.payloadOf(update);

  /// The callback query, when the update is one.
  CallbackQuery? get callbackQuery => update.callbackQuery;
}

// The chat and the sender of an update's payload, by its class: a table,
// not a branch per kind.
final Map<Type, (Chat?, User?) Function(Object payload)> _parties = {
  Message: (p) => ((p as Message).chat, p.from),
  CallbackQuery: (p) => (
    switch ((p as CallbackQuery).message) {
      final Message message => message.chat,
      final InaccessibleMessage message => message.chat,
      _ => null,
    },
    p.from,
  ),
  InlineQuery: (p) => (null, (p as InlineQuery).from),
  ChosenInlineResult: (p) => (null, (p as ChosenInlineResult).from),
  ShippingQuery: (p) => (null, (p as ShippingQuery).from),
  PreCheckoutQuery: (p) => (null, (p as PreCheckoutQuery).from),
  PollAnswer: (p) => (null, (p as PollAnswer).user),
  ChatMemberUpdated: (p) => ((p as ChatMemberUpdated).chat, p.from),
  ChatJoinRequest: (p) => ((p as ChatJoinRequest).chat, p.from),
  MessageReactionUpdated: (p) => ((p as MessageReactionUpdated).chat, p.user),
  MessageReactionCountUpdated: (p) =>
      ((p as MessageReactionCountUpdated).chat, null),
  ChatBoostUpdated: (p) => ((p as ChatBoostUpdated).chat, null),
  ChatBoostRemoved: (p) => ((p as ChatBoostRemoved).chat, null),
  PaidMediaPurchased: (p) => (null, (p as PaidMediaPurchased).from),
  WidgetQuery: (p) => ((p as WidgetQuery).chat, p.from),
  SharedWidgetQuery: (p) => (null, (p as SharedWidgetQuery).from),
};

/// The payloads of the updates that come from no chat (`_parties` reads
/// none from them): a route of only those never meets a filter on chats.
const Set<Type> chatlessPayloads = {
  InlineQuery,
  ChosenInlineResult,
  ShippingQuery,
  PreCheckoutQuery,
  PollAnswer,
  PaidMediaPurchased,
  SharedWidgetQuery,
};

/// What orders the updates of one conversation: the chat's id, else the
/// sender's (an inline query has no chat); `null` when the update has
/// neither.
Object? orderingKeyOf(Update update) {
  final payload = UpdateKind.of(update)?.payloadOf(update);
  if (payload == null) {
    return null;
  }
  final (chat, from) =
      _parties[payload.runtimeType]?.call(payload) ?? (null, null);
  return chat?.id ?? from?.id;
}

/// The handled message of [update]: its payload is the text a route
/// matches (a command's rest, a callback's data, a message's text), its
/// headers hold the [BotContext]; [botUsername] tells a command for
/// another bot (`/note@other_bot`) from one for this bot.
GenericMessage<Object?> botMessageOf(
  Update update,
  TelegramClient client, {
  String? botUsername,
  Stopwatch? received,
  MediaGroup? mediaGroup,
}) {
  final kind = UpdateKind.of(update);
  final payload = kind?.payloadOf(update);
  final (chat, from) = switch (payload) {
    null => (null, null),
    _ => _parties[payload.runtimeType]?.call(payload) ?? (null, null),
  };
  final message = switch (payload) {
    final Message message => message,
    final CallbackQuery query when query.message is Message =>
      query.message! as Message,
    _ => null,
  };
  final command = payload is Message ? _command(payload, botUsername) : null;
  final text = switch (payload) {
    Message() when command != null => command.payload,
    final Message message => message.text ?? message.caption,
    final CallbackQuery query => query.data ?? query.gameShortName,
    final InlineQuery query => query.query,
    final WidgetQuery query => query.data,
    _ => null,
  };
  final context = BotContext(
    update: update,
    kind: kind,
    client: client,
    chat: chat,
    from: from,
    command: command,
    message: message,
    reply: WebhookReply.current,
    text: text,
    mediaGroup: mediaGroup,
    received: received,
  );
  return GenericMessage<Object?>(text, {BotContext.header: context});
}

// The command a message starts with: its first entity, a `bot_command` at
// offset 0; `null` for none, or for another bot's.
BotCommandCall? _command(Message message, String? botUsername) {
  final text = message.text ?? message.caption;
  final entities = message.entities ?? message.captionEntities;
  final first = entities?.firstOrNull;
  if (text == null ||
      first == null ||
      first.type != 'bot_command' ||
      first.offset != 0) {
    return null;
  }
  final token = text.substring(0, first.length);
  final at = token.indexOf('@');
  final name = (at < 0 ? token : token.substring(0, at)).toLowerCase();
  final target = at < 0 ? null : token.substring(at + 1).toLowerCase();
  if (target != null &&
      botUsername != null &&
      target != botUsername.toLowerCase()) {
    return null;
  }
  return BotCommandCall(name, text.substring(first.length).trim());
}
