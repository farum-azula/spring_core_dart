import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Sha256;

import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api_results.dart';
import 'package:spring_boot_starter_telegram/src/client/bot_api_transport.dart';

/// A call the bot made to the Bot API: its [method] and [parameters] (as
/// the transport got them: JSON values, and `InputFile`s for files).
final class BotApiCall {
  /// The call of [method] with [parameters].
  const BotApiCall(this.method, this.parameters);

  /// The method's name: `sendMessage`.
  final String method;

  /// Its parameters: `chat_id`, `text`, ...
  final Map<String, Object?> parameters;

  /// The parameter `text`, when it has one.
  String? get text => parameters['text'] as String?;

  @override
  String toString() => '$method $parameters';
}

/// Telegram, for the tests of a bot: it replaces the Bot API (the
/// application's `BotApiTransport`), so no network and no token are
/// needed, feeds the bot updates through its long polling, and records
/// what the bot calls.
///
/// Each update a test sends ([write], [command], [press], [update]) is
/// handed to the bot's `getUpdates`, and the future completes once the bot
/// handled it (its next `getUpdates` confirms it), so the test reads the
/// calls right after. Each call is answered with a value of the type its
/// method returns: the bot's messages as Telegram would (a message with
/// an id, its text and its inline keyboard), whose buttons can be
/// pressed, `true`, an empty list, the bot's empty name and descriptions,
/// the default menu button, rights all off. [respond] and [fail] script
/// an answer; a method whose result has no such value (a `WebhookInfo`
/// is one) needs a scripted one, and fails with a `StateError` saying so.
///
/// ```dart
/// final telegram = TelegramTester();
/// final app = springBootTest(
///   springApplication,
///   overrides: [BeanOverride<BotApiTransport>(telegram)],
/// );
///
/// test('a note is saved', () async {
///   await telegram.command('/note milk');
///   expect(telegram.lastMessage?.text, 'Saved #1: milk');
/// });
/// ```
///
/// In a `@SpringBootTest` class, a field replaces the transport:
/// `@TestBean(type: BotApiTransport) final telegram = TelegramTester();`.
final class TelegramTester implements BotApiTransport {
  /// A Telegram where [bot] is the bot and [user] the user who writes to
  /// it by default, in their private chat; an update the bot does not
  /// take within [pollTimeout] fails the test.
  TelegramTester({
    User? bot,
    User? user,
    this.pollTimeout = const Duration(seconds: 10),
  }) : bot = bot ?? defaultBot,
       user = user ?? defaultUser;

  /// The bot of a test: `@tester_bot`.
  static const User defaultBot = User(
    id: 1000,
    isBot: true,
    firstName: 'Tester',
    username: 'tester_bot',
  );

  /// The user of a test: Ada, id 7.
  static const User defaultUser = User(
    id: 7,
    isBot: false,
    firstName: 'Ada',
    username: 'ada',
    languageCode: 'en',
  );

  /// How long an update waits for the bot to take it before the test
  /// fails.
  final Duration pollTimeout;

  /// The bot (`getMe`).
  final User bot;

  /// Who writes to the bot by default.
  final User user;

  final _calls = <BotApiCall>[];
  final _messages = <Message>[];
  final _scripted = <String, List<Map<String, Object?>>>{};
  final _queued = <Update>[];
  final _handled = <int, Completer<void>>{};
  final _polled = Completer<void>();
  var _arrived = Completer<void>();
  var _nextUpdate = 1;
  var _nextMessage = 1;
  var _nextQuery = 1;

  /// Every call the bot made, in order (its long polling left out).
  List<BotApiCall> get calls => List.unmodifiable(_calls);

  /// The calls of [method], in order.
  List<BotApiCall> callsOf(String method) => [
    for (final call in _calls)
      if (call.method == method) call,
  ];

  /// The messages the bot sent, as Telegram answered them (edits applied),
  /// in order.
  List<Message> get messages => List.unmodifiable(_messages);

  /// The last message the bot sent; `null` before any.
  Message? get lastMessage => _messages.lastOrNull;

