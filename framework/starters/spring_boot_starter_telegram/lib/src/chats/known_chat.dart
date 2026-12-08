import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';

/// What the bot knows of a chat: its id, its kind and names, and, for a
/// channel's discussion group, the channel ([linkedChatId]).
final class KnownChat {
  /// A chat of [id]; the rest when known.
  const KnownChat(
    this.id, {
    this.type,
    this.title,
    this.username,
    this.linkedChatId,
  });

  /// What `getChat` told of a chat.
  KnownChat.of(ChatFullInfo info)
    : this(
        info.id,
        type: info.type,
        title: info.title,
        username: info.username,
        linkedChatId: info.linkedChatId,
      );

  /// The chat's id (`-100...` for a channel or a supergroup).
  final int id;

  /// `private`, `group`, `supergroup` or `channel`; `null` when only the
  /// id is known.
  final String? type;

  /// The title of a group or a channel.
  final String? title;

  /// Its `@username` without the `@`, when it is public.
  final String? username;

  /// For a discussion group, its channel; for a channel, its discussion
  /// group.
  final int? linkedChatId;

  /// This chat with another [username] (it was renamed).
  KnownChat withUsername(String? username) => KnownChat(
    id,
    type: type,
    title: title,
    username: username,
    linkedChatId: linkedChatId,
  );

  /// As the Bot API's `Chat`.
  Chat get chat =>
      Chat(id: id, type: type ?? 'channel', title: title, username: username);

  @override
  String toString() => username == null ? '$id' : '@$username ($id)';
}
