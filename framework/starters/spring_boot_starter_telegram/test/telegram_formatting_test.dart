// Formatting (BOT-8) and the replies it adds (BOT-9): escaping for HTML
// and MarkdownV2, FormattedText's entities in UTF-16 code units (nested,
// sorted), a FormattedText reply with its entities, and a stream of
// replies sent as they come.
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

final class _Bot {}

void main() {
  group('escaping', () {
    test('HTML: &, <, > and "', () {
      expect(
        Html.escape('<b>"Tom" & Jerry</b>'),
        '&lt;b&gt;&quot;Tom&quot; &amp; Jerry&lt;/b&gt;',
      );
    });

    test(r'MarkdownV2: every reserved character; code: ` and \', () {
      expect(
        MarkdownV2.escape('1.5 * (a_b) [x]! #tag'),
        r'1\.5 \* \(a\_b\) \[x\]\! \#tag',
      );
      expect(MarkdownV2.escapeCode(r'a`b\c'), r'a\`b\\c');
    });
  });

  group('FormattedText', () {
    test('offsets and lengths in UTF-16 code units', () {
      final text = FormattedText('👋 ')
        ..bold('Ada')
        ..plain('!');
      expect(text.text, '👋 Ada!');
      final bold = text.entities.single;
      expect((bold.type, bold.offset, bold.length), ('bold', 3, 3));
    });

    test('a formatted piece keeps its formatting; outer first', () {
      final inner = FormattedText()..bold('docs');
      final text = FormattedText('Read ')
        ..link(inner, 'https://example.com')
        ..newLine()
        ..pre('x = 1', language: 'dart');
      expect(text.text, 'Read docs\nx = 1');
      expect(
        [for (final e in text.entities) (e.type, e.offset, e.length)],
        [('text_link', 5, 4), ('bold', 5, 4), ('pre', 10, 5)],
      );
      expect(text.entities.first.url, 'https://example.com');
      expect(text.entities.last.language, 'dart');
    });

    test('an empty piece makes no entity', () {
      expect((FormattedText()..bold('')).entities, isEmpty);
    });
  });

  group('replies', () {
    late FakeTelegram telegram;

    TelegramMessageHandler handlers(IntrospectedMethod<_Bot> method) {
      telegram = FakeTelegram();
      final factory = DefaultListableBeanFactory()
        ..registerBeanDefinition(
          BeanDefinition<_Bot>(
            name: 'bot',
            create: (_) => _Bot(),
            annotations: const [BotController()],
            annotatedMethods: [method],
          ),
        );
      return TelegramMessageHandler(
        beanFactory: factory,
        client: TelegramClient(telegram),
      )..afterPropertiesSet();
    }

    test('a FormattedText: a message with its entities', () async {
      final bot = handlers(
        IntrospectedMethod<_Bot>(
          'note',
          invoke: (_, _) => FormattedText('Saved ')..bold('milk'),
          returnTypeInfo: const ClassType<FormattedText>(),
          annotations: const [CommandMapping('/note')],
        ),
      );
      await bot.handleUpdate(message('/note', command: true));
      expect(telegram.bodies['sendMessage'], {
        'chat_id': 7,
        'text': 'Saved milk',
        'entities': [
          {'type': 'bold', 'offset': 6, 'length': 4},
        ],
      });
    });

    test('a FormattedText to a press: its text as the answer', () async {
      final bot = handlers(
        IntrospectedMethod<_Bot>(
          'done',
          invoke: (_, _) => FormattedText()..italic('Done'),
          returnTypeInfo: const ClassType<FormattedText>(),
          annotations: const [CallbackMapping('done')],
        ),
      );
      await bot.handleUpdate(press('done'));
      expect(telegram.bodies['answerCallbackQuery'], {
        'callback_query_id': 'q1',
        'text': 'Done',
      });
    });

    test('a stream: each reply sent as it comes, in order', () async {
      final bot = handlers(
        IntrospectedMethod<_Bot>(
          'count',
          invoke: (_, _) => Stream.fromIterable(['one', 'two', 'three']),
          returnTypeInfo: const GenericType<Stream<String>>([
            ClassType<String>(),
          ]),
          annotations: const [CommandMapping('/count')],
        ),
      );
      await bot.handleUpdate(message('/count', command: true));
      expect(
        [for (final call in telegram.callsOf('sendMessage')) call['text']],
        ['one', 'two', 'three'],
      );
    });

    test('a stream of what no reply takes stops the start', () {
      expect(
        () => handlers(
          IntrospectedMethod<_Bot>(
            'odd',
            invoke: (_, _) => const Stream<int>.empty(),
            returnTypeInfo: const GenericType<Stream<int>>([
              ClassType<int>(),
            ]),
            annotations: const [CommandMapping('/odd')],
          ),
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains(
              '_Bot.odd: returns Stream<int>, which no return value handler '
              'takes',
            ),
          ),
        ),
      );
    });
  });
}