  /// The texts (or captions) of the messages the bot sent, in order.
  List<String> get texts => [
    for (final message in _messages) ?message.text ?? message.caption,
  ];

  /// The last answer to a press (`answerCallbackQuery`); `null` before any.
  BotApiCall? get callbackAnswer => callsOf('answerCallbackQuery').lastOrNull;

  /// The edits of messages (`editMessageText`, `editMessageReplyMarkup`,
  /// ...), in order.
  List<BotApiCall> get edits => [
    for (final call in _calls)
      if (call.method.startsWith('editMessage')) call,
  ];

  /// A token for the application in its tests
  /// (`spring.telegram.bot.token`): [initData] signs with it.
  static const String token = '123456:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw';

  /// The init data of the Mini App opened by [from] (the [user]), signed
  /// with [signedWith] ([token]) as Telegram signs it, for the
  /// `Authorization: tma <initData>` of a test's request to the Mini
  /// App's endpoints; [authDate] (now by default), [queryId],
  /// [startParam] and [fields] go in as given.
  ///
  /// ```dart
  /// final response = await mockMvc.get(
  ///   '/api/notes',
  ///   headers: {'Authorization': 'tma ${telegram.initData()}'},
  /// );
  /// ```
  String initData({
    User? from,
    String signedWith = token,
    DateTime? authDate,
    String? queryId,
    String? startParam,
    Map<String, String> fields = const {},
  }) {
    final values = <String, String>{
      'query_id': ?queryId,
      'user': jsonEncode((from ?? user).toJson()),
      'start_param': ?startParam,
      'auth_date':
          '${(authDate ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000}',
      ...fields,
    };
    final checked = (values.keys.toList()..sort())
        .map((key) => '$key=${values[key]}')
        .join('\n');
    final secret = Sha256.hmac(
      utf8.encode('WebAppData'),
      utf8.encode(signedWith),
    );
    final hash = Sha256.hex(Sha256.hmac(secret, utf8.encode(checked)));
    return [
      for (final MapEntry(:key, :value) in {...values, 'hash': hash}.entries)
        '${Uri.encodeQueryComponent(key)}=${Uri.encodeQueryComponent(value)}',
    ].join('&');
  }

  /// Completes when the bot first polls: it receives updates.
  Future<void> get polled => _polled.future;

  /// Forgets the calls and the messages recorded so far (the start's
  /// `getMe`, the menu, ...).
  void clear() {
    _calls.clear();
    _messages.clear();
  }

  /// The next call of [method] is answered with [result].
  void respond(String method, Object? result) =>
      (_scripted[method] ??= []).add({'ok': true, 'result': result});

  /// The next call of [method] fails as Telegram refuses: [code] with
  /// [description], and `retry_after` when [retryAfter] is given.
  void fail(
    String method, {
    int code = 400,
    String description = 'Bad Request',
    int? retryAfter,
  }) => (_scripted[method] ??= []).add({
    'ok': false,
    'error_code': code,
    'description': description,
    if (retryAfter != null) 'parameters': {'retry_after': retryAfter},
  });

  /// Writes [text] to the bot, from [from] (the [user]) in [chat] (their
  /// private chat); completes once the bot handled it.
  Future<void> write(String text, {User? from, Chat? chat}) =>
      _message({'text': text}, from: from, chat: chat);

  /// Sends the command [text] (`/note milk`), its first word a
  /// `bot_command`; completes once the bot handled it.
  Future<void> command(String text, {User? from, Chat? chat}) => _message(
    {
      'text': text,
      'entities': [
        {
          'type': 'bot_command',
          'offset': 0,
          'length': text.split(' ').first.length,
        },
      ],
    },
    from: from,
    chat: chat,
  );

  /// Shares a contact with the bot.
  Future<void> contact(
    String phoneNumber,
    String firstName, {
    int? userId,
    User? from,
    Chat? chat,
  }) => _message(
    {
      'contact': {
        'phone_number': phoneNumber,
        'first_name': firstName,
        'user_id': ?userId,
      },
    },
    from: from,
    chat: chat,
  );

