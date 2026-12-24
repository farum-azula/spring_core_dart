// BotRouter: routes registered as functions go the annotated routes' way
// (the same mappings, compilers, filters, replies, menu, ambiguity checks
// and advice), with the update's text and variables in the context; and
// a BotRouter bean in a running bot.
import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

final class _Notes {}

final class _Failures {
  final handled = <Object>[];
}

void main() {
  captureLogs();
  late FakeTelegram telegram;

  TelegramMessageHandler handlers(
    List<BotRouter> routers, {
    List<BeanDefinition<Object>> beans = const [],
    MethodSecurityExpressionHandler? expressions,
  }) {
    telegram = FakeTelegram();
    final factory = DefaultListableBeanFactory();
    beans.forEach(factory.registerBeanDefinition);
    return TelegramMessageHandler(
      beanFactory: factory,
      client: TelegramClient(telegram),
      routers: routers,
      expressions: expressions,
    )..afterPropertiesSet();
  }

  List<String> problemsOf(void Function() start) {
    try {
      start();
    } on StateError catch (error) {
      return error.message.split('\n').skip(1).toList();
    }
    fail('The start did not stop');
  }

  test('a command, its text; a press, its variables', () async {
    final seen = <String>[];
    final bot = handlers([
      BotRouter()
        ..command('/note', (context) => 'Saved: ${context.text}')
        ..callback('done:{id}', (context) {
          seen.add('done ${context.variable('id')}');
        }),
    ]);
    await bot.handleUpdate(message('/note milk', command: true));
    await bot.handleUpdate(press('done:42'));
    expect(telegram.bodies['sendMessage'], {
      'chat_id': 7,
      'text': 'Saved: milk',
    });
    expect(seen, ['done 42']);
    expect(telegram.methods, contains('answerCallbackQuery'));
  });

  test('a text, a content by its type, a channel post, the fallback', () async {
    final seen = <String>[];
    final bot = handlers([
      BotRouter()
        ..text('Help', (_) {
          seen.add('help');
        })
        ..textMatching(r'\d+', (context) {
          seen.add('number ${context.text}');
        })
        ..on((Contact contact, BotContext context) {
          seen.add('contact ${contact.firstName}');
        })
        ..channelPost((context) {
          seen.add('post ${context.chat?.id}');
        })
        ..fallback((context) {
          seen.add('rest ${context.kind?.apiName}');
        }),
    ]);
    await bot.handleUpdate(message('Help'));
    await bot.handleUpdate(message('42'));
    await bot.handleUpdate(
      Update.fromJson({
        'update_id': 9,
        'message': {
          'message_id': 1,
          'date': 0,
          'chat': {'id': 7, 'type': 'private'},
          'contact': {'phone_number': '+1', 'first_name': 'Linus'},
        },
      }),
    );
    await bot.handleUpdate(channelPost(-1001));
    await bot.handleUpdate(message('anything else'));
    expect(seen, [
      'help',
      'number 42',
      'contact Linus',
      'post -1001',
      'rest message',
    ]);
  });

  test('the filters: chats and from:', () async {
    final seen = <String>[];
    final bot = handlers(
      [
        BotRouter()
          ..command('/list', (_) {
            seen.add('private');
          }, chats: [ChatType.private])
          ..command('/list', (_) {
            seen.add('group');
          }, chats: [ChatType.group])
          ..command('/secret', (_) {
            seen.add('secret');
          }, from: 'principal.id == 42'),
      ],
      expressions: MethodSecurityExpressionHandler(),
    );
    await bot.handleUpdate(message('/list', command: true));
    await bot.handleUpdate(
      message('/list', command: true, chatType: 'group', chatId: -5),
    );
    expect(await bot.handleUpdate(message('/secret', command: true)), isFalse);
    expect(seen, ['private', 'group']);
  });

  test('an annotated route and a router route of one command: ambiguous', () {
    final problems = problemsOf(
      () => handlers(
        [BotRouter()..command('/note', (_) => 'router')],
        beans: [
          BeanDefinition<_Notes>(
            name: 'notes',
            create: (_) => _Notes(),
            annotations: const [BotController()],
            annotatedMethods: [
              IntrospectedMethod<_Notes>(
                'note',
                invoke: (_, _) => 'method',
                returnTypeInfo: const ClassType<String>(),
                annotations: const [CommandMapping('/note')],
              ),
            ],
          ),
        ],
      ),
    );
    expect(problems, [
      contains(
        "Ambiguous mapping: _Notes.note and BotRouter.command('/note') both "
        "map @CommandMapping('/note')",
      ),
    ]);
  });

  test('a result no reply takes, a malformed pattern: the start stops', () {
    expect(
      problemsOf(
        () => handlers([
          BotRouter()
            ..command('/odd', (_) => Object())
            ..callback('a:*:{id}', (_) {})
            ..command('/Bad', (_) {}),
        ]),
      ),
      [
        contains(
          "BotRouter.command('/odd'): returns Object, which no return value "
          'handler takes',
        ),
        contains("BotRouter.callback('a:*:{id}'): * is only allowed"),
        contains("BotRouter.command('/Bad'): \"/Bad\" is no command"),
      ],
    );
  });

  test('a function returning a stream: each reply as it comes', () async {
    final bot = handlers([
      BotRouter()
        ..command('/export', (context) async* {
          yield 'Exporting...';
          yield 'Exported';
        })
        ..command(
          '/both',
          (context) => Stream.fromIterable([
            SendMessage(chatId: context.chat!.id, text: 'one'),
            SendMessage(chatId: context.chat!.id, text: 'two'),
          ]),
        ),
    ]);
    await bot.handleUpdate(message('/export', command: true));
    await bot.handleUpdate(message('/both', command: true));
    expect(
      [for (final call in telegram.callsOf('sendMessage')) call['text']],
      ['Exporting...', 'Exported', 'one', 'two'],
    );
  });

  test('a stream of what no reply takes: the start stops', () {
    expect(
      problemsOf(
        () => handlers([
          BotRouter()..command('/odd', (_) => Stream.value(Object())),
        ]),
      ),
      [
        contains(
          "BotRouter.command('/odd'): returns Stream<Object>, which no "
          'return value handler takes',
        ),
      ],
    );
  });

  test('a pattern that is no regular expression, an update: that brings no '
      'such payload: the start stops', () {
    expect(
      problemsOf(
        () => handlers([
          BotRouter()
            ..textMatching('(', (_) {})
            ..channelPost((_) {}, pattern: '[a')
            ..on(
              (PollAnswer answer, BotContext context) {},
              update: UpdateKind.callbackQuery,
            )
            ..on(
              (Contact contact, BotContext context) {},
              update: UpdateKind.callbackQuery,
            ),
        ]),
      ),
      [
        contains("BotRouter.textMatching('('): \"(\" is no regular expression"),
        contains('BotRouter.channelPost(): "[a" is no regular expression'),
        contains(
          'BotRouter.on<PollAnswer>(): update: callback_query brings no '
          'PollAnswer (poll_answer do)',
        ),
        contains(
          'BotRouter.on<Contact>(): update: callback_query brings no '
          'message, so no Contact; a message comes in message, '
          'edited_message, channel_post',
        ),
      ],
    );
  });

  test("a router's failure goes to the advice beans", () async {
    final failures = _Failures();
    final bot = handlers(
      [BotRouter()..command('/boom', (_) => throw StateError('boom'))],
      beans: [
        BeanDefinition<_Failures>(
          name: 'failures',
          create: (_) => failures,
          annotations: const [BotControllerAdvice()],
          annotatedMethods: [
            IntrospectedMethod<_Failures>(
              'failed',
              invoke: (bean, arguments) {
                bean.handled.add(arguments.single!);
                return 'Failed';
              },
              parameters: const [
                IntrospectedParameter('error', type: ClassType<StateError>()),
              ],
              returnTypeInfo: const ClassType<String>(),
              annotations: const [MessageExceptionHandler()],
            ),
          ],
        ),
      ],
    );
    await bot.handleUpdate(message('/boom', command: true));
    expect(failures.handled.single, isA<StateError>());
    expect(telegram.bodies['sendMessage'], {'chat_id': 7, 'text': 'Failed'});
  });

  test('in a running bot: a BotRouter bean, its menu', () async {
    final tester = TelegramTester();
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterTelegramSecurityAutoConfiguration,
        )
        .withAutoConfiguration(
          springBootStarterTelegramPollingAutoConfiguration,
        )
        .withAutoConfiguration(
          springBootStarterTelegramCommandsAutoConfiguration,
        )
        .withBean<BotRouter>(
          () => BotRouter()
            ..command(
              '/ping',
              (context) => 'pong, ${context.from?.firstName}',
              description: 'Ping',
            ),
        )
        .withBeanOverride<BotApiTransport>(tester)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          await context.getBean<CommandMenuRegistrar>().run(
            ApplicationArguments(const []),
          );
          final runner = context.getBean<TelegramBotRunner>();
          await runner.run(ApplicationArguments(const []));
          try {
            await tester.command('/ping');
            expect(tester.lastMessage?.text, 'pong, Ada');
            expect(
              tester.callsOf('setMyCommands').single.parameters['commands'],
              [
                {'command': 'ping', 'description': 'Ping'},
              ],
            );
          } finally {
            await runner.destroy();
          }
        });
  });
}
