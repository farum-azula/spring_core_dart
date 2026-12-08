// The chat directory: chats named by id or @username, resolved once and
// kept by id (a renamed channel keeps its routes, a name taken over does
// not get them), the channel of a discussion group, the administrators
// with their cache, and what the updates tell (migrations, membership,
// renames); the routes and arguments built on it.
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

final class _Bot {
  final calls = <String>[];
}

IntrospectedMethod<_Bot> _method(
  String name,
  Object mapping, {
  List<IntrospectedParameter> parameters = const [],
}) => IntrospectedMethod<_Bot>(
  name,
  invoke: (bot, arguments) {
    bot.calls.add('$name $arguments');
    return null;
  },
  parameters: parameters,
  isVoid: true,
  annotations: [mapping],
);

final class _Stored implements TelegramChatResolver {
  @override
  Future<KnownChat?> resolve(String reference) async =>
      reference == '@stored' ? const KnownChat(-1077, type: 'channel') : null;
}

void main() {
  final logs = captureLogs();
  late FakeTelegram telegram;
  late _Bot bot;

  setUp(() => telegram = FakeTelegram());

  TelegramChatDirectory directory({DateTime Function()? clock}) =>
      TelegramChatDirectory(
        TelegramClient(telegram),
        resolvers: [_Stored()],
        clock: clock,
      );

  TelegramMessageHandler handlers(
    List<IntrospectedMethod<_Bot>> methods, {
    BotController controller = const BotController(),
    String Function(String text)? placeholders,
  }) {
    bot = _Bot();
    final client = TelegramClient(telegram);
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(
        BeanDefinition<_Bot>(
          name: 'bot',
          create: (_) => bot,
          annotations: [controller],
          annotatedMethods: methods,
        ),
      );
    return TelegramMessageHandler(
      beanFactory: factory,
      client: client,
      directory: TelegramChatDirectory(client),
      placeholders: placeholders,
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

  group('resolving a reference', () {
    test('an id without a call, a @username by getChat, then kept', () async {
      telegram.chats['@neon_news'] = chatInfo(
        -1001,
        'channel',
        username: 'neon_news',
      );
      final chats = directory();
      expect((await chats.resolve('-1009'))!.id, -1009);
      expect((await chats.resolve('@neon_news'))!.id, -1001);
      expect((await chats.resolve('@neon_news'))!.id, -1001);
      expect(telegram.methods, ['getChat']);
      expect(chats.idOf('NEON_NEWS'), -1001);
    });

    test("the application's resolver first; a missing name throws", () async {
      final chats = directory();
      expect((await chats.resolve('@stored'))!.id, -1077);
      expect(telegram.methods, isEmpty);
      await expectLater(
        chats.resolve('@missing_channel'),
        throwsA(isA<TelegramChatNotFoundException>()),
      );
      expect(await chats.resolve('not a reference'), isNull);
    });

    test(
      'at the start: a missing name stops it, Telegram away warns',
      () async {
        final chats = directory()..expect('@missing_channel');
        await expectLater(
          chats.resolveExpected(),
          throwsA(isA<TelegramChatNotFoundException>()),
        );
        final away = TelegramChatDirectory(TelegramClient(_Away()))
          ..expect('@neon_news');
        await away.resolveExpected();
        expect(
          logs.messages,
          contains(startsWith('The chat @neon_news is not resolved yet')),
        );
      },
    );
  });

  group('routes', () {
    test(
      "a channel's posts by its name: renamed, it keeps them; a name "
      'taken over does not get them',
      () async {
        telegram.chats['@neon_news'] = chatInfo(
          -1001,
          'channel',
          username: 'neon_news',
        );
        final telegramBot = handlers([
          _method('news', const ChannelPostMapping(channels: ['@neon_news'])),
        ]);
        expect(
          await telegramBot.handleUpdate(
            channelPost(-1001, username: 'neon_news'),
          ),
          isTrue,
        );
        expect(
          await telegramBot.handleUpdate(
            channelPost(-1001, username: 'neon_updates'),
          ),
          isTrue,
        );
        expect(
          await telegramBot.handleUpdate(
            channelPost(-1002, username: 'neon_news'),
          ),
          isFalse,
        );
        expect(telegram.methods, ['getChat']);
      },
    );

    test('channels: in comments, the discussion groups of them', () async {
      telegram.chats
        ..['@neon_news'] = chatInfo(-1001, 'channel', username: 'neon_news')
        ..[-200] = chatInfo(-200, 'supergroup', linkedChatId: -1001)
        ..[-300] = chatInfo(-300, 'supergroup', linkedChatId: -1003);
      final telegramBot = handlers([
        _method('ban', const CommandMapping('/ban', channels: ['@neon_news'])),
      ]);
      Update ban(int chat) =>
          message('/ban', command: true, chatType: 'supergroup', chatId: chat);
      expect(await telegramBot.handleUpdate(ban(-200)), isTrue);
      expect(await telegramBot.handleUpdate(ban(-300)), isFalse);
      expect(
        await telegramBot.handleUpdate(message('/ban', command: true)),
        isFalse,
      );
    });

    test('ChatType.discussion: a supergroup linked to a channel', () async {
      telegram.chats
        ..[-200] = chatInfo(-200, 'supergroup', linkedChatId: -1001)
        ..[-300] = chatInfo(-300, 'supergroup');
      final telegramBot = handlers([
        _method(
          'ban',
          const CommandMapping('/ban', chats: [ChatType.discussion]),
        ),
      ]);
      Update ban(int chat) =>
          message('/ban', command: true, chatType: 'supergroup', chatId: chat);
      expect(await telegramBot.handleUpdate(ban(-200)), isTrue);
      expect(await telegramBot.handleUpdate(ban(-200)), isTrue);
      expect(await telegramBot.handleUpdate(ban(-300)), isFalse);
      expect(
        await telegramBot.handleUpdate(
          message('/ban', command: true, chatType: 'group', chatId: -400),
        ),
        isFalse,
      );
      expect(telegram.methods, ['getChat', 'getChat']);
    });

    test('a placeholder of channels: is resolved, a bad one stops', () {
      expect(
        problemsOf(
          () => handlers(
            [
              _method('a', const ChannelPostMapping(channels: [r'${news}'])),
              _method('b', const ChannelPostMapping(channels: ['news'])),
            ],
            placeholders: (text) => text == r'${news}' ? 'neon' : text,
          ),
        ),
        [
          contains('"neon" is no channel'),
          contains('"news" is no channel'),
        ],
      );
    });
  });

  group('@LinkedChannel()', () {
    const linked = IntrospectedParameter(
      'channel',
      type: ClassType<Chat>(),
      annotations: [LinkedChannel()],
    );
    const maybeLinked = IntrospectedParameter(
      'channel',
      type: ClassType<Chat>(nullable: true),
      annotations: [LinkedChannel()],
    );

    test('in comments, the channel', () async {
      telegram.chats
        ..[-200] = chatInfo(-200, 'supergroup', linkedChatId: -1001)
        ..[-1001] = chatInfo(-1001, 'channel', title: 'Neon News');
      final telegramBot = handlers([
        _method(
          'source',
          const CommandMapping('/source', chats: [ChatType.discussion]),
          parameters: const [linked],
        ),
        _method(
          'mine',
          const CommandMapping('/mine'),
          parameters: const [
            maybeLinked,
          ],
        ),
      ]);
      await telegramBot.handleUpdate(
        message('/source', command: true, chatType: 'supergroup', chatId: -200),
      );
      await telegramBot.handleUpdate(message('/mine', command: true));
      expect(bot.calls.first, "source [Instance of 'Chat']");
      expect(bot.calls.last, 'mine [null]');
    });

    test('a Chat on a route that may run elsewhere stops the start', () {
      expect(
        problemsOf(
          () => handlers([
            _method(
              'a',
              const CommandMapping('/a'),
              parameters: const [linked],
            ),
            _method(
              'b',
              const ChannelPostMapping(),
              parameters: const [linked],
            ),
          ]),
        ),
        [
          contains('_Bot.a: @LinkedChannel() channel has no channel outside'),
          contains('_Bot.b: @LinkedChannel() channel has no channel outside'),
        ],
      );
    });
  });

  group('what the updates tell', () {
    test('a migrated group, a membership change, a rename', () async {
      final chats = directory();
      telegram.chats[-5] = chatInfo(-5, 'group');
      await chats.chat(-5);
      chats.onApplicationEvent(
        TelegramUpdateEvent(
          Update.fromJson({
            'update_id': 1,
            'message': {
              'message_id': 1,
              'date': 0,
              'chat': {'id': -5, 'type': 'group'},
              'migrate_to_chat_id': -1005,
            },
          }),
        ),
      );
      expect(chats.currentId(-5), -1005);
      telegram.chats[-1005] = chatInfo(-1005, 'supergroup', username: 'old');
      expect((await chats.chat(-5))!.id, -1005);
      chats.onApplicationEvent(
        TelegramUpdateEvent(
          message('hi', chatType: 'supergroup', chatId: -1005),
        ),
      );
      expect((await chats.chat(-1005))!.username, isNull);
      telegram.administrators[-1005] = [42];
      expect(await chats.administrators(-1005), {42});
      expect(chats.isAdministrator(-1005, 42), isTrue);
      chats.onApplicationEvent(
        TelegramUpdateEvent(
          Update.fromJson({
            'update_id': 2,
            'my_chat_member': {
              'chat': {'id': -1005, 'type': 'supergroup'},
              'from': {'id': 42, 'is_bot': false, 'first_name': 'Admin'},
              'date': 0,
              'old_chat_member': {
                'status': 'member',
                'user': {'id': 1, 'is_bot': true, 'first_name': 'Bot'},
              },
              'new_chat_member': {
                'status': 'left',
                'user': {'id': 1, 'is_bot': true, 'first_name': 'Bot'},
              },
            },
          }),
        ),
      );
      expect(chats.isAdministrator(-1005, 42), isNull);
    });

    test('the administrators are kept for admin-cache', () async {
      var now = DateTime(2026);
      final chats = directory(clock: () => now);
      telegram.administrators[-5] = [42];
      await chats.administrators(-5);
      expect(chats.isAdministrator(-5, 42), isTrue);
      now = now.add(const Duration(minutes: 2));
      expect(chats.isAdministrator(-5, 42), isNull);
      await chats.administrators(-5);
      expect(
        telegram.methods.where((m) => m == 'getChatAdministrators'),
        hasLength(2),
      );
    });
  });
}

final class _Away implements BotApiTransport {
  @override
  Future<Map<String, Object?>> send(
    String method,
    Map<String, Object?> parameters,
  ) => throw Exception('network is unreachable');

  @override
  Future<Never> download(String filePath) => throw UnimplementedError();
}
