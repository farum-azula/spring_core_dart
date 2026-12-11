// The bot's security: each update's authentication (the sender with
// ROLE_USER and ROLE_ADMIN, a channel post anonymous), the routes' from:
// (SpEL, isChatAdmin() with the administrators fetched once), denials,
// the principal as an argument, and the telegramUser bean of the
// update's scope.
import 'dart:async';

import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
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
  Object? Function(_Bot bot, List<Object?> arguments)? invoke,
  List<CompiledExpression> expressions = const [],
}) => IntrospectedMethod<_Bot>(
  name,
  invoke:
      invoke ??
      (bot, arguments) {
        bot.calls.add('$name $arguments');
        return null;
      },
  parameters: parameters,
  isVoid: true,
  annotations: [mapping],
  expressions: expressions,
);

void main() {
  final logs = captureLogs();
  late _Bot bot;
  late FakeTelegram telegram;

  TelegramMessageHandler handlers(
    List<IntrospectedMethod<_Bot>> methods, {
    BotController controller = const BotController(),
    Set<int> admins = const {},
  }) {
    bot = _Bot();
    telegram = FakeTelegram();
    final client = TelegramClient(telegram);
    final directory = TelegramChatDirectory(client);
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
      directory: directory,
      expressions: MethodSecurityExpressionHandler(
        extensions: [TelegramEvaluationContextExtension(() => directory)],
      ),
      argumentResolvers: const [BotSecurityArgumentResolver()],
      interceptors: [
        const AccessDeniedAnswer(),
        ChatAdministratorsPreload(directory),
      ],
      updateInterceptors: [
        TelegramSecurityInterceptor([
          SenderAuthenticationConverter(
            TelegramAuthoritiesMapper.defaults(admins: admins),
          ),
        ]),
      ],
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

  group('the authentication of an update', () {
    test('the sender, ROLE_USER, ROLE_ADMIN for the admins', () async {
      final seen = <Authentication?>[];
      final telegramBot = handlers(
        [
          _method(
            'who',
            const CommandMapping('/who'),
            invoke: (_, _) {
              seen.add(SecurityContextHolder.getContext().authentication);
              return null;
            },
          ),
        ],
        admins: {42},
      );
      await telegramBot.handleUpdate(message('/who', command: true));
      await telegramBot.handleUpdate(message('/who', command: true, from: 42));
      final user = seen.first! as TelegramAuthentication;
      expect(user.principal, const TelegramUser(id: 7, firstName: 'Ada'));
      expect(user.name, '7');
      expect(user.isAuthenticated, isTrue);
      expect(user.authorities.map((a) => a.authority), ['ROLE_USER']);
      expect(seen.last!.authorities.map((a) => a.authority), [
        'ROLE_USER',
        'ROLE_ADMIN',
      ]);
      expect(SecurityContextHolder.getContext().authentication, isNull);
    });

    test('a channel post runs anonymous', () async {
      Authentication? seen;
      final telegramBot = handlers([
        _method(
          'post',
          const ChannelPostMapping(),
          invoke: (_, _) {
            seen = SecurityContextHolder.getContext().authentication;
            return null;
          },
        ),
      ]);
      await telegramBot.handleUpdate(channelPost(-1001));
      expect(seen, isA<AnonymousAuthenticationToken>());
    });

    test('two updates at once never see each other', () async {
      final gate = Completer<void>();
      final seen = <String>[];
      final telegramBot = handlers([
        _method(
          'slow',
          const CommandMapping('/slow'),
          invoke: (_, _) async {
            await gate.future;
            seen.add(SecurityContextHolder.getContext().authentication!.name);
            return null;
          },
        ),
        _method(
          'fast',
          const CommandMapping('/fast'),
          invoke: (_, _) {
            seen.add(SecurityContextHolder.getContext().authentication!.name);
            gate.complete();
            return null;
          },
        ),
      ]);
      await Future.wait([
        telegramBot.handleUpdate(message('/slow', command: true, from: 1)),
        telegramBot.handleUpdate(message('/fast', command: true, from: 2)),
      ]);
      expect(seen, ['2', '1']);
    });

    test('the principal and the authentication as arguments', () async {
      final telegramBot = handlers([
        _method(
          'me',
          const CommandMapping('/me'),
          parameters: const [
            IntrospectedParameter(
              'user',
              type: ClassType<TelegramUser>(nullable: true),
              annotations: [AuthenticationPrincipal()],
            ),
            IntrospectedParameter(
              'authentication',
              type: ClassType<Authentication>(nullable: true),
            ),
            IntrospectedParameter(
              'context',
              type: ClassType<SecurityContext>(),
              annotations: [CurrentSecurityContext()],
            ),
          ],
        ),
        _method(
          'post',
          const ChannelPostMapping(),
          parameters: const [
            IntrospectedParameter(
              'user',
              type: ClassType<TelegramUser>(nullable: true),
              annotations: [AuthenticationPrincipal()],
            ),
          ],
        ),
      ]);
      await telegramBot.handleUpdate(message('/me', command: true));
      await telegramBot.handleUpdate(channelPost(-1001));
      expect(bot.calls.first, startsWith('me [TelegramUser(7), Telegram'));
      expect(bot.calls.last, 'post [null]');
    });
  });

  group('a non-nullable @AuthenticationPrincipal()', () {
    List<IntrospectedMethod<_Bot>> post(Type type) => [
      _method(
        'post',
        const ChannelPostMapping(),
        parameters: [
          IntrospectedParameter(
            'user',
            type: type == TelegramUser
                ? const ClassType<TelegramUser>()
                : const ClassType<String>(),
            annotations: const [AuthenticationPrincipal()],
          ),
        ],
      ),
      _method(
        'me',
        const CommandMapping('/me'),
        parameters: [
          IntrospectedParameter(
            'user',
            type: type == TelegramUser
                ? const ClassType<TelegramUser>()
                : const ClassType<String>(),
            annotations: const [AuthenticationPrincipal()],
          ),
        ],
      ),
    ];

    test('an anonymous update is denied, never a cast error', () async {
      final telegramBot = handlers(post(TelegramUser));
      expect(await telegramBot.handleUpdate(channelPost(-1001)), isTrue);
      expect(bot.calls, isEmpty);
      expect(
        logs.messages.any((m) => m.contains('was denied: The parameter user')),
        isTrue,
      );
      await telegramBot.handleUpdate(message('/me', command: true));
      expect(bot.calls.single, startsWith('me [TelegramUser(7)'));
    });

    test('a principal of another type is denied', () async {
      final telegramBot = handlers(post(String));
      expect(
        await telegramBot.handleUpdate(message('/me', command: true)),
        isTrue,
      );
      expect(bot.calls, isEmpty);
      expect(
        logs.messages.any(
          (m) => m.contains('needs a principal of type String'),
        ),
        isTrue,
      );
    });
  });

  group('from:', () {
    test('a sender who does not meet it leaves the update to others', () async {
      final telegramBot = handlers(
        [
          _method(
            'ban',
            const CommandMapping('/ban', from: "hasRole('ADMIN')"),
          ),
          _method('rest', const UpdateMapping(fallback: true)),
        ],
        admins: {42},
      );
      await telegramBot.handleUpdate(message('/ban', command: true, from: 42));
      await telegramBot.handleUpdate(message('/ban', command: true));
      expect(bot.calls.map((c) => c.split(' ').first), ['ban', 'rest']);
    });

    test("the class's and the method's both hold", () async {
      final telegramBot = handlers(
        [
          _method(
            'ban',
            const CommandMapping('/ban', from: 'principal.id == 42'),
          ),
        ],
        controller: const BotController(from: "hasRole('ADMIN')"),
        admins: {42, 43},
      );
      await telegramBot.handleUpdate(message('/ban', command: true, from: 43));
      await telegramBot.handleUpdate(message('/ban', command: true, from: 42));
      expect(bot.calls, hasLength(1));
    });

    group('compiled', () {
      var calls = 0;
      setUp(() => calls = 0);
      CompiledExpression admin(
        Type annotation, [
        Object? Function(MethodSecurityExpressionRoot root)? value,
      ]) => CompiledExpression(annotation, 'from', "hasRole('ADMIN')", (input) {
        calls++;
        final root = input.root! as MethodSecurityExpressionRoot;
        return (value ?? (root) => root.hasRole('ADMIN'))(root);
      });

      Future<List<String>> run(List<CompiledExpression> expressions) async {
        final telegramBot = handlers(
          [
            _method(
              'ban',
              const CommandMapping('/ban', from: "hasRole('ADMIN')"),
              expressions: expressions,
            ),
            _method('rest', const UpdateMapping(fallback: true)),
          ],
          admins: {42},
        );
        await telegramBot.handleUpdate(
          message('/ban', command: true, from: 42),
        );
        await telegramBot.handleUpdate(message('/ban', command: true));
        return [for (final call in bot.calls) call.split(' ').first];
      }

      test('the compiled form decides instead of the text', () async {
        expect(await run([admin(CommandMapping)]), ['ban', 'rest']);
        expect(calls, 2);
      });

      test('when it throws, the interpreter answers', () async {
        expect(
          await run([
            admin(CommandMapping, (root) => throw StateError('compiled')),
          ]),
          ['ban', 'rest'],
        );
        expect(calls, 2);
      });

      test('a Future is no answer: the interpreter answers', () async {
        expect(
          await run([admin(CommandMapping, (root) => Future.syncValue(true))]),
          ['ban', 'rest'],
        );
        expect(calls, 2);
      });

      test("another annotation's expression of the same text is not "
          "this one's", () async {
        expect(await run([admin(UpdateMapping)]), ['ban', 'rest']);
        expect(calls, 0);
      });

      test("the class's from:, compiled into each method", () async {
        final telegramBot = handlers(
          [
            _method(
              'ban',
              const CommandMapping('/ban'),
              expressions: [admin(BotController)],
            ),
            _method('rest', const UpdateMapping(fallback: true)),
          ],
          controller: const BotController(from: "hasRole('ADMIN')"),
          admins: {42},
        );
        await telegramBot.handleUpdate(
          message('/ban', command: true, from: 42),
        );
        await telegramBot.handleUpdate(message('/ban', command: true));
        expect(bot.calls.map((c) => c.split(' ').first), ['ban']);
        expect(calls, greaterThanOrEqualTo(2));
      });
    });

    test('isChatAdmin(): the administrators, fetched once', () async {
      final telegramBot = handlers([
        _method(
          'ban',
          const CommandMapping(
            '/ban',
            chats: [ChatType.group],
            from: 'isChatAdmin()',
          ),
        ),
      ]);
      telegram.administrators[-5] = [42];
      Update ban(int from) => message(
        '/ban',
        command: true,
        chatType: 'supergroup',
        chatId: -5,
        from: from,
      );
      expect(await telegramBot.handleUpdate(ban(42)), isTrue);
      expect(await telegramBot.handleUpdate(ban(7)), isFalse);
      expect(await telegramBot.handleUpdate(ban(42)), isTrue);
      expect(
        telegram.methods.where((m) => m == 'getChatAdministrators'),
        hasLength(1),
      );
    });

    test('isChatAdmin() is false in a private chat, without a call', () async {
      final telegramBot = handlers([
        _method('ban', const CommandMapping('/ban', from: 'isChatAdmin()')),
      ]);
      expect(
        await telegramBot.handleUpdate(message('/ban', command: true)),
        isFalse,
      );
      expect(telegram.methods, isNot(contains('getChatAdministrators')));
    });

    test('an administrator who writes as the group is one', () async {
      final telegramBot = handlers([
        _method('ban', const CommandMapping('/ban', from: 'isChatAdmin()')),
      ]);
      final update = Update.fromJson({
        'update_id': 3,
        'message': {
          'message_id': 5,
          'date': 0,
          'chat': {'id': -5, 'type': 'supergroup'},
          'sender_chat': {'id': -5, 'type': 'supergroup'},
          'from': {'id': 1087968824, 'is_bot': true, 'first_name': 'Group'},
          'text': '/ban',
          'entities': [
            {'type': 'bot_command', 'offset': 0, 'length': 4},
          ],
        },
      });
      expect(await telegramBot.handleUpdate(update), isTrue);
    });

    test('administrators that cannot be fetched: not met', () async {
      final telegramBot = handlers([
        _method('ban', const CommandMapping('/ban', from: 'isChatAdmin()')),
      ]);
      expect(
        await telegramBot.handleUpdate(
          message('/ban', command: true, chatType: 'group', chatId: -9),
        ),
        isFalse,
      );
      expect(
        logs.messages,
        contains(contains('from: is not met, the administrators')),
      );
    });

    test('a broken expression stops the start', () {
      expect(
        problemsOf(
          () => handlers([
            _method('a', const CommandMapping('/a', from: 'hasRole(')),
          ]),
        ),
        [contains('_Bot.a: from: "hasRole("')],
      );
    });

    test("without the bot's security, from: stops the start", () {
      final factory = DefaultListableBeanFactory()
        ..registerBeanDefinition(
          BeanDefinition<_Bot>(
            name: 'bot',
            create: (_) => _Bot(),
            annotations: const [BotController()],
            annotatedMethods: [
              _method(
                'ban',
                const CommandMapping('/ban', from: 'isChatAdmin()'),
              ),
            ],
          ),
        );
      expect(
        problemsOf(
          () => TelegramMessageHandler(
            beanFactory: factory,
            client: TelegramClient(FakeTelegram()),
          ).afterPropertiesSet(),
        ),
        [
          contains(
            "_Bot.ban: from: (isChatAdmin()) needs the bot's security, which "
            'spring.telegram.bot.security.enabled: false leaves out of the '
            'build',
          ),
        ],
      );
    });

    test('a channel post in a class with from: stops the start', () {
      expect(
        problemsOf(
          () => handlers(
            [_method('b', const ChannelPostMapping())],
            controller: const BotController(from: "hasRole('ADMIN')"),
          ),
        ),
        [contains('_Bot.b: a channel post has no sender, so from:')],
      );
    });
  });

  group('denials', () {
    test('a denied press: an alert, logged at info, not a failure', () async {
      final telegramBot = handlers([
        _method(
          'delete',
          const CallbackMapping('delete'),
          invoke: (_, _) => throw AccessDeniedException('Not the owner'),
        ),
      ]);
      expect(await telegramBot.handleUpdate(press('delete')), isTrue);
      expect(telegram.bodies['answerCallbackQuery'], {
        'callback_query_id': 'q1',
        'text': 'Access denied',
        'show_alert': true,
      });
      expect(
        telegram.methods.where((m) => m == 'answerCallbackQuery'),
        hasLength(1),
      );
      expect(
        logs.messages,
        contains('The update 2 of 7 was denied: Not the owner'),
      );
    });
  });

  group('the telegramUser bean', () {
    Future<void> inContext(
      Future<void> Function(AssertableApplicationContext context) body,
    ) => const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterTelegramSecurityAutoConfiguration,
        )
        .withPropertyValues([
          'spring.telegram.bot.token=123456:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw',
          'spring.telegram.bot.admins=42',
        ])
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          await body(context);
        });

    test('the current sender behind a proxy; outside, an error', () async {
      await inContext((context) async {
        final user = context.getBean<TelegramUser>();
        final handler = context.getBean<TelegramMessageHandler>();
        Future<int> idIn(Update update) async {
          final ids = <int>[];
          await contextOf(handler, update).runAsCurrent(() async {
            ids.add(user.id);
          });
          return ids.single;
        }

        expect(await idIn(message('/a', from: 1)), 1);
        expect(await idIn(message('/a', from: 2)), 2);
        expect(
          () => user.id,
          throwsA(
            predicate(
              (Object e) => '$e'.contains('No Telegram update is handled'),
            ),
          ),
        );
      });
    });

    test('the security interceptor first; admins from properties', () async {
      await inContext((context) async {
        final handler = context.getBean<TelegramMessageHandler>();
        final security =
            handler.updateInterceptors.first as TelegramSecurityInterceptor;
        final converter =
            security.converters.last as SenderAuthenticationConverter;
        final authentication = await converter.convert(
          contextOf(handler, message('/a', from: 42)),
        );
        expect(authentication!.authorities.map((a) => a.authority), [
          'ROLE_USER',
          'ROLE_ADMIN',
        ]);
      });
    });
  });
}

/// The context of [update] as [handler] would handle it.
BotContext contextOf(TelegramMessageHandler handler, Update update) =>
    BotContext(
      update: update,
      kind: UpdateKind.of(update),
      client: handler.client,
      chat: update.message?.chat,
      from: update.message?.from,
      message: update.message,
    );
