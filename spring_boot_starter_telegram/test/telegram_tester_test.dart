// TelegramTester: updates fed through the bot's long polling and awaited,
// the bot's messages answered and their buttons pressed, the calls
// recorded, Telegram's answers scripted, no token needed, and a test that
// cannot reach the bot told why.
import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

final class _Bot {}

IntrospectedMethod<_Bot> _handler(
  String name,
  Object mapping,
  Object? Function(List<Object?> arguments) invoke, {
  List<IntrospectedParameter> parameters = const [],
  TypeInfo<Object?> returns = const ClassType<String>(),
}) => IntrospectedMethod<_Bot>(
  name,
  invoke: (_, arguments) => invoke(arguments),
  parameters: parameters,
  returnTypeInfo: returns,
  annotations: [mapping],
);

final List<IntrospectedMethod<_Bot>> _routes = [
  _handler(
    'echo',
    const CommandMapping('/echo', description: 'Echo'),
    (arguments) => 'Echo: ${arguments.single}',
    parameters: const [
      IntrospectedParameter(
        'text',
        type: ClassType<String>(),
        annotations: [Payload()],
      ),
    ],
  ),
  _handler(
    'menu',
    const CommandMapping('/menu'),
    (arguments) => SendMessage(
      chatId: (arguments.single! as Chat).id,
      text: 'Pick one',
      replyMarkup: const InlineKeyboardMarkup(
        inlineKeyboard: [
          [InlineKeyboardButton(text: 'Yes', callbackData: 'pick:yes')],
        ],
      ),
    ),
    parameters: const [IntrospectedParameter('chat', type: ClassType<Chat>())],
    returns: const ClassType<SendMessage>(),
  ),
  _handler(
    'pick',
    const CallbackMapping('pick:{choice}'),
    (arguments) => EditMessage('Picked ${arguments.single}'),
    parameters: const [
      IntrospectedParameter(
        'choice',
        type: ClassType<String>(),
        annotations: [DestinationVariable()],
      ),
    ],
    returns: const ClassType<EditMessage>(),
  ),
  _handler(
    'where',
    const UpdateMapping(),
    (arguments) => 'At ${(arguments.single! as Location).latitude}',
    parameters: const [
      IntrospectedParameter('location', type: ClassType<Location>()),
    ],
  ),
  _handler(
    'ban',
    const CommandMapping('/ban', from: 'isChatAdmin()'),
    (_) => 'Banned',
  ),
];

void main() {
  captureLogs();

  Future<void> withBot(
    TelegramTester telegram,
    Future<void> Function() body, {
    bool run = true,
  }) => const ApplicationContextRunner()
      .withUserConfiguration(
        BeanModule('bot', [
          BeanDefinition<_Bot>(
            name: 'bot',
            create: (_) => _Bot(),
            annotations: const [BotController()],
            annotatedMethods: _routes,
          ),
        ]),
      )
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
      .withAutoConfiguration(springSecurityCoreAutoConfiguration)
      .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
      .withAutoConfiguration(springBootStarterTelegramSecurityAutoConfiguration)
      .withAutoConfiguration(springBootStarterTelegramPollingAutoConfiguration)
      .withBeanOverride<BotApiTransport>(telegram)
      .runAsync((context) async {
        expect(context.startupFailure, isNull);
        final runner = context.getBean<TelegramBotRunner>();
        if (run) {
          // A context runner calls no ApplicationRunner, as Spring's.
          await runner.run(ApplicationArguments(const []));
        }
        try {
          await body();
        } finally {
          await runner.destroy();
        }
      });

  test('no token: the tester is the Bot API', () async {
    final telegram = TelegramTester();
    await withBot(telegram, () async {
      expect(telegram.callsOf('getMe'), hasLength(1));
      await telegram.command('/echo hi');
      expect(telegram.lastMessage?.text, 'Echo: hi');
      expect(telegram.lastMessage?.chat.id, 7);
      expect(telegram.texts, ['Echo: hi']);
    });
  });

  test('each method is answered with a value of the type it returns', () async {
    final telegram = TelegramTester();
    final client = TelegramClient(telegram);
    expect(await client.sendChatAction(chatId: 7, action: 'typing'), isTrue);
    final album = await client.sendMediaGroup(
      chatId: 7,
      media: const [
        InputMediaPhoto(media: InputFileId('a'), caption: 'One'),
        InputMediaPhoto(media: InputFileId('b')),
      ],
    );
    expect([for (final message in album) message.caption], ['One', null]);
    expect((await client.getMyName()).name, '');
    expect((await client.getMyDescription()).description, '');
    expect((await client.getMyShortDescription()).shortDescription, '');
    expect(await client.getChatMenuButton(), isA<MenuButtonDefault>());
    expect(
      (await client.getMyDefaultAdministratorRights()).canManageChat,
      isFalse,
    );
    final copy = await client.copyMessage(
      chatId: 7,
      fromChatId: 8,
      messageId: 1,
    );
    expect(telegram.messages.last.messageId, copy.messageId);
    expect((await client.getFile(fileId: 'abc')).filePath, 'files/abc');
    expect(await client.getMyCommands(), isEmpty);
    await expectLater(
      client.getWebhookInfo(),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'TelegramTester has no answer of its own to getWebhookInfo, which '
              'returns a WebhookInfo: script one with '
              "respond('getWebhookInfo', ...)",
        ),
      ),
    );
  });

  test("the bot's buttons are pressed; an edit changes the message", () async {
    final telegram = TelegramTester();
    await withBot(telegram, () async {
      await telegram.command('/menu');
      await telegram.press('Yes');
      expect(telegram.edits.single.text, 'Picked yes');
      expect(telegram.lastMessage?.text, 'Picked yes');
      expect(
        () => telegram.press('No'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'No inline button "No" in the messages of the bot; it has none',
          ),
        ),
      );
    });
  });

  test('a location, another user, another chat', () async {
    final telegram = TelegramTester();
    await withBot(telegram, () async {
      await telegram.location(48.85, 2.35);
      expect(telegram.lastMessage?.text, 'At 48.85');
      await telegram.command(
        '/echo there',
        from: const User(id: 9, isBot: false, firstName: 'Grace'),
        chat: const Chat(id: -5, type: 'supergroup'),
      );
      expect(telegram.callsOf('sendMessage').last.parameters['chat_id'], -5);
    });
  });

  test("Telegram's answers scripted: administrators, a refusal", () async {
    final telegram = TelegramTester();
    await withBot(telegram, () async {
      telegram.respond('getChatAdministrators', [
        {
          'status': 'creator',
          'user': {'id': 7, 'is_bot': false, 'first_name': 'Ada'},
          'is_anonymous': false,
        },
      ]);
      await telegram.command(
        '/ban',
        chat: const Chat(id: -5, type: 'supergroup'),
      );
      expect(telegram.lastMessage?.text, 'Banned');
      telegram
        ..clear()
        ..fail(
          'sendMessage',
          code: 429,
          description: 'Too Many',
          retryAfter: 0,
        );
      await telegram.command('/echo again');
      expect(telegram.callsOf('sendMessage'), hasLength(2));
      expect(telegram.lastMessage?.text, 'Echo: again');
    });
  });

  test('a bot that does not poll: the test is told why', () async {
    final telegram = TelegramTester(
      pollTimeout: const Duration(milliseconds: 100),
    );
    await withBot(telegram, run: false, () async {
      await expectLater(
        telegram.write('hi'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('feeds it through long polling'),
          ),
        ),
      );
    });
  });
}
