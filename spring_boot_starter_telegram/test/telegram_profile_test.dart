// Languages and the bot's profile and settings (BOT-17, BOT-18):
// BotMessages in the language of the update's sender, the profile's texts
// (message keys per language) set where they differ from Telegram's, the
// start stopped by a text too long or a missing message, setMySettings
// only when a setting is set, and the module bound to its properties.
import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

Update _start({String? language}) => Update.fromJson({
  'update_id': 1,
  'message': {
    'message_id': 5,
    'date': 0,
    'chat': {'id': 7, 'type': 'private'},
    'from': {
      'id': 7,
      'is_bot': false,
      'first_name': 'Ada',
      'language_code': ?language,
    },
    'text': '/start',
    'entities': [
      {'type': 'bot_command', 'offset': 0, 'length': 6},
    ],
  },
});

StaticMessageSource _messages() => StaticMessageSource()
  ..addMessages({
    'greeting': 'Hello, {0}',
    'bot.description': 'Keeps your notes',
    'bot.about': 'Notes',
  }, '')
  ..addMessages({
    'greeting': '[de] Hello, {0}',
    'bot.description': '[de] Keeps your notes',
  }, 'de')
  ..addMessages({'greeting': '[pt] Hello, {0}'}, 'pt');

void main() {
  final logs = captureLogs();
  late FakeTelegram telegram;

  TelegramMessageHandler handlers(BotMessages messages) {
    telegram = FakeTelegram();
    return TelegramMessageHandler(
      beanFactory: DefaultListableBeanFactory(),
      client: TelegramClient(telegram),
      routers: [
        BotRouter()..command(
          '/start',
          (context) =>
              messages.get('greeting', args: [context.from?.firstName]),
        ),
      ],
    )..afterPropertiesSet();
  }

  group('BotMessages', () {
    test("in the sender's language, falling back as the source does", () async {
      final bot = handlers(BotMessages(_messages()));
      await bot.handleUpdate(_start(language: 'de'));
      await bot.handleUpdate(_start(language: 'pt-br'));
      await bot.handleUpdate(_start(language: 'fr'));
      await bot.handleUpdate(_start());
      expect(
        [for (final call in telegram.callsOf('sendMessage')) call['text']],
        ['[de] Hello, Ada', '[pt] Hello, Ada', 'Hello, Ada', 'Hello, Ada'],
      );
    });

    test('outside an update: the default language, or the one given', () {
      final messages = BotMessages(_messages());
      expect(messages.get('greeting', args: ['Ada']), 'Hello, Ada');
      expect(
        messages.get('greeting', args: ['Ada'], language: 'de'),
        '[de] Hello, Ada',
      );
      expect(messages.get('missing', defaultMessage: 'Hi'), 'Hi');
      expect(messages.text('{bot.about}'), 'Notes');
      expect(messages.text('Notes'), 'Notes');
      expect(messages.text('{}'), '{}');
    });

    test('without a message source: the default message, or a failure', () {
      const messages = BotMessages();
      expect(messages.get('greeting', defaultMessage: 'Hi'), 'Hi');
      expect(
        () => messages.get('greeting'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('No message source for the message greeting'),
          ),
        ),
      );
    });
  });

  group('the profile', () {
    BotSettingsRegistrar registrar(
      TelegramBotProperties properties, {
      MessageSource? messages,
    }) => BotSettingsRegistrar(
      handlers(BotMessages(messages ?? _messages())),
      properties,
      BotMessages(messages ?? _messages()),
    )..afterPropertiesSet();

    TelegramBotProperties properties({
      String? name,
      String? description,
      String? shortDescription,
      List<String> languages = const [],
    }) => TelegramBotProperties()
      ..languages = languages
      ..profile.name = name
      ..profile.description = description
      ..profile.shortDescription = shortDescription;

    test('set where it differs; a key per language, a text once', () async {
      final settings = registrar(
        properties(
          name: 'Notes',
          description: '{bot.description}',
          languages: ['de'],
        ),
      );
      telegram.profile['name'] = 'Old name';
      await settings.run(ApplicationArguments(const []));
      expect(telegram.profile, {
        'name': 'Notes',
        'description': 'Keeps your notes',
        'description (de)': '[de] Keeps your notes',
      });
      expect(telegram.methods, [
        'getMyName',
        'setMyName',
        'getMyDescription',
        'setMyDescription',
        'getMyDescription',
        'setMyDescription',
      ]);

      telegram.methods.clear();
      await settings.run(ApplicationArguments(const []));
      expect(telegram.methods, [
        'getMyName',
        'getMyDescription',
        'getMyDescription',
      ]);
    });

    // fr falls back to the default messages: only the key with none at
    // all is missing there.
    test('a text too long or a missing message stops the start', () {
      expect(
        () => registrar(
          properties(
            name: 'N' * 65,
            shortDescription: '{bot.short}',
            description: '{bot.description}',
            languages: ['de', 'fr'],
          ),
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            '''
Invalid bot profile:
  - spring.telegram.bot.profile.name has 65 characters (at most 64)
  - spring.telegram.bot.profile.short-description: no message {bot.short}
  - spring.telegram.bot.profile.short-description in de: no message {bot.short}
  - spring.telegram.bot.profile.short-description in fr: no message {bot.short}''',
          ),
        ),
      );
    });

    test('Telegram out of reach: a warning, the start goes on', () async {
      final settings = registrar(properties(name: 'Notes'));
      telegram.failing = true;
      await settings.run(ApplicationArguments(const []));
      expect(
        logs.messages.single,
        startsWith("The bot's profile is not set: "),
      );
    });

    test('a bot without routes sets nothing', () async {
      telegram = FakeTelegram();
      final settings = BotSettingsRegistrar(
        TelegramMessageHandler(
          beanFactory: DefaultListableBeanFactory(),
          client: TelegramClient(telegram),
        )..afterPropertiesSet(),
        properties(name: 'Notes')..settings.canJoinGroups = false,
        BotMessages(_messages()),
      )..afterPropertiesSet();
      await settings.run(ApplicationArguments(const []));
      expect(telegram.methods, isEmpty);
    });
  });

  group('the settings', () {
    test('setMySettings with those set, only when one is', () async {
      final unset = BotSettingsRegistrar(
        handlers(BotMessages(_messages())),
        TelegramBotProperties(),
        BotMessages(_messages()),
      );
      await unset.run(ApplicationArguments(const []));
      expect(telegram.methods, isEmpty);

      final set = BotSettingsRegistrar(
        handlers(BotMessages(_messages())),
        TelegramBotProperties()
          ..settings.canJoinGroups = false
          ..settings.supportsInlineQueries = true
          ..settings.inlineQueryPlaceholder = 'Search notes',
        BotMessages(_messages()),
      );
      await set.run(ApplicationArguments(const []));
      expect(telegram.callsOf('setMySettings'), [
        {
          'supports_inline_queries': true,
          'inline_query_placeholder': 'Search notes',
          'can_join_groups': false,
        },
      ]);
    });
  });

  test('the module: bound to the profile and settings', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springSecurityCoreAutoConfiguration)
        .withAutoConfiguration(springBootStarterTelegramAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterTelegramSettingsAutoConfiguration,
        )
        .withPropertyValues([
          'spring.telegram.bot.token=123456:AAHdqTcvCH1vGWJxfSeofSAs0K5PALDsaw',
          'spring.telegram.bot.profile.name=Notes',
          'spring.telegram.bot.settings.can-join-groups=false',
          'spring.telegram.bot.settings.callback-query-mode=silent',
        ])
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final registrar = context.getBean<BotSettingsRegistrar>();
          expect(registrar.properties.profile.name, 'Notes');
          expect(registrar.properties.settings.canJoinGroups, isFalse);
          expect(registrar.properties.settings.callbackQueryMode, 'silent');
          expect(registrar.properties.settings.isSet, isTrue);
          expect(
            registrar.handler,
            same(context.getBean<TelegramMessageHandler>()),
          );
          expect(context.getBean<BotMessages>().messages, isNotNull);
        });
  });
}
