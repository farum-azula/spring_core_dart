// Metrics and health (BOT-19): the observations of the updates (by kind
// and outcome) and of the Bot API calls (by method and error), nothing
// while the registry has no handler; the actuator's telegram health
// (getMe cached, a webhook's waiting updates and last error, no routes)
// and the modules with their switches.
import 'package:spring_boot_actuator/spring_boot_actuator.dart' show Status;
import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

final class _Recorded extends ObservationHandler {
  final stopped = <ObservationContext>[];

  @override
  void onStop(ObservationContext context) => stopped.add(context);
}

void main() {
  captureLogs();
  late FakeTelegram telegram;
  late _Recorded recorded;
  late ObservationRegistry registry;

  setUp(() {
    telegram = FakeTelegram();
    recorded = _Recorded();
    registry = ObservationRegistry(handlers: [recorded]);
  });

  List<String> observed() => [
    for (final context in recorded.stopped)
      [
        context.name,
        for (final MapEntry(:key, :value)
            in context.lowCardinalityKeyValues.entries)
          '$key=$value',
        if (context.error != null) 'failed',
      ].join(' '),
  ];

  TelegramMessageHandler handlers({
    List<UpdateInterceptor> updateInterceptors = const [],
    List<BotApiInterceptor> apiInterceptors = const [],
    bool routes = true,
  }) => TelegramMessageHandler(
    beanFactory: DefaultListableBeanFactory(),
    client: TelegramClient(telegram, interceptors: apiInterceptors),
    routers: [
      if (routes)
        BotRouter()
          ..command('/note', (_) {})
          ..command('/boom', (_) => throw StateError('boom'))
          ..on((MediaGroup album, BotContext context) {}),
    ],
    updateInterceptors: updateInterceptors,
  )..afterPropertiesSet();

  group('observations', () {
    test('the updates: by kind and outcome', () async {
      final bot = handlers(
        updateInterceptors: [TelegramUpdateObservation(registry)],
      );
      await bot.handleUpdate(message('/note', command: true));
      await bot.handleUpdate(press('nothing'));
      await expectLater(
        bot.handleUpdate(message('/boom', command: true)),
        throwsStateError,
      );
      final part = message('photo');
      await bot.handleUpdate(
        part,
        mediaGroup: MediaGroup('g1', [part.message!]),
      );
      expect(observed(), [
        'telegram.bot.updates kind=message outcome=handled',
        'telegram.bot.updates kind=callback_query outcome=unhandled',
        'telegram.bot.updates kind=message outcome=error failed',
        'telegram.bot.updates kind=album outcome=handled',
      ]);
      expect(recorded.stopped.first.duration, isNotNull);
    });

    test('the Bot API calls: by method and error', () async {
      final client = TelegramClient(
        telegram,
        interceptors: [TelegramApiObservation(registry)],
      );
      telegram.answers['getMe'] = {'ok': true, 'result': botInfo()};
      telegram.answers['sendMessage'] = {
        'ok': false,
        'error_code': 403,
        'description': 'Forbidden: bot was blocked by the user',
      };
      await client.getMe();
      await expectLater(
        client.sendMessage(chatId: 7, text: 'Hi'),
        throwsA(isA<TelegramApiException>()),
      );
      telegram.failing = true;
      await expectLater(client.getMe(), throwsException);
      expect(observed(), [
        'telegram.bot.api.calls method=getMe error=none',
        'telegram.bot.api.calls method=sendMessage error=403 failed',
        'telegram.bot.api.calls method=getMe error=io failed',
      ]);
    });

    test('a registry without handlers: nothing observed', () async {
      final bot = handlers(
        updateInterceptors: const [
          TelegramUpdateObservation(ObservationRegistry.noop),
        ],
        apiInterceptors: const [
          TelegramApiObservation(ObservationRegistry.noop),
        ],
      );
      expect(await bot.handleUpdate(message('/note', command: true)), isTrue);
      await bot.client.deleteWebhook();
      expect(telegram.methods, ['deleteWebhook']);
    });
  });

  group('health', () {
    late DateTime now;
    setUp(() => now = DateTime.utc(2026, 12, 3, 12));

    TelegramHealthIndicator indicator({
      bool webhook = false,
      bool routes = true,
    }) => TelegramHealthIndicator(
      handlers(routes: routes),
      webhook: webhook,
      now: () => now,
    );

    Map<String, Object?> webhookInfo({int pending = 0, DateTime? lastError}) =>
        {
          'ok': true,
          'result': {
            'url': 'https://bot.example.com/telegram',
            'has_custom_certificate': false,
            'pending_update_count': pending,
            if (lastError != null) ...{
              'last_error_date': lastError.millisecondsSinceEpoch ~/ 1000,
              'last_error_message': 'Connection timed out',
            },
          },
        };

    test('UP with the username; getMe asked once a minute', () async {
      telegram.answers['getMe'] = {'ok': true, 'result': botInfo()};
      final health = indicator();
      final first = await health.health();
      expect(first.status, Status.up);
      expect(first.details, {'username': 'notes_bot'});
      now = now.add(const Duration(seconds: 30));
      await health.health();
      expect(telegram.callsOf('getMe'), hasLength(1));
      now = now.add(const Duration(seconds: 31));
      await health.health();
      expect(telegram.callsOf('getMe'), hasLength(2));
    });

    test('DOWN when Telegram does not answer', () async {
      telegram.answers['getMe'] = {
        'ok': false,
        'error_code': 401,
        'description': 'Unauthorized',
      };
      final health = await indicator().health();
      expect(health.status, Status.down);
      expect('${health.details['error']}', contains('Unauthorized'));
    });

    test('a webhook: DOWN while updates wait after a recent error', () async {
      telegram.answers['getMe'] = {'ok': true, 'result': botInfo()};
      final health = indicator(webhook: true);

      telegram.answers['getWebhookInfo'] = webhookInfo(
        pending: 3,
        lastError: now.subtract(const Duration(minutes: 1)),
      );
      final failing = await health.health();
      expect(failing.status, Status.down);
      expect(failing.details, {
        'username': 'notes_bot',
        'pendingUpdateCount': 3,
        'lastErrorDate': '2026-12-03T11:59:00.000Z',
        'lastErrorMessage': 'Connection timed out',
      });

      telegram.answers['getWebhookInfo'] = webhookInfo(
        lastError: now.subtract(const Duration(minutes: 1)),
      );
      expect((await health.health()).status, Status.up);

      telegram.answers['getWebhookInfo'] = webhookInfo(
        pending: 3,
        lastError: now.subtract(const Duration(minutes: 10)),
      );
      expect((await health.health()).status, Status.up);
    });

    test('a bot without routes: UNKNOWN, nothing asked', () async {
      final health = await indicator(routes: false).health();
      expect(health.status, Status.unknown);
      expect(telegram.methods, isEmpty);
    });
  });

  group('the modules', () {
    ApplicationContextRunner runner() => const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterTelegramObservationAutoConfiguration,
        )
        .withAutoConfiguration(
          springBootStarterTelegramHealthAutoConfiguration,
        )
        .withBean<BotRouter>(() => BotRouter()..command('/note', (_) {}))
        .withBeanOverride<BotApiTransport>(telegram);

    test('the observations in the handler and the client; the health', () {
      return runner().runAsync((context) async {
        expect(context.startupFailure, isNull);
        final handler = context.getBean<TelegramMessageHandler>();
        expect(
          handler.updateInterceptors.first,
          isA<TelegramUpdateObservation>(),
        );
        expect(
          handler.client.interceptors.single,
          isA<TelegramApiObservation>(),
        );
        expect(
          context.getBeanByName('telegramHealthContributor'),
          isA<TelegramHealthIndicator>(),
        );
      });
    });

    test('management.health.telegram.enabled=false: no health', () {
      return runner()
          .withPropertyValues(['management.health.telegram.enabled=false'])
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(context.containsBean('telegramHealthContributor'), isFalse);
          });
    });
  });
}
