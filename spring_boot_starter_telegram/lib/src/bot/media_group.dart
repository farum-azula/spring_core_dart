import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';

/// An album: the messages of one `media_group_id`, which Telegram sends
/// as one update each, collected for `spring.telegram.bot
/// .media-group-window` and handled once, by a handler of a `MediaGroup`
/// (only while one exists are albums collected).
///
/// ```dart
/// @UpdateMapping()
/// String album(MediaGroup album) =>
///     'Saved ${album.messages.length} photos: ${album.caption ?? ''}';
/// ```
final class MediaGroup {
  /// The album [id] of [messages], in their order.
  MediaGroup(this.id, List<Message> messages)
    : messages = List.unmodifiable(
        <Message>[...messages]
          ..sort((a, b) => a.messageId.compareTo(b.messageId)),
      );

  /// Its `media_group_id`.
  final String id;

  /// Its messages, in their order (by `message_id`).
  final List<Message> messages;

  /// The first caption of its messages (the album's, as clients show it);
  /// `null` for none.
  String? get caption => messages
      .map((message) => message.caption)
      .firstWhere((caption) => caption != null, orElse: () => null);

  @override
  String toString() => 'MediaGroup($id, ${messages.length} messages)';
}
