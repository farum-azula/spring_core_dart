// entity<T>() of a ChatClient: the schema of an @Introspected class told to
// the model and its JSON read back with the application's ObjectMapper; a
// list; the answer checked against the schema and asked again; the
// provider's own structured output; filtered answers; the map and list
// converters.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../app/tools_app.dart';
import '../spring_gen/app/tools_app.spring.dart';

Future<void> _withChat(
  MockChatModel model,
  Future<void> Function(ChatClient chat) body,
) => const ApplicationContextRunner()
    .withUserConfiguration($application)
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withBean<ChatModel>(() => model)
    .runAsync((context) async {
      expect(context.startupFailure, isNull);
      await body(context.getBean<ChatClientBuilder>().build());
    });

void main() {
  test('a class: its schema in the prompt, its JSON read back', () async {
    final model = MockChatModel()
      ..respond('```json\n{"isbn": "978-0", "title": "Dune"}\n```');
    await _withChat(model, (chat) async {
      final book = await chat.prompt('A book about sand').call().entity<Book>();
      expect(book.title, 'Dune');
      final user = model.lastPrompt.userMessage!.text;
      expect(user, startsWith('A book about sand\n'));
      expect(user, contains('Your response should be in JSON format.'));
      expect(user, contains('"isbn"'));
    });
  });

  test('a list of a class, through its type', () async {
    final model = MockChatModel()
      ..respond(
        '[{"isbn": "1", "title": "Dune"}, {"isbn": "2", "title": "Emma"}]',
      );
    await _withChat(model, (chat) async {
      final books = await chat
          .prompt('Two books')
          .call()
          .entity<List<Book>>(type: const ListType(ClassType<Book>()));
      expect(books.map((b) => b.title), ['Dune', 'Emma']);
    });
  });

  test('validateSchema: a wrong answer goes back with what is wrong', () async {
    final model = MockChatModel()
      ..respond('{"isbn": "1"}')
      ..respond('{"isbn": "1", "title": "Dune"}');
    await _withChat(model, (chat) async {
      final book = await chat
          .prompt('A book')
          .call()
          .entity<Book>(validateSchema: true);
      expect(book.title, 'Dune');
      expect(model.prompts, hasLength(2));
      final retry = model.prompts.last.messages;
      expect(retry.whereType<AssistantMessage>(), isEmpty);
      expect(
        retry.last.text,
        allOf(
          startsWith('A book\n'),
          contains('Output JSON validation failed because of: '),
          contains('title'),
        ),
      );
    });
  });

  test('validateSchema as Spring AI: 1 + 3 attempts, the error on the '
      'first request each time, the usage of all; no stream', () async {
    final model = MockChatModel();
    for (var i = 0; i < 3; i++) {
      model.respond('{"isbn": "1"}', usage: const Usage(promptTokens: 1));
    }
    model.respond(
      '{"isbn": "1", "title": "Dune"}',
      usage: const Usage(promptTokens: 1),
    );
    await _withChat(model, (chat) async {
      final response = await chat
          .prompt('A book')
          .call()
          .responseEntity<Book>(validateSchema: true);
      expect(response.entity!.title, 'Dune');
      expect(model.prompts, hasLength(4));
      expect(
        'Output JSON validation failed'.allMatches(
          model.prompts.last.messages.last.text,
        ),
        hasLength(1),
      );
      expect(response.response!.metadata.usage.promptTokens, 4);
    });
    expect(
      StructuredOutputValidationAdvisor.defaultOrder,
      greaterThan(ToolCallingAdvisor.defaultOrder),
    );
    expect(
      () => StructuredOutputValidationAdvisor(const {}, order: 0x7fffffff),
      throwsArgumentError,
    );
    await expectLater(
      StructuredOutputValidationAdvisor(const {}).adviseStream(
        ChatClientRequest(Prompt.text('x')),
        DefaultStreamAdvisorChain(const []),
      ),
      emitsError(isA<UnsupportedError>()),
    );
  });

  test('the format instructions reach only the model: an advisor sees the '
      "user's own text; the provider's schema through the context", () async {
    final model = MockChatModel()..respond('{"isbn": "1", "title": "Dune"}');
    final seen = <String>[];
    await _withChat(model, (chat) async {
      await chat.prompt('A book').advisors([_Peek(seen)]).call().entity<Book>();
      expect(seen, ['A book']);
      expect(
        model.lastPrompt.userMessage!.text,
        contains('Your response should be in JSON format.'),
      );
    });
  });

  test('a refusal: entity throws, responseEntity has no value', () async {
    final model = MockChatModel()
      ..respond('{"isbn": "1", "title": "Dune"}')
      ..respond('{"isbn": "1", "title": "Dune"}');
    await _withChat(model, (chat) async {
      final guarded = chat.mutate().defaultAdvisors([
        const SafeGuardAdvisor(['Dune']),
      ]).build();
      final entity = await guarded
          .prompt('Dune please')
          .call()
          .responseEntity<Book>();
      expect(entity.entity, isNull);
      expect(GuardrailRefusal.isRefusal(entity.response), isTrue);
      await expectLater(
        guarded.prompt('Dune please').call().entity<Book>(),
        throwsA(isA<GuardrailRefusalException>()),
      );
    });
  });

  test("the provider's structured output: the schema in the options", () async {
    final model = MockChatModel(
      defaultOptions: const AnthropicChatOptions(model: 'claude-sonnet-5-5'),
    )..respond('{"isbn": "1", "title": "Dune"}');
    await _withChat(model, (chat) async {
      final book = await chat
          .prompt('A book')
          .call()
          .entity<Book>(useProviderStructuredOutput: true);
      expect(book.isbn, '1');
      final options = model.lastPrompt.options! as AnthropicChatOptions;
      expect(options.outputSchema!['type'], 'object');
      expect(model.lastPrompt.userMessage!.text, 'A book');
    });
  });

  test('a filtered answer that is no value fails clearly', () async {
    final model = MockChatModel()
      ..respond('', category: FinishReasonCategory.filtered);
    await _withChat(model, (chat) async {
      await expectLater(
        chat.prompt('x').call().entity<Book>(),
        throwsA(isA<ContentFilteredException>()),
      );
    });
  });

  test('the map and list converters', () async {
    final model = MockChatModel()
      ..respond('{"a": 1}')
      ..respond('dune, emma ,  ');
    await _withChat(model, (chat) async {
      expect(
        await chat.prompt('x').call().entityWith(const MapOutputConverter()),
        {'a': 1},
      );
      expect(
        await chat.prompt('y').call().entityWith(const ListOutputConverter()),
        [
          'dune',
          'emma',
        ],
      );
    });
  });
}

// Records the user text each request has when it passes.
final class _Peek implements CallAdvisor {
  _Peek(this.seen);

  final List<String> seen;

  @override
  String get name => 'peek';

  @override
  int get order => 0;

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) {
    seen.add(request.prompt.userMessage?.text ?? '');
    return chain.nextCall(request);
  }
}
