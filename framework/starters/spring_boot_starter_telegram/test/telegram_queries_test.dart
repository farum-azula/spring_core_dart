// The routes of BOT-6 beyond messages and presses: a game's button
// (`@CallbackMapping.game`), inline queries and widget queries by their
// text, annotated and as BotRouter functions; and hosting: telegram, which
// stops the start until Telegram Serverless comes (phase 4).
import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

final class _Bot {
  final calls = <String>[];
}

const Map<String, Object?> _ada = {
  'id': 7,
  'is_bot': false,
  'first_name': 'Ada',
};

Update _game(String name) => Update.fromJson({
  'update_id': 3,
  'callback_query': {
    'id': 'q',
    'from': _ada,
    'chat_instance': '1',
    'game_short_name': name,
  },
});

Update _inline(String query) => Update.fromJson({
  'update_id': 4,
  'inline_query': {'id': 'i', 'from': _ada, 'query': query, 'offset': ''},
});

Update _widget(String data) => Update.fromJson({
  'update_id': 5,
  'widget_query': {
    'id': 'w',
    'from': _ada,
    'chat_instance': '1',
    'type': {'type': 'data'},
    'data': data,
  },
});

void main() {
  captureLogs();
  late _Bot bot;

  TelegramMessageHandler handlers({
    List<IntrospectedMethod<_Bot>> methods = const [],
    List<BotRouter> routers = const [],
  }) {
    bot = _Bot();
    final factory = DefaultListableBeanFactory()
      ..registerBeanDefinition(
        BeanDefinition<_Bot>(
          name: 'bot',
          create: (_) => bot,
          annotations: const [BotController()],
          annotatedMethods: methods,
        ),
      );
    return TelegramMessageHandler(
      beanFactory: factory,
      client: TelegramClient(FakeTelegram()),
      routers: routers,
    )..afterPropertiesSet();
  }

  IntrospectedMethod<_Bot> method(
    String name,
    Object mapping, [
    List<IntrospectedParameter> parameters = const [],
  ]) => IntrospectedMethod<_Bot>(
    name,
    invoke: (bot, arguments) {
      bot.calls.add('$name $arguments');
      return null;
    },
    parameters: parameters,
    isVoid: true,
    annotations: [mapping],
  );

  const term = IntrospectedParameter(
    'term',
    type: ClassType<String>(),
    annotations: [DestinationVariable()],
  );

  test("a game's button, by the game's short name", () async {
    final telegram = handlers(
      methods: [
        method('play', const CallbackMapping.game('tetris')),
        method('other', const CallbackMapping('tetris')),
      ],
    );
    expect(await telegram.handleUpdate(_game('tetris')), isTrue);
    expect(await telegram.handleUpdate(_game('chess')), isFalse);
    expect(bot.calls, ['play []']);
  });

  test('inline queries: by the pattern, a variable the rest of the line; '
      'without one, any', () async {
    final telegram = handlers(
      methods: [
        method(
          'find',
          const InlineQueryMapping(query: 'find {term}'),
          const [term],
        ),
        method('any', const InlineQueryMapping()),
      ],
    );
    await telegram.handleUpdate(_inline('find dart books'));
    await telegram.handleUpdate(_inline(''));
    expect(bot.calls, ['find [dart books]', 'any []']);
    expect(telegram.updateKinds, contains(UpdateKind.inlineQuery));
  });

  test("widget queries: by their data's pattern", () async {
    final telegram = handlers(
      methods: [
        method(
          'vote',
          const WidgetQueryMapping(data: 'vote:{term}'),
          const [term],
        ),
      ],
    );
    expect(await telegram.handleUpdate(_widget('vote:yes')), isTrue);
    expect(await telegram.handleUpdate(_widget('other')), isFalse);
    expect(bot.calls, ['vote [yes]']);
  });

  test('the same routes as BotRouter functions', () async {
    final seen = <String>[];
    final telegram = handlers(
      routers: [
        BotRouter()
          ..game('tetris', (_) {
            seen.add('game');
          })
          ..inlineQuery((context) {
            seen.add('inline ${context.variable('term')}');
          }, query: 'find {term}')
          ..widgetQuery((context) {
            seen.add('widget ${context.text}');
          }),
      ],
    );
    await telegram.handleUpdate(_game('tetris'));
    await telegram.handleUpdate(_inline('find cats'));
    await telegram.handleUpdate(_widget('vote:no'));
    expect(seen, ['game', 'inline cats', 'widget vote:no']);
  });

  test('hosting: telegram stops the start until phase 4', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
        .withPropertyValues(['spring.telegram.bot.hosting=telegram'])
        .runAsync((context) async {
          expect(
            '${context.startupFailure}',
            contains(
              'spring.telegram.bot.hosting: telegram (Telegram Serverless) '
              'comes with phase 4',
            ),
          );
        });
  });
}
