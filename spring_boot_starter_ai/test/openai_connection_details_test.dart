// The application's OpenAiConnectionDetails bean: its base URL and key
// before spring.ai.openai.base-url and api-key, for every OpenAI model
// (the chat model and the embedding model here); a model's own base-url
// and api-key still win; a key it leaves out is the environment's, sent
// only to OpenAI's own host; a blank one sends none.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const Map<String, Object?> _completion = {
  'id': 'chatcmpl-1',
  'object': 'chat.completion',
  'model': 'gpt-6.1-terra',
  'choices': [
    {
      'index': 0,
      'message': {'role': 'assistant', 'content': 'Dune'},
      'finish_reason': 'stop',
    },
  ],
  'usage': {'prompt_tokens': 3, 'completion_tokens': 1, 'total_tokens': 4},
};

const Map<String, Object?> _embeddings = {
  'object': 'list',
  'data': [
    {
      'object': 'embedding',
      'embedding': [0.5],
      'index': 0,
    },
  ],
  'model': 'text-embedding-3-small',
  'usage': {'prompt_tokens': 1, 'total_tokens': 1},
};

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
  Map<String, String> environment = const {},
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiOpenAiAutoConfiguration)
    .withAutoConfiguration(
      springBootStarterAiOpenAiCompletionsAutoConfiguration,
    )
    .withAutoConfiguration(springBootStarterAiOpenAiEmbeddingAutoConfiguration)
    .withPropertyValues([
      'spring.ai.openai.chat.model=gpt-6.1-terra',
      'spring.ai.openai.embedding.model=text-embedding-3-small',
      ...properties,
    ])
    .withSystemEnvironment(environment)
    .withBean<HttpTransport>(() => server);

void main() {
  test('the bean before spring.ai.openai.base-url and api-key, for the chat '
      'and the embedding model', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://gateway.example/openai/v1/chat/completions',
      ).respond(200, json: _completion)
      ..when(
        HttpMethod.post,
        'https://gateway.example/openai/v1/embeddings',
      ).respond(200, json: _embeddings);
    await _runner(server, [
          'spring.ai.openai.base-url=https://properties.example/v1',
          'spring.ai.openai.api-key=sk-properties',
        ])
        .withBean<OpenAiConnectionDetails>(
          () => const OpenAiConnectionDetails.of(
            baseUrl: 'https://gateway.example/openai/v1',
            apiKey: 'sk-details',
          ),
        )
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          await context.getBean<ChatModel>().call(Prompt.text('A book'));
          expect(
            '${server.lastRequest.url}',
            'https://gateway.example/openai/v1/chat/completions',
          );
          expect(
            server.lastRequest.headers['authorization'],
            'Bearer sk-details',
          );
          await context.getBean<EmbeddingModel>().embed('Dune');
          expect(
            '${server.lastRequest.url}',
            'https://gateway.example/openai/v1/embeddings',
          );
          expect(
            server.lastRequest.headers['authorization'],
            'Bearer sk-details',
          );
        });
  });

  test("a model's own base-url and api-key over the bean", () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://chat.example/v1/chat/completions',
      ).respond(200, json: _completion);
    await _runner(server, [
          'spring.ai.openai.chat.base-url=https://chat.example/v1',
          'spring.ai.openai.chat.api-key=sk-chat',
        ])
        .withBean<OpenAiConnectionDetails>(
          () => const OpenAiConnectionDetails.of(
            baseUrl: 'https://gateway.example/openai/v1',
            apiKey: 'sk-details',
          ),
        )
        .runAsync((context) async {
          await context.getBean<ChatModel>().call(Prompt.text('A book'));
          expect(
            '${server.lastRequest.url}',
            'https://chat.example/v1/chat/completions',
          );
          expect(server.lastRequest.headers['authorization'], 'Bearer sk-chat');
        });
  });

  test("a key the bean leaves out is the environment's, for OpenAI's own "
      'host only; a blank one sends none', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://api.openai.com/v1/chat/completions',
      ).respond(200, json: _completion)
      ..when(
        HttpMethod.post,
        'https://gateway.example/v1/chat/completions',
      ).respond(200, json: _completion);
    const environment = {'OPENAI_API_KEY': 'sk-env'};
    await _runner(server, const [], environment)
        .withBean<OpenAiConnectionDetails>(
          () => const OpenAiConnectionDetails.of(),
        )
        .runAsync((context) async {
          await context.getBean<ChatModel>().call(Prompt.text('A book'));
          expect(
            '${server.lastRequest.url}',
            'https://api.openai.com/v1/chat/completions',
          );
          expect(server.lastRequest.headers['authorization'], 'Bearer sk-env');
        });
    await _runner(server, const [], environment)
        .withBean<OpenAiConnectionDetails>(
          () => const OpenAiConnectionDetails.of(
            baseUrl: 'https://gateway.example/v1',
          ),
        )
        .runAsync((context) async {
          await context.getBean<ChatModel>().call(Prompt.text('A book'));
          expect(server.lastRequest.headers['authorization'], isNull);
        });
    await _runner(server, const [], environment)
        .withBean<OpenAiConnectionDetails>(
          () => const OpenAiConnectionDetails.of(apiKey: ''),
        )
        .runAsync((context) async {
          await context.getBean<ChatModel>().call(Prompt.text('A book'));
          expect(server.lastRequest.headers['authorization'], isNull);
        });
  });

  test('the key is not in its text', () {
    const details = OpenAiConnectionDetails.of(
      baseUrl: 'https://a.example',
      apiKey: 'sk-secret',
    );
    expect('$details', isNot(contains('sk-secret')));
  });
}
