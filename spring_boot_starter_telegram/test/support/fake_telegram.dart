// A Bot API to test against: it records the calls, knows the chats and
// administrators a test gives it, and answers the rest with `true` (a
// message for send*/edit*).
import 'dart:convert';

import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';

/// The Bot API of a test.
final class FakeTelegram implements BotApiTransport {
  /// The methods called, in order.
  final methods = <String>[];

  final _history = <Map<String, Object?>>[];

  /// Whether every call fails, as when Telegram is out of reach.
  bool failing = false;

  /// The last parameters of each method.
  final bodies = <String, Map<String, Object?>>{};

  /// Telegram's whole answer to a method (`ok`, then `result` or the
  /// refusal), instead of the one it gets by default.
  final answers = <String, Map<String, Object?>>{};

  /// What `getChat` answers, by the `chat_id` asked (an id or a
  /// `@username`); another chat is not found.
  final chats = <Object, Map<String, Object?>>{};

  /// The ids of the administrators of a chat; another chat's are not
  /// found.
  final administrators = <int, List<int>>{};

  /// The command menus, by [menuKey] of a scope and a language: the
  /// commands as `/command description`.
  final menus = <String, List<String>>{};

  /// The bot's profile: its `name`, `description` and
  /// `short_description`, by [menuKey] of the field and a language.
  final profile = <String, String>{};

  static const Map<String, String> _profileFields = {
    'Name': 'name',
    'Description': 'description',
    'ShortDescription': 'short_description',
  };

  /// The key of [menus] for [scope] (its JSON type, a chat's id after a
  /// colon) and [language].
  static String menuKey(String scope, [String language = '']) =>
      language.isEmpty ? scope : '$scope ($language)';

  static String _menuKeyOf(Map<String, Object?> parameters) {
    final scope = parameters['scope'] as Map<String, Object?>? ?? const {};
    final type = scope['type'] as String? ?? 'default';
    final chat = scope['chat_id'];
    return menuKey(
      chat == null ? type : '$type:$chat',
      parameters['language_code'] as String? ?? '',
    );
  }

  @override
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  ) async {
    if (failing) {
      throw Exception('network is unreachable');
    }
    methods.add(method);
    _history.add(
      jsonDecode(jsonEncode(parameters, toEncodable: (value) => '$value'))
          as Map<String, Object?>,
    );
    bodies[method] = parameters;
    if (answers[method] case final answer?) {
      return answer;
    }
    final chatId = parameters['chat_id'];
    return switch (method) {
      'getChat' => switch (chats[chatId!]) {
        final chat? => {'ok': true, 'result': chat},
        null => _notFound,
      },
      'getChatAdministrators' => switch (administrators[chatId]) {
        final ids? => {
          'ok': true,
          'result': [
            for (final id in ids)
              {
                'status': 'administrator',
                'user': {'id': id, 'is_bot': false, 'first_name': 'Admin'},
                'can_be_edited': false,
                'is_anonymous': false,
                'can_manage_chat': true,
                'can_delete_messages': true,
                'can_manage_video_chats': true,
                'can_restrict_members': true,
                'can_promote_members': false,
                'can_change_info': true,
                'can_invite_users': true,
                'can_post_stories': false,
                'can_edit_stories': false,
                'can_delete_stories': false,
                'can_send_welcome_messages': false,
              },
          ],
        },
        null => _notFound,
      },
      'getMyCommands' => {
        'ok': true,
        'result': [
          for (final line in menus[_menuKeyOf(parameters)] ?? const <String>[])
            {
              'command': line.substring(1, line.indexOf(' ')),
              'description': line.substring(line.indexOf(' ') + 1),
            },
        ],
      },
      'setMyCommands' => _set(parameters),
      _ when _profileField(method) != null => _profile(method, parameters),
      'deleteMyCommands' => _delete(parameters),
      _ when method.startsWith('send') || method.startsWith('edit') => {
        'ok': true,
        'result': {
          'message_id': 99,
          'date': 0,
          'chat': {'id': chatId is int ? chatId : 7, 'type': 'private'},
        },
      },
      _ => {'ok': true, 'result': true},
    };
  }

  Map<String, Object?> _set(Map<String, Object?> parameters) {
    menus[_menuKeyOf(parameters)] = [
      for (final command in parameters['commands']! as List<Object?>)
        if (command case {
          'command': final String name,
          'description': final String description,
        })
          '/$name $description',
    ];
    return const {'ok': true, 'result': true};
  }

  static String? _profileField(String method) =>
      method.length > 5 &&
          (method.startsWith('getMy') || method.startsWith('setMy'))
      ? _profileFields[method.substring(5)]
      : null;

  Map<String, Object?> _profile(
    String method,
    Map<String, Object?> parameters,
  ) {
    final field = _profileField(method)!;
    final key = menuKey(field, parameters['language_code'] as String? ?? '');
    if (method.startsWith('set')) {
      profile[key] = parameters[field]! as String;
      return const {'ok': true, 'result': true};
    }
    return {
      'ok': true,
      'result': {field: profile[key] ?? ''},
    };
  }

  Map<String, Object?> _delete(Map<String, Object?> parameters) {
    menus.remove(_menuKeyOf(parameters));
    return const {'ok': true, 'result': true};
  }

  /// The parameters of the calls of [method], in order.
  List<Map<String, Object?>> callsOf(String method) => [
    for (final (index, name) in methods.indexed)
      if (name == method) _history[index],
  ];

  @override
  Future<Never> download(String filePath) => throw UnimplementedError();

  static const Map<String, Object?> _notFound = {
    'ok': false,
    'error_code': 400,
    'description': 'Bad Request: chat not found',
  };
}

