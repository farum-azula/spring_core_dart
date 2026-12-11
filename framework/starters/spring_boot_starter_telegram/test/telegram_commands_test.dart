// The command menu: the scopes derived from the routes (each list holding
// what the less specific ones show), only what differs set, a list no
// longer wanted deleted, message keys in each language, the problems that
// stop the start, and the menu of a discussion group the bot first sees.
import 'dart:async';

import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

final class _Bot {}

final class _Tracker implements BackgroundWorkTracker {
  _Tracker(this.tracked);

  final List<Future<void>> tracked;

  @override
  void track(Future<void> work) => tracked.add(work);
}

IntrospectedMethod<_Bot> _command(CommandMapping mapping) =>
    IntrospectedMethod<_Bot>(
      mapping.destination!.substring(1),
      invoke: (_, _) => null,
      isVoid: true,
      annotations: [mapping],
    );

void main() {
  final logs = captureLogs();
  late FakeTelegram telegram;

  CommandMenuRegistrar menu(
    List<CommandMapping> commands, {
    MessageSource? messages,
    List<String> languages = const [],
    BotController controller = const BotController(),
  }) {
    telegram = FakeTelegram();
    final client = TelegramClient(telegram);
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(
        BeanDefinition<_Bot>(
          name: 'bot',
          create: (_) => _Bot(),
          annotations: [controller],
          annotatedMethods: [for (final c in commands) _command(c)],
        ),
      );
    final handler = TelegramMessageHandler(
      beanFactory: factory,
      client: client,
      expressions: MethodSecurityExpressionHandler(),
    )..afterPropertiesSet();
    return CommandMenuRegistrar(
      handler,
      messages: messages,
      languages: languages,
    )..afterPropertiesSet();
  }

  Future<void> start(CommandMenuRegistrar registrar) =>
      registrar.run(ApplicationArguments(const []));

  test('each scope holds what the less specific ones show', () async {
    final registrar = menu(const [
      CommandMapping('/help', description: 'Help'),
      CommandMapping(
        '/note',
        description: 'Add a note',
        chats: [ChatType.private],
      ),
      CommandMapping('/poll', description: 'A poll', chats: [ChatType.group]),
      CommandMapping(
        '/ban',
        description: 'Ban',
        chats: [ChatType.group],
        from: 'isChatAdmin()',
      ),
    ]);
    await start(registrar);
    expect(telegram.menus, {
      'default': ['/help Help'],
      'all_private_chats': ['/help Help', '/note Add a note'],
      'all_group_chats': ['/help Help', '/poll A poll'],
      'all_chat_administrators': ['/help Help', '/poll A poll', '/ban Ban'],
    });
  });

  test('a command of private chats and groups: in both lists', () async {
    final registrar = menu(const [
      CommandMapping(
        '/list',
        description: 'The list',
        chats: [ChatType.private, ChatType.group],
      ),
      CommandMapping(
        '/note',
        description: 'Add a note',
        chats: [ChatType.private],
      ),
      CommandMapping(
        '/comment',
        description: 'Comment',
        chats: [ChatType.group, ChatType.discussion],
      ),
    ]);
    await start(registrar);
    expect(telegram.menus, {
      'all_private_chats': ['/list The list', '/note Add a note'],
      'all_group_chats': ['/list The list', '/comment Comment'],
    });
  });

  test('out of the menu: no description, menu: false, a from: no scope '
      'expresses', () async {
    final registrar = menu(const [
      CommandMapping('/start'),
      CommandMapping('/hidden', description: 'Hidden', menu: false),
      CommandMapping(
        '/stats',
        description: 'Stats',
        from: "hasRole('ADMIN')",
      ),
      CommandMapping('/help', description: 'Help'),
    ]);
    await start(registrar);
    expect(telegram.menus, {
      'default': ['/help Help'],
    });
    expect(
      logs.messages,
      contains(startsWith('/stats is not in the menu: no scope')),
    );
  });

  test('a scope given: a general one is a level, one chat its own', () async {
    final registrar = menu(const [
      CommandMapping('/help', description: 'Help'),
      CommandMapping(
        '/note',
        description: 'Add a note',
        scope: BotCommandScopeAllPrivateChats(),
      ),
      CommandMapping(
        '/stats',
        description: 'Stats',
        from: "hasRole('ADMIN')",
        scope: BotCommandScopeChat(chatId: 42),
      ),
    ]);
    await start(registrar);
    expect(telegram.menus, {
      'default': ['/help Help'],
      'all_private_chats': ['/help Help', '/note Add a note'],
      'chat:42': ['/stats Stats'],
    });
  });

  test("the class's commandScope", () async {
    final registrar = menu(
      const [
        CommandMapping('/note', description: 'Add a note'),
      ],
      controller: const BotController(
        commandScope: BotCommandScopeAllPrivateChats(),
      ),
    );
    await start(registrar);
    expect(telegram.menus, {
      'all_private_chats': ['/note Add a note'],
    });
  });

  test('only what differs is set; what is no longer wanted goes', () async {
    final registrar = menu(const [
      CommandMapping('/help', description: 'Help'),
    ]);
    telegram.menus['default'] = ['/help Help'];
    telegram.menus['all_group_chats'] = ['/old Old'];
    await start(registrar);
    expect(telegram.methods.where((m) => m == 'setMyCommands'), isEmpty);
    expect(telegram.callsOf('deleteMyCommands').single, {
      'scope': {'type': 'all_group_chats'},
    });
    expect(telegram.menus, {
      'default': ['/help Help'],
    });
  });

  test('message keys in the default language and in each one', () async {
    final messages = StaticMessageSource()
      ..addMessages({'commands.note': 'Add a note'}, '')
      ..addMessages({'commands.note': '[ru] Add a note'}, 'ru');
    final registrar = menu(
      const [CommandMapping('/note', description: '{commands.note}')],
      messages: messages,
      languages: ['ru'],
    );
    await start(registrar);
    expect(telegram.menus['default'], ['/note Add a note']);
    expect(telegram.menus['default (ru)'], ['/note [ru] Add a note']);
  });

  test('a menu without keys is set once, for every language', () async {
    final registrar = menu(
      const [
        CommandMapping('/help', description: 'Help'),
      ],
      languages: ['ru'],
    );
    await start(registrar);
    expect(telegram.menus.keys, ['default']);
  });

  test('the problems stop the start', () {
    expect(
      () => menu(const [
        CommandMapping('/note', description: '{commands.note}'),
      ]),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('is a message key, and there is no message source'),
        ),
      ),
    );
    expect(
      () => menu(
        const [CommandMapping('/note', description: '{commands.note}')],
        messages: StaticMessageSource(),
      ),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('/note: no message commands.note'),
        ),
      ),
    );
    expect(
      () => menu([CommandMapping('/long', description: 'x' * 257)]),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('/long: its description has 257 characters'),
        ),
      ),
    );
  });

  test('Telegram out of reach: a warning, the start goes on', () async {
    final registrar = menu(const [
      CommandMapping('/help', description: 'Help'),
    ]);
    telegram.failing = true;
    await start(registrar);
    expect(
      logs.messages,
      contains(startsWith('The menu of default is not set')),
    );
  });

  test(
    "a discussion group's menu when the bot first sees it, with the "
    "groups' commands",
    () async {
      final registrar = menu(const [
        CommandMapping('/poll', description: 'A poll', chats: [ChatType.group]),
        CommandMapping(
          '/source',
          description: 'The post',
          chats: [ChatType.discussion],
        ),
      ]);
      telegram.chats[-200] = chatInfo(-200, 'supergroup', linkedChatId: -1001);
      telegram.chats[-300] = chatInfo(-300, 'supergroup');
      for (final chat in [-200, -200, -300]) {
        unawaited(
          registrar.onApplicationEvent(
            TelegramUpdateEvent(
              message('hi', chatType: 'supergroup', chatId: chat),
            ),
          ),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(telegram.menus, {
        'chat:-200': ['/poll A poll', '/source The post'],
      });
      expect(telegram.callsOf('getChat'), hasLength(2));
    },
  );

  test("a discussion group's menu is the work the listener returns, which "
      'the multicaster hands to the work tracker', () async {
    final registrar = menu(const [
      CommandMapping(
        '/source',
        description: 'The post',
        chats: [ChatType.discussion],
      ),
    ]);
    telegram.chats[-200] = chatInfo(-200, 'supergroup', linkedChatId: -1001);
    final tracked = <Future<void>>[];
    SimpleApplicationEventMulticaster()
      ..workTracker = _Tracker(tracked)
      ..addApplicationListener(
        ApplicationListenerAdapter.forListener<TelegramUpdateEvent>(registrar),
      )
      ..multicastEvent(
        TelegramUpdateEvent(
          message('hi', chatType: 'supergroup', chatId: -200),
        ),
      );
    expect(tracked, hasLength(1));
    expect(telegram.menus, isEmpty, reason: 'still being set');
    await Future.wait(tracked);
    expect(telegram.menus, {
      'chat:-200': ['/source The post'],
    });
    await registrar.onApplicationEvent(
      TelegramUpdateEvent(message('hi')),
    );
  });

  test('the module: the registrar of the handlers, the languages', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterTelegramCommandsAutoConfiguration,
        )
        .withPropertyValues([
          'spring.telegram.bot.token=123456:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw',
          'spring.telegram.bot.languages=ru,pt-br',
        ])
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final registrar = context.getBean<CommandMenuRegistrar>();
          expect(registrar.languages, ['ru', 'pt-br']);
          expect(
            registrar.handler,
            same(context.getBean<TelegramMessageHandler>()),
          );
        });
  });
}
