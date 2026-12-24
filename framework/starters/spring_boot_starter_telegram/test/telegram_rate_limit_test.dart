// Rate limits per user (BOT-20): @RateLimiter on a bot's handler (and its
// class, and a BotRouter route's rateLimit:), counted by the sender, the
// chat or a SpEL key; a press past it gets an alert, a message a reply in
// the sender's language; the store out of reach refuses or lets through;
// limits and keys that cannot work, or limits nobody applies, stop the
// start; the module with the application's store.
import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

final class _Bot {}

final class _Broken implements RateLimitStore {
  @override
  Future<RateLimitDecision> tryAcquire(
    String key,
    RateLimit limit, {
    int permits = 1,
  }) => throw StateError('unreachable');

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final logs = captureLogs();
  late FakeTelegram telegram;
  late List<String> handled;

  IntrospectedMethod<_Bot> method(
    String name,
    List<Object> annotations, {
    List<CompiledExpression> expressions = const [],
  }) => IntrospectedMethod<_Bot>(
    name,
    invoke: (_, _) {
      handled.add(name);
      return null;
    },
    isVoid: true,
    annotations: annotations,
    expressions: expressions,
  );

  TelegramMessageHandler handlers({
    List<IntrospectedMethod<_Bot>> methods = const [],
    List<Object> classAnnotations = const [],
    List<BotRouter> routers = const [],
    RateLimitStore? store,
    RateLimitStoreFailure onStoreFailure = RateLimitStoreFailure.deny,
    MessageSource? messages,
    bool limits = true,
    bool security = false,
  }) {
    telegram = FakeTelegram();
    handled = [];
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(
        BeanDefinition<_Bot>(
          name: 'bot',
          create: (_) => _Bot(),
          annotations: [const BotController(), ...classAnnotations],
          annotatedMethods: methods,
        ),
      );
    return TelegramMessageHandler(
      beanFactory: factory,
      client: TelegramClient(telegram),
      routers: routers,
      interceptors: [
        if (limits)
          BotRateLimitInterceptor(
            store ?? InMemoryRateLimitStore(clockMicros: () => 0),
            keys: [
              const UserRateLimitKey(),
              const ChatRateLimitKey(),
              ExpressionRateLimitKey(
                security ? MethodSecurityExpressionHandler() : null,
              ),
            ],
            messages: BotMessages(messages),
            onStoreFailure: onStoreFailure,
            placeholders: (text) => text.replaceAll(r'${limit}', '1/1m'),
          ),
      ],
      updateInterceptors: [
        if (security)
          TelegramSecurityInterceptor([
            SenderAuthenticationConverter(TelegramAuthoritiesMapper.defaults()),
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

  List<Object?> replies() => [
    for (final call in telegram.callsOf('sendMessage')) call['text'],
  ];

  test('per sender: past the limit, a reply with the wait', () async {
    final bot = handlers(
      methods: [
        method('export', const [
          CommandMapping('/export'),
          RateLimiter('2/1m'),
        ]),
      ],
    );
    for (final from in [7, 7, 7, 8]) {
      await bot.handleUpdate(message('/export', command: true, from: from));
    }
    expect(handled, ['export', 'export', 'export']);
    expect(replies(), ['Too many requests: try again in 30 s']);
  });

  test('a press past it: an alert, no other answer', () async {
    final bot = handlers(
      methods: [
        method('done', const [CallbackMapping('done'), RateLimiter('1/1m')]),
      ],
    );
    await bot.handleUpdate(press('done'));
    await bot.handleUpdate(press('done'));
    expect(handled, ['done']);
    expect(telegram.callsOf('answerCallbackQuery'), [
      {'callback_query_id': 'q1'},
      {
        'callback_query_id': 'q1',
        'text': 'Too many requests: try again in 60 s',
        'show_alert': true,
      },
    ]);
  });

  // The class's limit is taken before the method's: an update the method
  // refuses still counts against the class.
  test('key: chat counts a group together; the class and the method', () async {
    final bot = handlers(
      classAnnotations: const [RateLimiter('3/1m', key: 'chat')],
      methods: [
        method('poll', const [CommandMapping('/poll'), RateLimiter('1/1m')]),
        method('vote', const [CommandMapping('/vote')]),
      ],
    );
    Update inGroup(String text, int from) =>
        message(text, command: true, chatType: 'group', chatId: -5, from: from);
    await bot.handleUpdate(inGroup('/poll', 1));
    await bot.handleUpdate(inGroup('/poll', 1));
    await bot.handleUpdate(inGroup('/vote', 2));
    await bot.handleUpdate(inGroup('/vote', 3));
    await bot.handleUpdate(inGroup('/vote', 4));
    expect(handled, ['poll', 'vote']);
  });

  test("a BotRouter route's rateLimit:, its limit a placeholder", () async {
    final bot = handlers(
      routers: [
        BotRouter()..command(
          '/ping',
          (_) => 'pong',
          rateLimit: const RateLimiter(r'${limit}'),
        ),
      ],
    );
    await bot.handleUpdate(message('/ping', command: true));
    await bot.handleUpdate(message('/ping', command: true));
    expect(replies(), ['pong', 'Too many requests: try again in 60 s']);
  });

  test("the answer in the sender's language", () async {
    final bot = handlers(
      methods: [
        method('export', const [
          CommandMapping('/export'),
          RateLimiter('1/1m'),
        ]),
      ],
      messages: StaticMessageSource()
        ..addMessage(
          rateLimitedMessageCode,
          'de',
          '[de] Too many requests: again in {0} s',
        ),
    );
    Update fromGerman() => Update.fromJson({
      'update_id': 1,
      'message': {
        'message_id': 5,
        'date': 0,
        'chat': {'id': 7, 'type': 'private'},
        'from': {
          'id': 7,
          'is_bot': false,
          'first_name': 'Ada',
          'language_code': 'de',
        },
        'text': '/export',
        'entities': [
          {'type': 'bot_command', 'offset': 0, 'length': 7},
        ],
      },
    });
    await bot.handleUpdate(fromGerman());
    await bot.handleUpdate(fromGerman());
    expect(replies(), ['[de] Too many requests: again in 60 s']);
  });

  test('the store out of reach: refused, or let through', () async {
    final denying = handlers(
      methods: [
        method('export', const [
          CommandMapping('/export'),
          RateLimiter('1/1m'),
        ]),
      ],
      store: _Broken(),
    );
    await denying.handleUpdate(message('/export', command: true));
    expect(handled, isEmpty);
    expect(replies(), ['Too many requests: try again in 60 s']);
    expect(
      logs.messages.single,
      'The rate limit store failed for _Bot.export: StateError; the update '
      'is refused',
    );

    final allowing = handlers(
      methods: [
        method('export', const [
          CommandMapping('/export'),
          RateLimiter('1/1m', onStoreFailure: RateLimitStoreFailure.allow),
        ]),
      ],
      store: _Broken(),
    );
    await allowing.handleUpdate(message('/export', command: true));
    expect(handled, ['export']);
  });

  test('limits and keys that cannot work stop the start', () {
    expect(
      problemsOf(
        () => handlers(
          methods: [
            method('a', const [CommandMapping('/a'), RateLimiter('often')]),
            method('b', const [
              CommandMapping('/b'),
              RateLimiter('1/1m', key: 'ip'),
            ]),
            method('c', const [
              CommandMapping('/c'),
              RateLimiter('1/1m', key: '#{principal.id}'),
            ]),
          ],
        ),
      ),
      [
        contains('_Bot.a: @RateLimiter(often): A rate limit is <count>/'),
        contains("_Bot.b: @RateLimiter(key: ip) is no key of a bot's handler"),
        contains(
          "_Bot.c: @RateLimiter(key: #{principal.id}) needs the bot's "
          'security (spring.telegram.bot.security.enabled)',
        ),
      ],
    );
  });

  test('without the rate limiting, a @RateLimiter stops the start', () {
    expect(
      problemsOf(
        () => handlers(
          limits: false,
          methods: [
            method('export', const [
              CommandMapping('/export'),
              RateLimiter('1/1m'),
            ]),
          ],
        ),
      ),
      [
        contains(
          "_Bot.export: has @RateLimiter, but the bot's rate limiting is "
          'out of the build (spring.telegram.bot.rate-limit.enabled: false)',
        ),
      ],
    );
  });

  group('a compiled SpEL key', () {
    var calls = 0;
    setUp(() => calls = 0);
    CompiledExpression sender(
      Type annotation, [
      Object? Function(MethodSecurityExpressionRoot root)? value,
    ]) => CompiledExpression(annotation, 'key', 'authentication.name', (input) {
      calls++;
      final root = input.root! as MethodSecurityExpressionRoot;
      return (value ?? (root) => root.authentication?.name)(root);
    });

    Future<List<String>> send(TelegramMessageHandler bot) async {
      for (final from in [1, 1, 2]) {
        await bot.handleUpdate(message('/poll', command: true, from: from));
      }
      return handled;
    }

    test("a handler's: counts the senders as its text would", () async {
      final bot = handlers(
        security: true,
        methods: [
          method(
            'poll',
            const [
              CommandMapping('/poll'),
              RateLimiter('1/1m', key: '#{authentication.name}'),
            ],
            expressions: [sender(RateLimiter)],
          ),
        ],
      );
      expect(await send(bot), ['poll', 'poll']);
      expect(calls, 3);
    });

    test("a BotRouter route's, given by expressions:", () async {
      final bot = handlers(
        security: true,
        routers: [
          BotRouter()..command(
            '/poll',
            (_) => 'poll',
            rateLimit: const RateLimiter(
              '1/1m',
              key: '#{authentication.name}',
            ),
            expressions: [sender(RateLimiter)],
          ),
        ],
      );
      for (final from in [1, 1, 2]) {
        await bot.handleUpdate(message('/poll', command: true, from: from));
      }
      expect(replies(), [
        'poll',
        'Too many requests: try again in 60 s',
        'poll',
      ]);
      expect(calls, 3);
    });

    test(
      'when it throws, or gives a Future, the interpreter answers',
      () async {
        for (final value in <Object? Function(MethodSecurityExpressionRoot)>[
          (root) => throw StateError('compiled'),
          (root) => Future.syncValue('everyone'),
        ]) {
          calls = 0;
          final bot = handlers(
            security: true,
            methods: [
              method(
                'poll',
                const [
                  CommandMapping('/poll'),
                  RateLimiter('1/1m', key: '#{authentication.name}'),
                ],
                expressions: [sender(RateLimiter, value)],
              ),
            ],
          );
          expect(await send(bot), ['poll', 'poll']);
          expect(calls, 3);
        }
      },
    );

    test("the class's key, compiled into each method", () async {
      final bot = handlers(
        security: true,
        classAnnotations: const [
          RateLimiter('1/1m', key: '#{authentication.name}'),
        ],
        methods: [
          method(
            'poll',
            const [CommandMapping('/poll')],
            expressions: [sender(RateLimiter)],
          ),
        ],
      );
      expect(await send(bot), ['poll', 'poll']);
      expect(calls, 3);
    });
  });

  group('the module', () {
    ApplicationContextRunner runner(TelegramTester tester) =>
        const ApplicationContextRunner()
            .withAutoConfiguration(springBootAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterRestclientAutoConfiguration,
            )
            .withAutoConfiguration(springSecurityCoreAutoConfiguration)
            .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterTelegramSecurityAutoConfiguration,
            )
            .withAutoConfiguration(
              springBootStarterTelegramPollingAutoConfiguration,
            )
            .withAutoConfiguration(
              springBootStarterTelegramRateLimitAutoConfiguration,
            )
            .withBean<BotRouter>(
              () => BotRouter()
                ..command(
                  '/ping',
                  (_) => 'pong',
                  rateLimit: const RateLimiter(
                    '1/1m',
                    key: '#{authentication.name}',
                  ),
                ),
            )
            .withBeanOverride<BotApiTransport>(tester);

    test('a SpEL key over the sender, in a running bot', () async {
      final tester = TelegramTester();
      await runner(tester).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final runner = context.getBean<TelegramBotRunner>();
        await runner.run(ApplicationArguments(const []));
        try {
          await tester.command('/ping');
          await tester.command('/ping');
          expect(tester.texts, [
            'pong',
            'Too many requests: try again in 60 s',
          ]);
        } finally {
          await runner.destroy();
        }
      });
    });

    test("the application's RateLimitStore", () async {
      final store = InMemoryRateLimitStore();
      await runner(TelegramTester())
          .withBean<RateLimitStore>(() => store)
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(
              context.getBean<BotRateLimitInterceptor>().store,
              same(store),
            );
          });
    });
  });
}