  /// Shares a location with the bot.
  Future<void> location(
    double latitude,
    double longitude, {
    User? from,
    Chat? chat,
  }) => _message(
    {
      'location': {'latitude': latitude, 'longitude': longitude},
    },
    from: from,
    chat: chat,
  );

  /// Types the inline query [query] in any chat (`@bot query`), from
  /// [from]; completes once the bot handled it (its answer in
  /// `callsOf('answerInlineQuery')`).
  Future<void> inlineQuery(String query, {User? from, String offset = ''}) =>
      update(
        Update.fromJson({
          'update_id': _nextUpdate++,
          'inline_query': {
            'id': '${_nextQuery++}',
            'from': (from ?? user).toJson(),
            'query': query,
            'offset': offset,
          },
        }),
      );

  /// Sends an album of [photos] photos (one `media_group_id`), [caption]
  /// on the first; completes once the bot took every part. The album is
  /// handled once `spring.telegram.bot.media-group-window` passed: await
  /// the `UpdateDispatcher`'s `idle` for it.
  Future<void> album(int photos, {String? caption, User? from, Chat? chat}) {
    final group = 'album$_nextUpdate';
    return Future.wait([
      for (var i = 0; i < photos; i++)
        _message(
          {
            'media_group_id': group,
            if (i == 0) 'caption': ?caption,
            'photo': [
              {
                'file_id': 'photo$_nextMessage',
                'file_unique_id': 'unique$_nextMessage',
                'width': 1280,
                'height': 960,
              },
            ],
          },
          from: from,
          chat: chat,
        ),
    ]);
  }

  /// Confirms a payment of [amount] (Telegram Stars, `XTR`, by default)
  /// for the invoice of [payload]: the pre-checkout query the bot must
  /// answer within 10 s; completes once the bot handled it (its answer in
  /// `callsOf('answerPreCheckoutQuery')`).
  Future<void> preCheckout(
    String payload, {
    int amount = 1,
    String currency = 'XTR',
    User? from,
  }) => update(
    Update.fromJson({
      'update_id': _nextUpdate++,
      'pre_checkout_query': {
        'id': '${_nextQuery++}',
        'from': (from ?? user).toJson(),
        'currency': currency,
        'total_amount': amount,
        'invoice_payload': payload,
      },
    }),
  );

  /// The message of a successful payment of [amount] for the invoice of
  /// [payload], as Telegram sends after the pre-checkout query was
  /// answered; completes once the bot handled it.
  Future<void> pay(
    String payload, {
    int amount = 1,
    String currency = 'XTR',
    String chargeId = 'charge',
    User? from,
    Chat? chat,
  }) => _message(
    {
      'successful_payment': {
        'currency': currency,
        'total_amount': amount,
        'invoice_payload': payload,
        'telegram_payment_charge_id': chargeId,
        'provider_payment_charge_id': '',
      },
    },
    from: from,
    chat: chat,
  );

  /// Presses the inline button [text] of the last message of the bot that
  /// has it; completes once the bot handled the press. Throws a
  /// [StateError] listing the buttons when none has that text.
  Future<void> press(String text, {User? from}) {
    for (final message in _messages.reversed) {
      for (final row
          in message.replyMarkup?.inlineKeyboard ??
              const <List<InlineKeyboardButton>>[]) {
        for (final button in row) {
          if (button.text == text && button.callbackData != null) {
            return pressData(
              button.callbackData!,
              message: message,
              from: from,
            );
          }
        }
      }
    }
    final buttons = [
      for (final message in _messages)
        for (final row
            in message.replyMarkup?.inlineKeyboard ??
                const <List<InlineKeyboardButton>>[])
          for (final button in row) button.text,
    ];
    throw StateError(
      'No inline button "$text" in the messages of the bot; it has '
      '${buttons.isEmpty ? 'none' : buttons.join(', ')}',
    );
  }

