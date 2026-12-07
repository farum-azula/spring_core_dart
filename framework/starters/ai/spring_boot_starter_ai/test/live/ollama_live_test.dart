// Ollama for real: a local server (`ollama serve`) with qwen3:1.7b and
// nomic-embed-text pulled. Skipped unless OLLAMA_LIVE is set:
//
//   OLLAMA_LIVE=1 dart test test/live/ollama_live_test.dart
//
// A call, a stream, the tool loop, entity<T>() (the instructions, the
// checked schema and Ollama's own `format`), embeddings, retrieval and a
// session's memory, through the ChatClient as an application uses it.
@Tags(['live'])
library;

import 'dart:async';
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../app/tools_app.dart';
import '../spring_gen/app/tools_app.spring.dart';

final _live = Platform.environment['OLLAMA_LIVE'] != null;

// The test application's introspected classes (Book), none of its beans:
// its build has every provider's module.
final _classes = BeanModule(
  'classes',
  const [],
  introspections: $application.introspections,
  typeTests: $application.typeTests,
  typeDepths: $application.typeDepths,
);

ApplicationContextRunner _ollama([List<String> properties = const []]) =>
    const ApplicationContextRunner()
        .withUserConfiguration(_classes)
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiOllamaAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOllamaEmbeddingAutoConfiguration,
        )
        .withAutoConfiguration(springBootStarterAiSessionAutoConfiguration)
        .withPropertyValues([
          'spring.ai.model.chat=ollama',
          'spring.ai.model.embedding=ollama',
          'spring.ai.ollama.chat.model=qwen3:1.7b',
          // A small model answers in seconds without thinking first.
          'spring.ai.ollama.chat.think=false',
          'spring.ai.ollama.chat.temperature=0',
          'spring.ai.ollama.embedding.model=nomic-embed-text',
          'spring.ai.session.enabled=true',
          ...properties,
        ])
        // The sessions' store, as an application declares it (Spring AI
        // makes none by itself either).
        .withBean<SessionRepository>(InMemorySessionRepository.new);

Future<void> _withChat(
  Future<void> Function(ChatClient chat, AssertableApplicationContext context)
  body,
) => _ollama().runAsync((context) async {
  expect(context.startupFailure, isNull);
  await body(context.getBean<ChatClientBuilder>().build(), context);
});

void main() {
  const timeout = Timeout(Duration(minutes: 3));

  test(
    'a call: the answer and its usage',
    () => _withChat((chat, _) async {
      final response = await chat
          .prompt('Reply with the single word: pong')
          .call()
          .chatResponse();
      expect(response!.text.toLowerCase(), contains('pong'));
      expect(response.metadata.usage.promptTokens, greaterThan(0));
      expect(response.metadata.model, startsWith('qwen3'));
    }),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'a stream: the answer in pieces',
    () => _withChat((chat, _) async {
      final pieces = await chat
          .prompt('Count from 1 to 5, separated by commas.')
          .stream()
          .content()
          .toList();
      expect(pieces.length, greaterThan(1));
      expect(pieces.join(), contains('3'));
    }),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'the tool loop: the model calls the tool, its result in the answer',
    () => _withChat((chat, _) async {
      final calls = <String>[];
      final weather = FunctionToolCallback<Map<String, Object?>, String>(
        name: 'currentWeather',
        description: 'The current weather of a city',
        inputSchema: const {
          'type': 'object',
          'properties': {
            'city': {'type': 'string', 'description': 'The city'},
          },
          'required': ['city'],
        },
        function: (input, _) {
          calls.add('${input['city']}');
          return 'Sunny, 21 degrees Celsius';
        },
      );
      final answer = await chat
          .prompt('What is the weather in Paris now?')
          .tools([weather])
          .call()
          .content();
      expect(calls, isNotEmpty);
      expect(calls.first.toLowerCase(), contains('paris'));
      expect(answer, contains('21'));
    }),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'entity<T>(): from the format instructions, checked against the '
    "schema, and with Ollama's own format",
    () => _withChat((chat, _) async {
      final book = await chat
          .prompt('The novel Dune by Frank Herbert: its ISBN and title.')
          .call()
          .entity<Book>(validateSchema: true);
      expect(book.title.toLowerCase(), contains('dune'));
      final native = await chat
          .prompt('The novel Emma by Jane Austen: its ISBN and title.')
          .call()
          .entity<Book>(useProviderStructuredOutput: true);
      expect(native.title.toLowerCase(), contains('emma'));
    }),
    skip: !_live,
    timeout: timeout,
  );

  test(
    'embeddings and retrieval: the closest document answers the question',
    () => _withChat((chat, context) async {
      final embeddings = context.getBean<EmbeddingModel>();
      final vector = await embeddings.embed('Dune');
      expect(vector.length, 768);
      final store = SimpleVectorStore(embeddings);
      await store.add([
        Document('The library opens at 9 and closes at 18.', id: 'hours'),
        Document('Books are lent for three weeks.', id: 'loans'),
        Document('The café is on the second floor.', id: 'cafe'),
      ]);
      final found = await store.similaritySearch(
        const SearchRequest(query: 'How long can I keep a book?', topK: 1),
      );
      expect(found.single.id, 'loans');
      final answer = await chat
          .prompt('How long can I keep a book? Answer briefly.')
          .advisors([QuestionAnswerAdvisor(store)])
          .call()
          .content();
      expect(answer!.toLowerCase(), contains('three'));
    }),
    skip: !_live,
    timeout: timeout,
  );

  test(
    "a session's memory: the next turn knows the first",
    () => _withChat((chat, context) async {
      final sessions = context.getBean<SessionService>();
      await sessions.create(CreateSessionRequest(id: 'live-1'));
      final remembering = chat.mutate().defaultAdvisors([
        SessionMemoryAdvisor(sessions),
      ]).build();
      const params = {SessionMemoryAdvisor.sessionIdContextKey: 'live-1'};
      await remembering
          .prompt('My name is Ann. Just say hello.')
          .advisors([], params: params)
          .call()
          .content();
      final answer = await remembering
          .prompt('What is my name? Reply with the name only.')
          .advisors([], params: params)
          .call()
          .content();
      expect(answer, contains('Ann'));
    }),
    skip: !_live,
    timeout: timeout,
  );
}
