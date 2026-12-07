// The retries of the model calls (`spring.ai.retry.*`): the properties
// bound into the `retryTemplate` and `responseErrorHandler` beans, a 5xx
// tried again and a 4xx not (unless `on-client-errors` or
// `on-http-codes`), `exclude-on-http-codes`, a warning for each retry
// that fails, a stream never tried again, an embedding call tried again,
// and the application's own beans in their place.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/retry_properties.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _messages = 'https://api.anthropic.com/v1/messages';
const _embeddings = 'https://api.mistral.ai/v1/embeddings';

const _fast = [
  'spring.ai.retry.backoff.initial-interval=1ms',
  'spring.ai.retry.backoff.multiplier=1',
];

const _answer = <String, Object?>{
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

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAnthropicAutoConfiguration)
    .withAutoConfiguration(
      springBootStarterAiMistralAiEmbeddingAutoConfiguration,
    )
    .withPropertyValues([
      'spring.ai.anthropic.api-key=sk-test',
      'spring.ai.anthropic.chat.model=claude-sonnet-5-5',
      'spring.ai.mistralai.api-key=mk-test',
      'spring.ai.mistralai.embedding.model=mistral-embed',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

MockHttpTransport _answering(List<int> statuses) {
  final server = MockHttpTransport();
  for (final status in statuses) {
    server
        .when(HttpMethod.post, _messages)
        .respond(
          status,
          json: status == 200
              ? _answer
              : {
                  'type': 'error',
                  'error': {'type': 'error', 'message': 'status $status'},
                },
        );
  }
  return server;
}

Matcher _failure<E>(int status) => throwsA(
  isA<E>().having(
    (e) => ((e as NestedException).cause! as RestClientResponseException)
        .statusCode
        .value,
    'status',
    status,
  ),
);

void main() {
  final logs = captureLogs();

  test("the properties: Spring AI's defaults, and each one bound", () async {
    await _runner(MockHttpTransport()).runAsync((context) async {
      final properties = context.getBean<SpringAiRetryProperties>();
      expect(properties.maxAttempts, 10);
      expect(properties.backoff.initialInterval, const Duration(seconds: 2));
      expect(properties.backoff.multiplier, 5);
      expect(properties.backoff.maxInterval, const Duration(minutes: 3));
      expect(properties.onClientErrors, isFalse);
      expect(properties.onHttpCodes, isEmpty);
      expect(properties.excludeOnHttpCodes, isEmpty);
      final backOff =
          context.getBean<RetryTemplate>().retryPolicy.backOff
              as ExponentialBackOff;
      expect(backOff.maxAttempts, 10);
      expect(backOff.initialInterval, const Duration(seconds: 2));
      expect(backOff.multiplier, 5);
      expect(backOff.maxInterval, const Duration(minutes: 3));
    });
    await _runner(MockHttpTransport(), [
      'spring.ai.retry.max-attempts=3',
      'spring.ai.retry.backoff.initial-interval=250ms',
      'spring.ai.retry.backoff.multiplier=2',
      'spring.ai.retry.backoff.max-interval=4s',
      'spring.ai.retry.on-client-errors=true',
      'spring.ai.retry.on-http-codes=429,409',
      'spring.ai.retry.exclude-on-http-codes=503',
    ]).runAsync((context) async {
      final properties = context.getBean<SpringAiRetryProperties>();
      expect(properties.maxAttempts, 3);
      expect(properties.onClientErrors, isTrue);
      expect(properties.onHttpCodes, [429, 409]);
      expect(properties.excludeOnHttpCodes, [503]);
      final backOff =
          context.getBean<RetryTemplate>().retryPolicy.backOff
              as ExponentialBackOff;
      expect(backOff.maxAttempts, 3);
      expect(backOff.initialInterval, const Duration(milliseconds: 250));
      expect(backOff.multiplier, 2);
      expect(backOff.maxInterval, const Duration(seconds: 4));
      final handler =
          context.getBean<AiResponseErrorHandler>()
              as DefaultAiResponseErrorHandler;
      expect(handler.onClientErrors, isTrue);
      expect(handler.onHttpCodes, {429, 409});
      expect(handler.excludeOnHttpCodes, {503});
    });
  });

  test('a 5xx is tried again until it succeeds, a warning for each retry '
      'that fails', () async {
    final server = _answering([503, 500, 200]);
    await _runner(server, _fast).runAsync((context) async {
      final response = await context.getBean<ChatModel>().call(
        Prompt.text('A book?'),
      );
      expect(response.text, 'Dune.');
      expect(server.requests, hasLength(3));
      final warnings = [
        for (final record in logs.atLevel(SpringLogLevel.warning))
          if (record.message.startsWith('Retry error')) record,
      ];
      expect(warnings, hasLength(1));
      expect(warnings.single.message, 'Retry error. Retry count: 1');
      expect(warnings.single.error, isA<TransientAiException>());
    });
  });

  test('the retries give up after max-attempts with the last failure '
      'itself', () async {
    final server = _answering([502]);
    await _runner(server, [
      ..._fast,
      'spring.ai.retry.max-attempts=2',
    ]).runAsync((context) async {
      await expectLater(
        context.getBean<ChatModel>().call(Prompt.text('A book?')),
        _failure<TransientAiException>(502),
      );
      expect(server.requests, hasLength(3));
    });
  });

  test('a 4xx is not tried again: a 400 and a 429 are non-transient by '
      'default', () async {
    for (final status in [400, 401, 429]) {
      final server = _answering([status, 200]);
      await _runner(server, _fast).runAsync((context) async {
        await expectLater(
          context.getBean<ChatModel>().call(Prompt.text('A book?')),
          _failure<NonTransientAiException>(status),
        );
        expect(server.requests, hasLength(1));
      });
    }
  });

  test('on-client-errors tries a 4xx again', () async {
    final server = _answering([400, 429, 200]);
    await _runner(server, [
      ..._fast,
      'spring.ai.retry.on-client-errors=true',
    ]).runAsync((context) async {
      final response = await context.getBean<ChatModel>().call(
        Prompt.text('A book?'),
      );
      expect(response.text, 'Dune.');
      expect(server.requests, hasLength(3));
    });
  });

  test('on-http-codes tries its statuses again, a 4xx among them', () async {
    final server = _answering([429, 200]);
    await _runner(server, [
      ..._fast,
      'spring.ai.retry.on-http-codes=429',
    ]).runAsync((context) async {
      final response = await context.getBean<ChatModel>().call(
        Prompt.text('A book?'),
      );
      expect(response.text, 'Dune.');
      expect(server.requests, hasLength(2));
    });
    final other = _answering([400, 200]);
    await _runner(other, [
      ..._fast,
      'spring.ai.retry.on-http-codes=429',
    ]).runAsync((context) async {
      await expectLater(
        context.getBean<ChatModel>().call(Prompt.text('A book?')),
        _failure<NonTransientAiException>(400),
      );
      expect(other.requests, hasLength(1));
    });
  });

  test('exclude-on-http-codes is not tried again; on-http-codes wins over '
      'it', () async {
    final server = _answering([503, 200]);
    await _runner(server, [
      ..._fast,
      'spring.ai.retry.exclude-on-http-codes=503',
    ]).runAsync((context) async {
      await expectLater(
        context.getBean<ChatModel>().call(Prompt.text('A book?')),
        _failure<NonTransientAiException>(503),
      );
      expect(server.requests, hasLength(1));
    });
    final both = _answering([503, 200]);
    await _runner(both, [
      ..._fast,
      'spring.ai.retry.exclude-on-http-codes=503',
      'spring.ai.retry.on-http-codes=503',
    ]).runAsync((context) async {
      final response = await context.getBean<ChatModel>().call(
        Prompt.text('A book?'),
      );
      expect(response.text, 'Dune.');
      expect(both.requests, hasLength(2));
    });
  });

  test('a stream is never tried again', () async {
    final server = _answering([503, 200]);
    await _runner(server, _fast).runAsync((context) async {
      await expectLater(
        context.getBean<ChatModel>().stream(Prompt.text('A book?')).toList(),
        _failure<TransientAiException>(503),
      );
      expect(server.requests, hasLength(1));
    });
  });

  test('an embedding call is tried again', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _embeddings).respond(503)
      ..when(HttpMethod.post, _embeddings).respond(
        200,
        json: {
          'id': 'emb-1',
          'object': 'list',
          'data': [
            {
              'object': 'embedding',
              'embedding': [0.5, 0.25],
              'index': 0,
            },
          ],
          'model': 'mistral-embed',
          'usage': {'prompt_tokens': 2, 'total_tokens': 2},
        },
      );
    await _runner(server, _fast).runAsync((context) async {
      final vector = await context.getBean<EmbeddingModel>().embed('Dune');
      expect(vector, [0.5, 0.25]);
      expect(server.requests, hasLength(2));
      expect(
        jsonDecode(utf8.decode(server.requests.last.body!)),
        containsPair('input', ['Dune']),
      );
    });
  });

  test("the application's own RetryTemplate and AiResponseErrorHandler "
      "replace the starter's", () async {
    final server = _answering([418, 200]);
    final template = RetryTemplate(
      retryPolicy: RetryPolicy.builder()
          .maxRetries(1)
          .delay(Duration.zero)
          .build(),
    );
    await _runner(server)
        .withBean<RetryTemplate>(() => template)
        .withBean<AiResponseErrorHandler>(
          () => const DefaultAiResponseErrorHandler(onHttpCodes: {418}),
        )
        .runAsync((context) async {
          expect(context.getBean<RetryTemplate>(), same(template));
          expect(
            context.getBean<AnthropicChatModel>().retryTemplate,
            same(template),
          );
          final response = await context.getBean<ChatModel>().call(
            Prompt.text('A book?'),
          );
          expect(response.text, 'Dune.');
          expect(server.requests, hasLength(2));
        });
  });

  group('without the beans', () {
    test('the error handler of the defaults: a 4xx non-transient, any '
        'other error transient, the message and the cause', () {
      final request = HttpRequest(
        method: HttpMethod.post,
        url: Uri.parse('https://api.example.com'),
      );
      const handler = RetryUtils.defaultResponseErrorHandler;
      expect(handler.hasError(const HttpStatusCode(200)), isFalse);
      expect(handler.hasError(const HttpStatusCode(404)), isTrue);
      expect(
        () => handler.handleError(request, HttpResponse(404)),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'HTTP 404 - No response body available',
          ),
        ),
      );
      expect(
        () => handler.handleError(
          request,
          HttpResponse(503, body: utf8.encode('overloaded')),
        ),
        throwsA(
          isA<TransientAiException>()
              .having((e) => e.message, 'message', 'HTTP 503 - overloaded')
              .having(
                (e) => e.cause,
                'cause',
                isA<HttpServerErrorException>(),
              ),
        ),
      );
    });

    test('execute throws the last failure itself; a non-transient one is '
        'never retried by any policy', () async {
      var attempts = 0;
      await expectLater(
        RetryUtils.execute(RetryUtils.shortRetryTemplate, () {
          attempts++;
          throw const NonTransientAiException('bad key');
        }),
        throwsA(isA<NonTransientAiException>()),
      );
      expect(attempts, 1);
      expect(
        RetryPolicy.withDefaults().shouldRetry(
          const NonTransientAiException('bad key'),
        ),
        isFalse,
      );
      expect(
        RetryUtils.defaultRetryTemplate.retryPolicy.shouldRetry(
          const TransientAiException('busy'),
        ),
        isTrue,
      );
      expect(
        RetryUtils.defaultRetryTemplate.retryPolicy.shouldRetry(
          StateError('a bug'),
        ),
        isFalse,
      );
    });
  });
}
