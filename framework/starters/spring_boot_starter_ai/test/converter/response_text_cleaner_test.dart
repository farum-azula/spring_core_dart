// The cleaners of a model's answer before a converter reads it: reasoning
// tags, a markdown fence, spaces; the converters' default and their own.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../app/tools_app.dart';
import '../spring_gen/app/tools_app.spring.dart';

void main() {
  group('ThinkingTagCleaner', () {
    final cleaner = ThinkingTagCleaner();

    test("the models' tags, across lines, in any case", () {
      expect(
        cleaner.clean('<think>Hmm,\nlet me see.</think>\n{"a": 1}'),
        '{"a": 1}',
      );
      expect(cleaner.clean('<THINKING>x</THINKING>{"a": 1}'), '{"a": 1}');
      expect(cleaner.clean('<reasoning>x</reasoning> ok'), 'ok');
      expect(cleaner.clean('```thinking\nx\n``` ok'), 'ok');
      expect(cleaner.clean('<!-- thinking: x --> ok'), 'ok');
      expect(
        cleaner.clean('<thinking>a</thinking><think>b</think>both'),
        'both',
      );
    });

    test('a text without tags is returned as it is', () {
      const text = '{"title": "Dune"}';
      expect(identical(cleaner.clean(text), text), isTrue);
      expect(cleaner.clean(''), '');
    });

    test('patterns of its own, with the defaults or alone', () {
      final plan = ThinkingTagCleaner.pattern(r'(?s)<plan>.*?</plan>\s*');
      expect(plan.isDotAll, isTrue);
      expect(plan.isCaseSensitive, isFalse);
      final both = ThinkingTagCleaner(patterns: [plan]);
      expect(both.clean('<plan>\n1</plan><think>2</think>x'), 'x');
      final only = ThinkingTagCleaner(
        patterns: [plan],
        useDefaultPatterns: false,
      );
      expect(
        only.clean('<PLAN>1</PLAN><think>2</think>x'),
        '<think>2</think>x',
      );
      expect(
        () => ThinkingTagCleaner(useDefaultPatterns: false),
        throwsArgumentError,
      );
      expect(
        const ThinkingTagCleaner.defaults().patterns,
        ThinkingTagCleaner.defaultPatterns,
      );
    });
  });

  test("MarkdownCodeBlockCleaner: Spring AI's fences", () {
    const cleaner = MarkdownCodeBlockCleaner();
    expect(cleaner.clean('```json\n{"a": 1}\n```'), '{"a": 1}');
    expect(cleaner.clean('  ```\n[1, 2]\n```  '), '[1, 2]');
    expect(cleaner.clean('```{"a": 1}```'), '{"a": 1}');
    expect(cleaner.clean('``````'), '``````', reason: 'nothing inside');
    expect(cleaner.clean('{"a": 1}'), '{"a": 1}');
    expect(cleaner.clean(''), '');
  });

  test('WhitespaceCleaner and CompositeResponseTextCleaner', () {
    expect(const WhitespaceCleaner().clean('\n x \t'), 'x');
    const composite = CompositeResponseTextCleaner([
      MarkdownCodeBlockCleaner(),
      _Upper(),
    ]);
    expect(composite.clean('```\nab\n```'), 'AB');
    expect(const CompositeResponseTextCleaner().clean(' x '), ' x ');
  });

  test("the converters' default: spaces, tags, a fence, spaces", () {
    const answer = '  <think>A list.</think>\n```json\n{"k": [1]}\n```\n';
    expect(BeanOutputConverter.defaultTextCleaner.clean(answer), '{"k": [1]}');
    expect(const MapOutputConverter().convert(answer), {
      'k': [1],
    });
    expect(
      const ListOutputConverter().convert('<think>x</think> a, b ,c'),
      ['a', 'b', 'c'],
    );
    expect(
      const MapOutputConverter(
        textCleaner: CompositeResponseTextCleaner([_StripPrefix()]),
      ).convert('JSON: {"a": 1}'),
      {'a': 1},
    );
  });

  test("entity<T>(): a reasoning model's answer read, and checked", () async {
    final model = MockChatModel()
      ..respond('<think>Sand, so Dune.</think>\n{"isbn": "1"}')
      ..respond(
        '<think>The title too.</think>\n```json\n'
        '{"isbn": "1", "title": "Dune"}\n```',
      );
    await const ApplicationContextRunner()
        .withUserConfiguration($application)
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withBean<ChatModel>(() => model)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final book = await context
              .getBean<ChatClientBuilder>()
              .build()
              .prompt('A book about sand')
              .call()
              .entity<Book>(validateSchema: true);
          expect(book.title, 'Dune');
          expect(model.prompts, hasLength(2));
          expect(
            model.prompts.last.userMessage!.text,
            contains('Output JSON validation failed because of:'),
          );
        });
  });

  test(
    "entityWith: the converter's own cleaner checks the answer too",
    () async {
      final model = MockChatModel()
        ..respond('BOOK {"isbn": "1", "title": "Dune"}');
      await const ApplicationContextRunner()
          .withUserConfiguration($application)
          .withAutoConfiguration(springBootAutoConfiguration)
          .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
          .withAutoConfiguration(springBootStarterAiAutoConfiguration)
          .withBean<ChatModel>(() => model)
          .runAsync((context) async {
            final book = await context
                .getBean<ChatClientBuilder>()
                .build()
                .prompt('A book')
                .call()
                .entityWith(
                  BeanOutputConverter<Book>(
                    context.getBean<ObjectMapper>(),
                    textCleaner: const _StripPrefix(),
                  ),
                  validateSchema: true,
                );
            expect(book.title, 'Dune');
            expect(model.prompts, hasLength(1));
          });
    },
  );
}

final class _Upper implements ResponseTextCleaner {
  const _Upper();

  @override
  String clean(String text) => text.toUpperCase();
}

final class _StripPrefix implements ResponseTextCleaner {
  const _StripPrefix();

  @override
  String clean(String text) => text.substring(text.indexOf('{'));
}