  /// Presses a button whose `callback_data` is [data], under [message]
  /// (the last message of the bot by default).
  Future<void> pressData(String data, {Message? message, User? from}) {
    final under = message ?? lastMessage;
    return update(
      Update.fromJson({
        'update_id': _nextUpdate++,
        'callback_query': {
          'id': '${_nextQuery++}',
          'from': (from ?? user).toJson(),
          'chat_instance': '1',
          'data': data,
          'message': ?under?.toJson(),
        },
      }),
    );
  }

  /// Hands [update] to the bot; completes once the bot handled it. Throws
  /// a [StateError] when the bot does not take it (it uses a webhook, or
  /// the application did not start).
  Future<void> update(Update update) async {
    final handled = _handled[update.updateId] = Completer<void>();
    _queued.add(update);
    if (!_arrived.isCompleted) {
      _arrived.complete();
    }
    await handled.future.timeout(
      pollTimeout,
      onTimeout: () => throw StateError(
        'The bot did not take update ${update.updateId}: TelegramTester '
        'feeds it through long polling (spring.telegram.bot.updates: '
        'polling), in an application that started (springBootTest)',
      ),
    );
  }

  @override
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  ) async {
    if (method == 'getUpdates') {
      return await _getUpdates(parameters);
    }
    _calls.add(BotApiCall(method, Map.unmodifiable(parameters)));
    final scripted = _scripted[method];
    if (scripted != null && scripted.isNotEmpty) {
      return scripted.removeAt(0);
    }
    return {'ok': true, 'result': _answer(method, parameters)};
  }

  @override
  Future<Uint8List> download(String filePath) async => Uint8List(0);

  Future<void> _message(
    Map<String, Object?> content, {
    User? from,
    Chat? chat,
  }) {
    final sender = from ?? user;
    return update(
      Update.fromJson({
        'update_id': _nextUpdate++,
        'message': {
          'message_id': _nextMessage++,
          'date': _now(),
          'chat': (chat ?? Chat(id: sender.id, type: 'private')).toJson(),
          'from': sender.toJson(),
          ...content,
        },
      }),
    );
  }

  // What Telegram would answer when no answer is scripted: a value of
  // the type the method returns.
  Object? _answer(String method, Map<String, Object?> parameters) {
    if (method == 'getMe') {
      return {..._botFlags, ...bot.toJson()};
    }
    if (method == 'getChat') {
      final id = parameters['chat_id'];
      return {
        'id': id is int ? id : -1,
        'type': id is int && id > 0 ? 'private' : 'supergroup',
        'accent_color_id': 0,
        'max_reaction_count': 0,
        'accepted_gift_types': _noGifts,
      };
    }
    final result = telegramBotApiResults[method];
    return switch (result) {
      'Message' when method.startsWith('edit') =>
        (_edited(parameters) ?? _sent(parameters)).toJson(),
      'Message' => _sent(parameters).toJson(),
      'Message or True' =>
        parameters['inline_message_id'] == null
            ? _edited(parameters)?.toJson() ?? true
            : true,
      'Array of Message' => [
        for (final media in parameters['media'] as List<Object?>? ?? const [])
          _sent({
            ...parameters,
            'caption': ?(media is Map<String, Object?>
                ? media['caption']
                : null),
          }).toJson(),
      ],
      'MessageId' => {'message_id': _sent(parameters).messageId},
      'Array of MessageId' => [
        for (final _ in parameters['message_ids'] as List<Object?>? ?? const [])
          {'message_id': _sent(parameters).messageId},
      ],
      'File' => {
        'file_id': parameters['file_id'],
        'file_unique_id': parameters['file_id'],
        'file_path': 'files/${parameters['file_id']}',
      },
      'True' || 'Boolean' || null => true,
      'Integer' => 0,
      'String' => '',
      final type when type.startsWith('Array of ') => const <Object?>[],
      final type =>
        _empty[type] ??
            (throw StateError(
              'TelegramTester has no answer of its own to $method, which '
              "returns a $type: script one with respond('$method', ...)",
            )),
    };
  }

  // The empty value of the objects the bot's start reads.
  static const Map<String, Object?> _empty = {
    'BotName': {'name': ''},
    'BotDescription': {'description': ''},
    'BotShortDescription': {'short_description': ''},
    'MenuButton': {'type': 'default'},
    'ChatAdministratorRights': {
      'is_anonymous': false,
      'can_manage_chat': false,
      'can_delete_messages': false,
      'can_manage_video_chats': false,
      'can_restrict_members': false,
      'can_promote_members': false,
      'can_change_info': false,
      'can_invite_users': false,
      'can_post_stories': false,
      'can_edit_stories': false,
      'can_delete_stories': false,
      'can_send_welcome_messages': false,
    },
    'BotAccessSettings': {'is_access_restricted': false},
    'StarAmount': {'amount': 0},
  };

  Message _sent(Map<String, Object?> parameters) {
    final chatId = parameters['chat_id'];
    final markup = parameters['reply_markup'];
    final message = Message.fromJson({
      'message_id': _nextMessage++,
      'date': _now(),
      'chat': {
        'id': chatId is int ? chatId : -1,
        'type': chatId is int && chatId > 0 ? 'private' : 'supergroup',
      },
      'from': bot.toJson(),
      'text': ?parameters['text'],
      'caption': ?parameters['caption'],
      'message_thread_id': ?parameters['message_thread_id'],
      if (markup is Map<String, Object?> && markup['inline_keyboard'] != null)
        'reply_markup': markup,
    });
    _messages.add(message);
    return message;
  }

  // The bot's message that [parameters] edit, changed; `null` when it is
  // none of the recorded.
  Message? _edited(Map<String, Object?> parameters) {
    final id = parameters['message_id'];
    final index = _messages.indexWhere((m) => m.messageId == id);
    if (index < 0) {
      return null;
    }
    final json = {..._messages[index].toJson()};
    if (parameters['text'] case final String text) {
      json['text'] = text;
    }
    if (parameters['caption'] case final String caption) {
      json['caption'] = caption;
    }
    final markup = parameters['reply_markup'];
    if (markup is Map<String, Object?> && markup['inline_keyboard'] != null) {
      json['reply_markup'] = markup;
    } else {
      json.remove('reply_markup');
    }
    return _messages[index] = Message.fromJson(json);
  }

  // The updates the bot has not taken yet, after a short wait for one;
  // the call's `offset` confirms those it handled.
  Future<Map<String, Object?>> _getUpdates(
    Map<String, Object?> parameters,
  ) async {
    final offset = parameters['offset'] as int? ?? 0;
    for (final MapEntry(key: id, value: handled) in _handled.entries.toList()) {
      if (id < offset && !_queued.any((update) => update.updateId == id)) {
        _handled.remove(id);
        handled.complete();
      }
    }
    if (!_polled.isCompleted) {
      _polled.complete();
    }
    if (_queued.isEmpty) {
      await Future.any([
        _arrived.future,
        Future<void>.delayed(const Duration(milliseconds: 50)),
      ]);
    }
    if (_arrived.isCompleted) {
      _arrived = Completer<void>();
    }
    final taken = [..._queued];
    _queued.clear();
    return {
      'ok': true,
      'result': [for (final update in taken) update.toJson()],
    };
  }

  static int _now() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  // The flags of a bot's `getMe`, all off.
  static const Map<String, Object?> _botFlags = {
    'can_join_groups': false,
    'can_read_all_group_messages': false,
    'supports_guest_queries': false,
    'supports_inline_queries': false,
    'needs_inline_query_location': false,
    'can_connect_to_business': false,
    'has_main_web_app': false,
    'has_topics_enabled': false,
    'allows_users_to_create_topics': false,
    'has_topic_sidebar': false,
    'can_manage_bots': false,
    'supports_join_request_queries': false,
  };

  static const Map<String, Object?> _noGifts = {
    'unlimited_gifts': false,
    'limited_gifts': false,
    'unique_gifts': false,
    'premium_subscription': false,
    'gifts_from_channels': false,
  };
}
