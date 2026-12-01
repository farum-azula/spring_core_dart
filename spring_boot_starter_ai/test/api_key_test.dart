// A provider's key from an ApiKey bean, asked for on each request (a call
// and a stream), instead of its property; none sent when it gives none;
// the property's key without a bean; the same bean for every model of a
// provider (OpenAI's chat and embeddings).
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _anthropic = 'https://api.anthropic.com/v1/messages';

const Map<String, Object?> _message = {
  'id': 'msg_1',
  'type': 'message',
  'role': 'assistant',
  'model': 'claude-sonnet-5-5',
  'content': [
    {'type': 'text', 'text': 'Dune.'},
  ],
  'stop_reason': 'end_turn',
  'usage': {'input_tokens': 3, 'output_tokens': 1},
};

ApplicationContextRunner _anthropicRunner(MockHttpTransport server) =>
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAnthropicAutoConfiguration)
        .withPropertyValues([
          'spring.ai.anthropic.api-key=sk-properties',
          'spring.ai.anthropic.chat.model=claude-sonnet-5-5',
        ])
        .withBean<HttpTransport>(() => server);

void main() {
  test('the anthropicApiKey bean: asked for on each request, a call and a '
      'stream, its key over the property', () async {
    var current = 'sk-first';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _anthropic).respond(200, json: _message)
      ..when(HttpMethod.post, _anthropic).respondEvents([
        const ServerSentEvent<Object?>({
          'type': 'message_start',
          'message': {
            'id': 'msg_s',
            'model': 'claude-sonnet-5-5',
            'content': <Object?>[],
            'usage': {'input_tokens': 1, 'output_tokens': 1},
          },
        }, event: 'message_start'),
        const ServerSentEvent<Object?>({'type': 'message_stop'}),
      ]);
    await _anthropicRunner(server)
        .withBean<ApiKey>(
          () => ApiKey.of(() async => current),
          name: 'anthropicApiKey',
        )
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final model = context.getBean<ChatModel>();
          await model.call(Prompt.text('A book'));
          expect(server.lastRequest.headers['x-api-key'], 'sk-first');
          current = 'sk-second';
          await model.stream(Prompt.text('A book')).toList();
          expect(server.lastRequest.headers['x-api-key'], 'sk-second');
          expect(server.lastRequest.headers['authorization'], isNull);
        });
  });

  test('a key the bean does not give is not sent; without a bean, the '
      "property's", () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _anthropic).respond(200, json: _message);
    await _anthropicRunner(server)
        .withBean<ApiKey>(() => const NoopApiKey(), name: 'anthropicApiKey')
        .runAsync((context) async {
          await context.getBean<ChatModel>().call(Prompt.text('x'));
          expect(server.lastRequest.headers['x-api-key'], isNull);
          expect(server.lastRequest.headers['authorization'], isNull);
        });
    await _anthropicRunner(server).runAsync((context) async {
      await context.getBean<ChatModel>().call(Prompt.text('x'));
      expect(server.lastRequest.headers['x-api-key'], 'sk-properties');
      expect(server.lastRequest.headers['authorization'], isNull);
    });
  });

  test("the openAiApiKey bean: every OpenAI model's key", () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, 'https://api.openai.com/v1/embeddings').respond(
        200,
        json: {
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
        },
      );
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOpenAiEmbeddingAutoConfiguration,
        )
        .withPropertyValues([
          'spring.ai.openai.api-key=sk-properties',
          'spring.ai.openai.embedding.model=text-embedding-3-small',
        ])
        .withBean<HttpTransport>(() => server)
        .withBean<ApiKey>(
          () => const SimpleApiKey('sk-bean'),
          name: 'openAiApiKey',
        )
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          await context.getBean<EmbeddingModel>().embed('Dune');
          expect(server.lastRequest.headers['authorization'], 'Bearer sk-bean');
        });
  });

  test('without a key property, the environment variables to their '
      "provider's own host: ANTHROPIC_API_KEY in x-api-key, else "
      'ANTHROPIC_AUTH_TOKEN as a Bearer token with the OAuth beta; '
      'OPENAI_API_KEY', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _anthropic).respond(200, json: _message)
      ..when(
        HttpMethod.post,
        'https://api.openai.com/v1/embeddings',
      ).respond(200, json: _embeddings);
    await _anthropicFromEnvironment(server, {
      'ANTHROPIC_API_KEY': 'sk-ant-env',
      'ANTHROPIC_AUTH_TOKEN': 'sk-token',
    }).runAsync((context) async {
      expect(context.startupFailure, isNull);
      await context.getBean<ChatModel>().call(Prompt.text('x'));
      expect(server.lastRequest.url.toString(), _anthropic);
      expect(server.lastRequest.headers['x-api-key'], 'sk-ant-env');
      expect(server.lastRequest.headers['authorization'], isNull);
      expect(server.lastRequest.headers['anthropic-beta'], isNull);
    });
    await _anthropicFromEnvironment(server, {
      'ANTHROPIC_AUTH_TOKEN': 'sk-token',
    }).runAsync((context) async {
      expect(context.startupFailure, isNull);
      await context.getBean<ChatModel>().call(Prompt.text('x'));
      expect(server.lastRequest.headers['authorization'], 'Bearer sk-token');
      expect(server.lastRequest.headers['anthropic-beta'], 'oauth-2025-04-20');
      expect(server.lastRequest.headers['x-api-key'], isNull);
    });
    // A request with betas of its own keeps them, the OAuth one added.
    await _anthropicFromEnvironment(
      server,
      {'ANTHROPIC_AUTH_TOKEN': 'sk-token'},
      ['spring.ai.anthropic.chat.http-headers.anthropic-beta=files-api'],
    ).runAsync((context) async {
      await context.getBean<ChatModel>().call(Prompt.text('x'));
      expect(
        server.lastRequest.headers['anthropic-beta'],
        'files-api,oauth-2025-04-20',
      );
    });
    await _openAiEmbeddingFromEnvironment(server, const [], {
      'OPENAI_API_KEY': 'sk-env',
    }).runAsync((context) async {
      await context.getBean<EmbeddingModel>().embed('Dune');
      expect(server.lastRequest.headers['authorization'], 'Bearer sk-env');
    });
  });

  test("an environment variable's key never goes to another host: a "
      'key for a base URL of your own is set by hand', () async {
    const proxy = 'https://proxy.test/v1/messages';
    const groq = 'https://api.groq.test/openai/v1/embeddings';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, proxy).respond(200, json: _message)
      ..when(HttpMethod.post, groq).respond(200, json: _embeddings);
    final environment = {
      'ANTHROPIC_API_KEY': 'sk-ant-env',
      'ANTHROPIC_AUTH_TOKEN': 'sk-token',
      'ANTHROPIC_BASE_URL': 'https://proxy.test',
      'OPENAI_API_KEY': 'sk-env',
    };
    await _anthropicFromEnvironment(
      server,
      environment,
    ).runAsync((context) async {
      expect(context.startupFailure, isNull);
      await context.getBean<ChatModel>().call(Prompt.text('x'));
      expect(server.lastRequest.url.toString(), proxy);
      expect(server.lastRequest.headers['x-api-key'], isNull);
      expect(server.lastRequest.headers['authorization'], isNull);
    });
    await _anthropicFromEnvironment(server, environment, [
      r'spring.ai.anthropic.api-key=${ANTHROPIC_API_KEY}',
    ]).runAsync((context) async {
      await context.getBean<ChatModel>().call(Prompt.text('x'));
      expect(server.lastRequest.url.toString(), proxy);
      expect(server.lastRequest.headers['x-api-key'], 'sk-ant-env');
    });
    await _openAiEmbeddingFromEnvironment(server, [
      'spring.ai.openai.base-url=https://api.groq.test/openai/v1',
    ], environment).runAsync((context) async {
      await context.getBean<EmbeddingModel>().embed('Dune');
      expect(server.lastRequest.url.toString(), groq);
      expect(server.lastRequest.headers['authorization'], isNull);
    });
    await _openAiEmbeddingFromEnvironment(
      server,
      const [],
      {...environment, 'OPENAI_BASE_URL': 'https://api.groq.test/openai/v1'},
    ).runAsync((context) async {
      await context.getBean<EmbeddingModel>().embed('Dune');
      expect(server.lastRequest.url.toString(), groq);
      expect(server.lastRequest.headers['authorization'], isNull);
    });
  });
}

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

ApplicationContextRunner _anthropicFromEnvironment(
  MockHttpTransport server,
  Map<String, String> environment, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAnthropicAutoConfiguration)
    .withPropertyValues([
      'spring.ai.anthropic.chat.model=claude-sonnet-5-5',
      ...properties,
    ])
    .withSystemEnvironment(environment)
    .withBean<HttpTransport>(() => server);

ApplicationContextRunner _openAiEmbeddingFromEnvironment(
  MockHttpTransport server,
  List<String> properties,
  Map<String, String> environment,
) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiOpenAiEmbeddingAutoConfiguration)
    .withPropertyValues([
      'spring.ai.openai.embedding.model=text-embedding-3-small',
      ...properties,
    ])
    .withSystemEnvironment(environment)
    .withBean<HttpTransport>(() => server);
