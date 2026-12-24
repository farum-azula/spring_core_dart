// The bot's handlers over hand-written bean definitions (what the
// generator records) and a transport that records the calls: commands,
// presses, texts, updates by type, channel posts, the filters of a class
// and a method, the replies, and the problems that stop the start.
import 'dart:async';

import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:test/test.dart';

/// Answers every call `ok` and keeps them.
final class _Recorder implements BotApiTransport {
  final calls = <(String, Map<String, Object?>)>[];

  @override
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  ) async {
    calls.add((method, parameters));
    if (method == 'getChat') {
      return switch (parameters['chat_id']) {
        '@neon_news' => {
          'ok': true,
          'result': {
            'id': -1001,
            'type': 'channel',
            'username': 'neon_news',
            'accent_color_id': 0,
            'max_reaction_count': 0,
            'accepted_gift_types': {
              'unlimited_gifts': false,
              'limited_gifts': false,
              'unique_gifts': false,
              'premium_subscription': false,
              'gifts_from_channels': false,
            },
          },
        },
        _ => {'ok': false, 'error_code': 400, 'description': 'chat not found'},
      };
    }
    return {
      'ok': true,
      'result': method.startsWith('send') || method.startsWith('edit')
          ? {
              'message_id': 99,
              'date': 0,
              'chat': {'id': 7, 'type': 'private'},
            }
          : true,
    };
  }

  @override
  Future<Never> download(String filePath) => throw UnimplementedError();
}

final class _Bot {
  final calls = <String>[];
}

/// The messages of the application's channel: destination and payload.
final class _Feed implements MessageHandler {
  final received = <String>[];

  @override
  void handleMessage(GenericMessage<Object?> message) =>
      received.add('${message.headers.destination} ${message.payload}');
}

const Map<String, Object?> _ada = {
  'id': 7,
  'is_bot': false,
  'first_name': 'Ada',
};

