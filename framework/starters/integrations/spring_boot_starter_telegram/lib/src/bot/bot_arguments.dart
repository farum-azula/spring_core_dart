import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_annotations.dart';
import 'package:spring_boot_starter_telegram/src/bot/bot_context.dart';
import 'package:spring_boot_starter_telegram/src/bot/media_group.dart';
import 'package:spring_boot_starter_telegram/src/chats/known_chat.dart';
import 'package:spring_boot_starter_telegram/src/chats/telegram_chat_directory.dart';
import 'package:spring_boot_starter_telegram/src/client/telegram_client.dart';
import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';

/// The built-in argument resolvers of the bot, asked before the
/// messaging base's: the update, its context, the client, its chat and
/// sender, its message, its album, its kind's payload, a message's
/// content, and the
/// channel of comments ([LinkedChannel]) through [directory].
List<MessageArgumentResolver> botArgumentResolvers(
  TelegramChatDirectory directory,
) => [
  const _ByType(Update, _update),
  const _ByType(BotContext, _context),
  const _ByType(TelegramClient, _client),
  const _ByType(Chat, _chat),
  const _ByType(User, _user),
  const _ByType(Message, _message),
  const _ByType(MediaGroup, _mediaGroup),
  const _KindPayload(),
  const _MessageContent(),
  _LinkedChannelArgument(directory),
];

Object? _update(BotContext c) => c.update;
Object? _context(BotContext c) => c;
Object? _client(BotContext c) => c.client;
Object? _chat(BotContext c) => c.chat;
Object? _user(BotContext c) => c.from;
Object? _message(BotContext c) => c.message;
Object? _mediaGroup(BotContext c) => c.mediaGroup;

// A parameter of exactly [type], read from the context.
final class _ByType implements MessageArgumentResolver {
  const _ByType(this.type, this.read);

  final Type type;
  final Object? Function(BotContext context) read;

  @override
  bool supportsParameter(IntrospectedParameter parameter) =>
      parameter.type.type == type && parameter.annotations.isEmpty;

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) => read(BotContext.of(message));
}

// A parameter of an update kind's payload class (`CallbackQuery`,
// `PollAnswer`, ...): the update's payload when it is one.
final class _KindPayload implements MessageArgumentResolver {
  const _KindPayload();

  @override
  bool supportsParameter(IntrospectedParameter parameter) =>
      parameter.annotations.isEmpty &&
      UpdateKind.values.any((k) => k.payloadType == parameter.type.type);

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) {
    final payload = BotContext.of(message).payload;
    return parameter.type.isInstance(payload) ? payload : null;
  }
}

// A parameter of a message content's class (`Contact`, `Location`,
// `List<PhotoSize>`, ...): that content of the update's message.
final class _MessageContent implements MessageArgumentResolver {
  const _MessageContent();

  @override
  bool supportsParameter(IntrospectedParameter parameter) =>
      parameter.annotations.isEmpty &&
      messageContents.containsKey(parameter.type.type);

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) {
    final read = BotContext.of(message).message;
    return read == null ? null : messageContents[parameter.type.type]!(read);
  }
}

// `@LinkedChannel() Chat`: in a discussion group, the channel it belongs
// to (what `getChat` tells of both, cached by the directory); `null`
// elsewhere.
final class _LinkedChannelArgument implements MessageArgumentResolver {
  const _LinkedChannelArgument(this.directory);

  final TelegramChatDirectory directory;

  @override
  bool supportsParameter(IntrospectedParameter parameter) =>
      parameter.type.type == Chat &&
      parameter.annotations.any((a) => a is LinkedChannel);

  @override
  Future<Object?> resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) async {
    final chat = BotContext.of(message).chat;
    if (chat == null || chat.type != 'supergroup') {
      return null;
    }
    final channel = (await directory.chat(chat.id))?.linkedChatId;
    if (channel == null) {
      return null;
    }
    return ((await directory.chat(channel)) ?? KnownChat(channel)).chat;
  }
}
