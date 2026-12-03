import 'dart:convert';

import 'package:spring_boot_starter_telegram/src/security/telegram_user.dart';

/// The init data a Mini App was opened with (Telegram's `WebAppInitData`):
/// who opened it, from which chat, with which start parameter, and when.
///
/// A server takes it from `TelegramInitDataVerifier.verify`, which checks
/// that Telegram signed it and that it is recent; only then is it to be
/// trusted. [TelegramInitData.unverified] reads it without a check, as
/// the app's own `initDataUnsafe`.
///
/// ```dart
/// final data = verifier.verify(initDataFromTheApp);
/// print('${data.user?.firstName} opened the app from ${data.chatType}');
/// ```
final class TelegramInitData {
  TelegramInitData._(this.raw, Map<String, String> fields)
    : fields = Map.unmodifiable(fields),
      queryId = fields['query_id'],
      chatJoinRequestQueryId = fields['chat_join_request_query_id'],
      user = _decode(fields['user'], TelegramUser.fromWebAppUser),
      receiver = _decode(fields['receiver'], TelegramUser.fromWebAppUser),
      chat = _decode(fields['chat'], MiniAppChat.fromJson),
      chatType = fields['chat_type'],
      chatInstance = fields['chat_instance'],
      startParam = fields['start_param'],
      canSendAfter = switch (fields['can_send_after']) {
        final String seconds => Duration(seconds: _seconds(seconds)),
        null => null,
      },
      authDate = switch (fields['auth_date']) {
        final String seconds => DateTime.fromMillisecondsSinceEpoch(
          _seconds(seconds) * 1000,
          isUtc: true,
        ),
        null => throw const FormatException('The init data has no auth_date'),
      },
      hash = fields['hash'],
      signature = fields['signature'];

  /// The fields of [raw] as they are, not verified: anyone can write any
  /// of them. Throws a [FormatException] when [raw] is not init data (no
  /// `auth_date`, a field repeated, a value that does not parse).
  ///
  /// ```dart
  /// final unsafe = TelegramInitData.unverified(raw);
  /// log.debug('opened from ${unsafe.chatType}'); // never for access
  /// ```
  factory TelegramInitData.unverified(String raw) =>
      TelegramInitData._(raw, decodeFields(raw));

  /// The fields of an init data's query string, URL-decoded, in their
  /// order: what its hash and signature are computed over. Throws a
  /// [FormatException] for a malformed escape or a repeated field (which
  /// two readers could take differently).
  ///
  /// ```dart
  /// TelegramInitData.decodeFields('auth_date=1&start_param=a%20b');
  /// // {auth_date: 1, start_param: a b}
  /// ```
  static Map<String, String> decodeFields(String raw) {
    final fields = <String, String>{};
    for (final pair in raw.split('&')) {
      if (pair.isEmpty) {
        continue;
      }
      final equals = pair.indexOf('=');
      final key = _component(equals < 0 ? pair : pair.substring(0, equals));
      final value = equals < 0 ? '' : _component(pair.substring(equals + 1));
      if (fields.containsKey(key)) {
        throw const FormatException('A field of the init data is repeated');
      }
      fields[key] = value;
    }
    return fields;
  }

  /// The query string as it was received.
  final String raw;

  /// Every field, URL-decoded; the JSON ones (`user`, `receiver`, `chat`)
  /// as text, with what the typed members leave out (`photo_url`,
  /// `allows_write_to_pm`, a field Telegram adds later).
  final Map<String, String> fields;

  /// The id of the session, for `answerWebAppQuery`; set when the app was
  /// opened from an inline or a menu button.
  final String? queryId;

  /// The id for `answerChatJoinRequestQuery`, when the app was opened for
  /// a chat join request (Bot API 10.1).
  final String? chatJoinRequestQueryId;

  /// The user who opened the app.
  final TelegramUser? user;

  /// The other user of a private chat the app was opened in from the
  /// attachment menu.
  final TelegramUser? receiver;

  /// The group, supergroup or channel the app was opened in from the
  /// attachment menu.
  final MiniAppChat? chat;

  /// The kind of chat the app was opened from: `sender`, `private`,
  /// `group`, `supergroup` or `channel`.
  final String? chatType;

  /// The global id of the chat the app was opened from.
  final String? chatInstance;

  /// The `startapp` or `startattach` parameter of the link that opened the
  /// app.
  final String? startParam;

  /// How long after [authDate] a message may be sent with
  /// `answerWebAppQuery`.
  final Duration? canSendAfter;

  /// When the app was opened (UTC), to the second.
  final DateTime authDate;

  /// The HMAC-SHA-256 of the other fields under the bot's token, as hex.
  final String? hash;

  /// Telegram's Ed25519 signature of the fields, base64url (for a service
  /// without the bot's token; the `hash` covers it, and the starter checks
  /// the hash).
  final String? signature;

  @override
  String toString() =>
      'TelegramInitData(${user?.id}, ${authDate.toIso8601String()})';

  static T? _decode<T>(
    String? json,
    T Function(Map<String, Object?> json) read,
  ) {
    if (json == null) {
      return null;
    }
    if (jsonDecode(json) case final Map<String, Object?> object) {
      return read(object);
    }
    throw const FormatException('A field of the init data is not an object');
  }

  static int _seconds(String text) {
    if (!RegExp(r'^[0-9]{1,12}$').hasMatch(text)) {
      throw const FormatException('A time of the init data is not seconds');
    }
    return int.parse(text);
  }

  static String _component(String text) {
    try {
      return Uri.decodeQueryComponent(text);
    } on ArgumentError {
      throw const FormatException('The init data has a malformed escape');
    }
  }
}

/// The chat a Mini App was opened in from the attachment menu (Telegram's
/// `WebAppChat`): a group, a supergroup or a channel.
///
/// ```dart
/// final chat = data.chat;
/// if (chat != null) print('Opened in ${chat.title} (${chat.type})');
/// ```
final class MiniAppChat {
  /// The chat [id] of [type].
  const MiniAppChat({
    required this.id,
    required this.type,
    required this.title,
    this.username,
    this.photoUrl,
  });

  /// The chat of a `WebAppChat` object, as the init data's JSON has it.
  /// Throws a [FormatException] when a field is missing or of another
  /// type.
  factory MiniAppChat.fromJson(Map<String, Object?> json) {
    if (json case {
      'id': final int id,
      'type': final String type,
      'title': final String title,
    }) {
      final username = json['username'];
      final photoUrl = json['photo_url'];
      if (username is String? && photoUrl is String?) {
        return MiniAppChat(
          id: id,
          type: type,
          title: title,
          username: username,
          photoUrl: photoUrl,
        );
      }
    }
    throw const FormatException('The chat of the init data is not a chat');
  }

  /// The chat's id.
  final int id;

  /// `group`, `supergroup` or `channel`.
  final String type;

  /// The chat's title.
  final String title;

  /// Its `@username` without the `@`, when it has one.
  final String? username;

  /// The URL of its photo (`.jpeg` or `.svg`), when the app may see it.
  final String? photoUrl;

  @override
  bool operator ==(Object other) => other is MiniAppChat && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'MiniAppChat($id, $type)';
}