/// What `getChat` tells of chat [id].
Map<String, Object?> chatInfo(
  int id,
  String type, {
  String? username,
  String? title,
  int? linkedChatId,
}) => {
  'id': id,
  'type': type,
  'username': ?username,
  'title': ?title,
  'linked_chat_id': ?linkedChatId,
  'accent_color_id': 0,
  'max_reaction_count': 0,
  'accepted_gift_types': {
    'unlimited_gifts': false,
    'limited_gifts': false,
    'unique_gifts': false,
    'premium_subscription': false,
    'gifts_from_channels': false,
  },
};

/// A message [text] from user [from] in a chat.
Update message(
  String text, {
  String chatType = 'private',
  int chatId = 7,
  int from = 7,
  bool command = false,
  int updateId = 1,
}) => Update.fromJson({
  'update_id': updateId,
  'message': {
    'message_id': 5,
    'date': 0,
    'chat': {'id': chatId, 'type': chatType},
    'from': {'id': from, 'is_bot': false, 'first_name': 'Ada'},
    'text': text,
    if (command)
      'entities': [
        {
          'type': 'bot_command',
          'offset': 0,
          'length': text.split(' ').first.length,
        },
      ],
  },
});

/// A post of channel [id].
Update channelPost(int id, {String? username, String text = 'Release'}) =>
    Update.fromJson({
      'update_id': 5,
      'channel_post': {
        'message_id': 1,
        'date': 0,
        'chat': {'id': id, 'type': 'channel', 'username': ?username},
        'text': text,
      },
    });

/// A press of an inline button with [data], by user 7.
Update press(String data) => Update.fromJson({
  'update_id': 2,
  'callback_query': {
    'id': 'q1',
    'from': {'id': 7, 'is_bot': false, 'first_name': 'Ada'},
    'chat_instance': '-1',
    'data': data,
    'message': {
      'message_id': 5,
      'date': 1,
      'chat': {'id': 7, 'type': 'private'},
    },
  },
});

/// What `getMe` tells of the bot [username].
Map<String, Object?> botInfo({String username = 'notes_bot'}) => {
  'id': 123456,
  'is_bot': true,
  'first_name': 'Notes',
  'username': username,
  for (final flag in const [
    'can_join_groups',
    'can_read_all_group_messages',
    'supports_guest_queries',
    'supports_inline_queries',
    'needs_inline_query_location',
    'can_connect_to_business',
    'has_main_web_app',
    'has_topics_enabled',
    'allows_users_to_create_topics',
    'has_topic_sidebar',
    'can_manage_bots',
    'supports_join_request_queries',
  ])
    flag: false,
};