Update _message(
  String text, {
  String chatType = 'private',
  int chatId = 7,
  bool command = false,
}) => Update.fromJson({
  'update_id': 1,
  'message': {
    'message_id': 5,
    'date': 0,
    'chat': {'id': chatId, 'type': chatType},
    'from': _ada,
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

Update _press(String data) => Update.fromJson({
  'update_id': 2,
  'callback_query': {
    'id': 'q1',
    'from': _ada,
    'chat_instance': '-1',
    'data': data,
    'message': {
      'message_id': 5,
      'date': 1,
      'chat': {'id': 7, 'type': 'private'},
    },
  },
});

// Passes no update on.
final class _Dropping implements UpdateInterceptor {
  const _Dropping();

  @override
  Future<bool> intercept(
    GenericMessage<Object?> message,
    Future<bool> Function() proceed,
  ) async => false;
}

IntrospectedMethod<_Bot> _method(
  String name,
  Object mapping, {
  List<IntrospectedParameter> parameters = const [],
  TypeInfo<Object?>? returns,
  Object? Function(_Bot bot, List<Object?> arguments)? invoke,
  List<Object> annotations = const [],
}) => IntrospectedMethod<_Bot>(
  name,
  invoke:
      invoke ??
      (bot, arguments) {
        bot.calls.add('$name $arguments');
        return null;
      },
  parameters: parameters,
  returnTypeInfo: returns,
  isVoid: returns == null,
  annotations: [mapping, ...annotations],
);

IntrospectedParameter _parameter<T>(
  String name, {
  List<Object> annotations = const [],
}) => IntrospectedParameter(
  name,
  type: ClassType<T>(),
  annotations: annotations,
);

void main() {
  late _Bot bot;
  late _Recorder recorder;

  TelegramMessageHandler handlers(
    List<IntrospectedMethod<_Bot>> methods, {
    BotController controller = const BotController(),
    List<Object> classAnnotations = const [],
    List<UpdateInterceptor> updateInterceptors = const [],
    GenericMessagingTemplate? messagingTemplate,
  }) {
    bot = _Bot();
    recorder = _Recorder();
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(
        BeanDefinition<_Bot>(
          name: 'bot',
          create: (_) => bot,
          annotations: [controller, ...classAnnotations],
          annotatedMethods: methods,
        ),
      );
    return TelegramMessageHandler(
      beanFactory: factory,
      client: TelegramClient(
        recorder,
        limiter: MessageSendLimiter(messagesPerSecond: 1000),
      ),
      botUsername: 'notes_bot',
      updateInterceptors: updateInterceptors,
      messagingTemplate: messagingTemplate,
    )..afterPropertiesSet();
  }

  List<String> sent() => [
    for (final (method, parameters) in recorder.calls)
      '$method ${parameters['text'] ?? ''}'.trim(),
  ];

  group('commands', () {
    test('the payload and the message; a text is sent to the chat', () async {
      final telegram = handlers([
        _method(
          'note',
          const CommandMapping('/note'),
          parameters: [
            _parameter<String>('text', annotations: [const Payload()]),
            _parameter<Message>('message'),
          ],
          returns: const ClassType<String>(),
          invoke: (bot, arguments) {
            final message = arguments[1]! as Message;
            return 'Saved: ${arguments[0]} (${message.messageId})';
          },
        ),
      ]);
      expect(
        await telegram.handleUpdate(_message('/note milk', command: true)),
        isTrue,
      );
      expect(recorder.calls.single.$1, 'sendMessage');
      expect(recorder.calls.single.$2, {
        'chat_id': 7,
        'text': 'Saved: milk (5)',
      });
    });

    test(
      "this bot's @name is stripped, another bot's command is not ours",
      () async {
        final telegram = handlers([
          _method('start', const CommandMapping('/start')),
        ]);
        expect(
          await telegram.handleUpdate(
            _message('/start@notes_bot', command: true),
          ),
          isTrue,
        );
        expect(
          await telegram.handleUpdate(
            _message('/start@other_bot', command: true),
          ),
          isFalse,
        );
        expect(bot.calls, ['start []']);
      },
    );

    test('a deep link is /start with its parameter as the payload', () async {
      final telegram = handlers([
        _method(
          'start',
          const CommandMapping('/start'),
          parameters: [_parameter<String>('parameter')],
        ),
      ]);
      await telegram.handleUpdate(_message('/start invite_42', command: true));
      expect(bot.calls, ['start [invite_42]']);
    });

    test('a text that is no command does not reach a command', () async {
      final telegram = handlers([
        _method('note', const CommandMapping('/note')),
      ]);
      expect(await telegram.handleUpdate(_message('/note milk')), isFalse);
    });

    test(
      'a command without the number its handler needs is a missing payload, '
      'one with a word a payload that does not convert',
      () async {
        final telegram = handlers([
          _method(
            'remind',
            const CommandMapping('/remind'),
            parameters: [
              _parameter<int>('minutes', annotations: [const Payload()]),
            ],
          ),
        ]);
        await expectLater(
          telegram.handleUpdate(_message('/remind', command: true)),
          throwsA(
            isA<MessageHandlingException>().having(
              (exception) => exception.message,
              'message',
              'No payload for parameter minutes',
            ),
          ),
        );
        await expectLater(
          telegram.handleUpdate(_message('/remind soon', command: true)),
          throwsA(
            isA<MessageConversionException>().having(
              (exception) => exception.message,
              'message',
              'Cannot convert the payload to int for parameter minutes',
            ),
          ),
        );
        expect(bot.calls, isEmpty);
      },
    );
  });

  group('@SendTo', () {
    late _Feed feed;

    GenericMessagingTemplate template() {
      feed = _Feed();
      return GenericMessagingTemplate.forChannel(
        ExecutorSubscribableChannel()..subscribe(feed),
      );
    }

    IntrospectedMethod<_Bot> note({List<Object> annotations = const []}) =>
        _method(
          'note',
          const CommandMapping('/note'),
          parameters: [
            _parameter<String>('text', annotations: [const Payload()]),
          ],
          returns: const ClassType<String>(),
          invoke: (bot, arguments) => 'Saved: ${arguments.single}',
          annotations: annotations,
        );

    test(
      "a command's result goes to its destinations, not to the chat",
      () async {
        final telegram = handlers(
          [
            note(
              annotations: [
                const SendTo(['notes/added']),
              ],
            ),
          ],
          messagingTemplate: template(),
        );
        final handled = await telegram.handleUpdate(
          _message('/note milk', command: true),
        );
        expect(handled, isTrue);
        expect(feed.received, ['notes/added Saved: milk']);
        expect(sent(), isEmpty);
      },
    );

    test("the bot controller's, for its commands without one", () async {
      final telegram = handlers(
        [note()],
        classAnnotations: [
          const SendTo(['notes/added']),
        ],
        messagingTemplate: template(),
      );
      await telegram.handleUpdate(_message('/note tea', command: true));
      expect(feed.received, ['notes/added Saved: tea']);
      expect(sent(), isEmpty);
    });

    test(
      "an async* command's elements go to its destinations one by one, as "
      'they come',
      () async {
        final gate = Completer<void>();
        final telegram = handlers(
          [
            _method(
              'notes',
              const CommandMapping('/notes'),
              returns: const GenericType<Stream<String>>([
                ClassType<String>(),
              ]),
              invoke: (bot, arguments) async* {
                yield 'milk';
                await gate.future;
                yield 'bread';
              },
              annotations: [
                const SendTo(['notes/added']),
              ],
            ),
          ],
          messagingTemplate: template(),
        );
        final handling = telegram.handleUpdate(
          _message('/notes', command: true),
        );
        await pumpEventQueue();
        expect(feed.received, ['notes/added milk']);
        gate.complete();
        final handled = await handling;
        expect(handled, isTrue);
        expect(feed.received, ['notes/added milk', 'notes/added bread']);
        expect(sent(), isEmpty);
      },
    );

    test(
      "the application's handler of plain mappings beside the bot reads "
      "neither the bot's exception handlers nor its advice",
      () {
        IntrospectedMethod<_Bot> sorry(String name) => IntrospectedMethod<_Bot>(
          name,
          invoke: (bot, arguments) => 'Sorry',
          parameters: [_parameter<StateError>('error')],
          returnTypeInfo: const ClassType<String>(),
          annotations: const [MessageExceptionHandler()],
        );
        final factory = DefaultListableBeanFactory()
          ..registerBeanDefinition(
            BeanDefinition<_Bot>(
              name: 'bot',
              create: (_) => _Bot(),
              annotations: const [BotController()],
              annotatedMethods: [note(), sorry('failed')],
            ),
          )
          ..registerBeanDefinition(
            BeanDefinition<_Bot>(
              name: 'botAdvice',
              create: (_) => _Bot(),
              annotations: const [BotControllerAdvice()],
              annotatedMethods: [sorry('anyFailure')],
            ),
          )
          ..registerBeanDefinition(
            BeanDefinition<_Bot>(
              name: 'notes',
              create: (_) => _Bot(),
              annotations: const [Controller()],
              annotatedMethods: [
                _method('added', const MessageMapping('notes/added')),
              ],
            ),
          );
        final plain = MethodMessageHandler(
          beanFactory: factory,
          acceptsMapping: (mapping) => mapping.runtimeType == MessageMapping,
        );
        expect(plain.afterPropertiesSet, returnsNormally);
      },
    );

    test('without a template, its destinations stop the start', () {
      expect(
        () => handlers([
          note(
            annotations: [
              const SendTo(['notes/added']),
            ],
          ),
        ]),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('declare a GenericMessagingTemplate bean'),
          ),
        ),
      );
    });
  });

  group('presses of inline buttons', () {
    test("the class's prefix, a variable, a CallbackAnswer", () async {
      final telegram = handlers(
        [
          _method(
            'delete',
            const CallbackMapping('delete:{id}'),
            parameters: [
              _parameter<int>(
                'id',
                annotations: [const DestinationVariable()],
              ),
            ],
            returns: const ClassType<CallbackAnswer>(),
            invoke: (bot, arguments) =>
                CallbackAnswer('Deleted ${arguments[0]}'),
          ),
        ],
        controller: const BotController(callbackPrefix: 'notes'),
      );
      expect(await telegram.handleUpdate(_press('notes:delete:3')), isTrue);
      expect(recorder.calls.single.$1, 'answerCallbackQuery');
      expect(recorder.calls.single.$2, {
        'callback_query_id': 'q1',
        'text': 'Deleted 3',
      });
      // Without the class's prefix, no route: answered empty.
      expect(await telegram.handleUpdate(_press('delete:3')), isFalse);
      expect(recorder.calls.last.$2, {'callback_query_id': 'q1'});
    });

    test('a press no route takes is answered empty', () async {
      final telegram = handlers([
        _method('pressed', const CallbackMapping('ping')),
      ]);
      expect(await telegram.handleUpdate(_press('other')), isFalse);
      expect(recorder.calls.single.$1, 'answerCallbackQuery');
      expect(recorder.calls.single.$2, {'callback_query_id': 'q1'});
    });

    test(
      'a press an UpdateInterceptor did not pass on is answered empty',
      () async {
        final telegram = handlers(
          [_method('pressed', const CallbackMapping('ping'))],
          updateInterceptors: [const _Dropping()],
        );
        expect(await telegram.handleUpdate(_press('ping')), isFalse);
        expect(bot.calls, isEmpty);
        expect(recorder.calls.single.$2, {'callback_query_id': 'q1'});
      },
    );

    test('a press no handler answered is answered empty', () async {
      final telegram = handlers([
        _method('pressed', const CallbackMapping('ping')),
      ]);
      await telegram.handleUpdate(_press('ping'));
      expect(recorder.calls.single.$1, 'answerCallbackQuery');
      expect(recorder.calls.single.$2, {'callback_query_id': 'q1'});
    });

    test('an EditMessage edits the message of the press', () async {
      final telegram = handlers([
        _method(
          'done',
          const CallbackMapping('done'),
          returns: const ClassType<EditMessage>(),
          invoke: (bot, arguments) => const EditMessage('Done'),
        ),
      ]);
      await telegram.handleUpdate(_press('done'));
      expect(sent(), ['editMessageText Done', 'answerCallbackQuery']);
      expect(recorder.calls.first.$2, {
        'chat_id': 7,
        'message_id': 5,
        'text': 'Done',
      });
    });
  });

  group('texts and updates by type', () {
    test('a text exactly, or matching; a command first', () async {
      final telegram = handlers([
        _method('help', const TextMapping('Help')),
        _method('number', const TextMapping.matching(r'\d+')),
        _method('note', const CommandMapping('/note')),
      ]);
      await telegram.handleUpdate(_message('Help'));
      await telegram.handleUpdate(_message('42'));
      await telegram.handleUpdate(_message('42x'));
      await telegram.handleUpdate(_message('/note', command: true));
      expect(bot.calls, ['help []', 'number []', 'note []']);
    });

    test("a message's content by the parameter's class", () async {
      final telegram = handlers([
        _method(
          'contact',
          const UpdateMapping(),
          parameters: [_parameter<Contact>('contact')],
          invoke: (bot, arguments) {
            bot.calls.add((arguments.single! as Contact).phoneNumber);
            return null;
          },
        ),
        _method(
          'text',
          const UpdateMapping(),
          parameters: [_parameter<String>('text')],
        ),
      ]);
      await telegram.handleUpdate(
        Update.fromJson({
          'update_id': 3,
          'message': {
            'message_id': 6,
            'date': 0,
            'chat': {'id': 7, 'type': 'private'},
            'contact': {'phone_number': '+100', 'first_name': 'Ada'},
          },
        }),
      );
      await telegram.handleUpdate(_message('just text'));
      expect(bot.calls, ['+100', 'text [just text]']);
    });

    test(
      "an update's kind by the parameter's class; the fallback last",
      () async {
        final telegram = handlers([
          _method(
            'answer',
            const UpdateMapping(),
            parameters: [_parameter<PollAnswer>('answer')],
          ),
          _method(
            'rest',
            const UpdateMapping(fallback: true),
            parameters: [_parameter<Update>('update')],
          ),
        ]);
        await telegram.handleUpdate(
          Update.fromJson({
            'update_id': 4,
            'poll_answer': {
              'poll_id': 'p',
              'option_ids': [0],
              'option_persistent_ids': ['a'],
              'user': _ada,
            },
          }),
        );
        await telegram.handleUpdate(_message('anything'));
        expect(bot.calls.first, startsWith('answer [Instance of'));
        expect(bot.calls.last, startsWith('rest [Instance of'));
        expect(telegram.updateKinds, {...UpdateKind.values});
      },
    );

    test('a channel post, of the channels given', () async {
      final telegram = handlers([
        _method(
          'news',
          const ChannelPostMapping(channels: ['@neon_news', '-1009']),
        ),
      ]);
      Update post(int id, String? username) => Update.fromJson({
        'update_id': 5,
        'channel_post': {
          'message_id': 1,
          'date': 0,
          'chat': {'id': id, 'type': 'channel', 'username': ?username},
          'text': 'Release',
        },
      });
      expect(await telegram.handleUpdate(post(-1001, 'neon_news')), isTrue);
      expect(await telegram.handleUpdate(post(-1009, null)), isTrue);
      expect(await telegram.handleUpdate(post(-1002, 'other')), isFalse);
      expect(telegram.updateKinds, {
        UpdateKind.channelPost,
        UpdateKind.myChatMember,
      });
    });
  });

  group('filters of the class and the method', () {
    test("the class's chats for every method", () async {
      final telegram = handlers(
        [_method('note', const CommandMapping('/note'))],
        controller: const BotController(chats: [ChatType.private]),
      );
      expect(
        await telegram.handleUpdate(_message('/note', command: true)),
        isTrue,
      );
      expect(
        await telegram.handleUpdate(
          _message('/note', command: true, chatType: 'supergroup', chatId: -5),
        ),
        isFalse,
      );
    });

    test('one command in two kinds of chat: no ambiguity', () async {
      final telegram = handlers([
        _method(
          'mine',
          const CommandMapping('/list', chats: [ChatType.private]),
        ),
        _method('ours', const CommandMapping('/list', chats: [ChatType.group])),
      ]);
      await telegram.handleUpdate(_message('/list', command: true));
      await telegram.handleUpdate(
        _message('/list', command: true, chatType: 'group', chatId: -3),
      );
      expect(bot.calls, ['mine []', 'ours []']);
    });

    test('a method returning a Bot API method: executed', () async {
      final telegram = handlers([
        _method(
          'note',
          const CommandMapping('/note'),
          returns: const ClassType<SendMessage>(),
          invoke: (bot, arguments) =>
              const SendMessage(chatId: 7, text: 'Saved'),
        ),
      ]);
      await telegram.handleUpdate(_message('/note', command: true));
      expect(sent(), ['sendMessage Saved']);
    });
  });

  test('the problems stop the start, all of them', () {
    expect(
      () => handlers(
        [
          _method('bad', const CommandMapping('Note')),
          _method('first', const CommandMapping('/same')),
          _method('second', const CommandMapping('/same')),
          _method(
            'narrow',
            const CommandMapping('/x', chats: [ChatType.group]),
          ),
          _method('typeless', const UpdateMapping()),
        ],
        controller: const BotController(chats: [ChatType.private]),
      ),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          allOf([
            contains('_Bot.bad: "Note" is no command'),
            contains(
              'Ambiguous mapping: _Bot.first and _Bot.second both map '
              "@CommandMapping('/same')",
            ),
            contains(
              '_Bot.narrow: its chats ([ChatType.group]) are none of its '
              "class's ([ChatType.private])",
            ),
            contains('_Bot.typeless: @UpdateMapping() needs a parameter'),
          ]),
        ),
      ),
    );
  });

  test('a channel post in a class of private chats stops the start', () {
    expect(
      () => handlers(
        [_method('post', const ChannelPostMapping())],
        controller: const BotController(chats: [ChatType.private]),
      ),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('a channel post comes from no chat'),
        ),
      ),
    );
  });
}
