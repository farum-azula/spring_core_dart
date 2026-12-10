// OpenAI's chat model on Chat Completions, on the wire: the JSON of the
// request the mock transport gets (messages, images, audio, files, tools,
// options, the answer's schema, headers), the answer read back as message
// parts (an audio answer, the rate limits of its headers), a streamed
// answer with a tool call in pieces ending at `[DONE]` (and several
// answers), the reasoning sent back when asked, the properties bound,
// Groq's recorded answer through base-url (its own fields ignored even
// with fail-on-unknown-properties), Microsoft Foundry and GitHub Models,
// a missing model, an error status, and a successful answer that carries
// an error, lacks its choices or has none.
import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_mapping.dart'
    show openAiStrictToolSchema;
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _url = 'https://api.openai.com/v1/chat/completions';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiOpenAiAutoConfiguration)
    .withAutoConfiguration(
      springBootStarterAiOpenAiCompletionsAutoConfiguration,
    )
    .withAutoConfiguration(
      springBootStarterAiOpenAiResponsesAutoConfiguration,
    )
    .withPropertyValues([
      'spring.ai.openai.api-key=sk-test',
      'spring.ai.openai.chat.model=gpt-5-mini',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

Map<String, Object?> _json(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

Map<String, Object?> _completion({
  Map<String, Object?> message = const {'role': 'assistant', 'content': 'Ok'},
  String finishReason = 'stop',
}) => {
  'id': 'chatcmpl-1',
  'object': 'chat.completion',
  'model': 'gpt-5-mini-2026-08-07',
  'choices': [
    {'index': 0, 'message': message, 'finish_reason': finishReason},
  ],
  'usage': {
    'prompt_tokens': 120,
    'completion_tokens': 7,
    'total_tokens': 127,
    'prompt_tokens_details': {'cached_tokens': 100, 'cache_write_tokens': 0},
    'completion_tokens_details': {'reasoning_tokens': 0},
  },
};

final class _FindBooks implements ToolCallback {
  @override
  ToolDefinition get definition => const ToolDefinition(
    name: 'findBooks',
    description: 'Finds books',
    inputSchema: {
      'type': 'object',
      'properties': {
        'q': {'type': 'string'},
      },
    },
  );

  @override
  ToolMetadata get metadata => const ToolMetadata();

  @override
  FutureOr<String> call(String arguments, [ToolContext? context]) => '[]';
}

ServerSentEvent<Object?> _chunk(
  Map<String, Object?> delta, {
  String? finishReason,
}) => ServerSentEvent<Object?>({
  'id': 'chatcmpl-s',
  'object': 'chat.completion.chunk',
  'model': 'gpt-5-mini',
  'choices': [
    {'index': 0, 'delta': delta, 'finish_reason': finishReason},
  ],
});

void main() {
  final logs = captureLogs();

  test('the request: messages, images, tool calls and results, tools, '
      'options, headers; the answer read back', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(
          message: {
            'role': 'assistant',
            'content': 'Dune.',
            'tool_calls': [
              {
                'id': 'call_2',
                'type': 'function',
                'function': {'name': 'findBooks', 'arguments': '{"q":"dune"}'},
              },
            ],
          },
          finishReason: 'tool_calls',
        ),
      );
    await _runner(server).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final chat = context.getBean<ChatClientBuilder>().build();
      final response = await chat
          .prompt()
          .system('You recommend books.')
          .messages([
            UserMessage('Something?'),
            AssistantMessage([
              const ReasoningPart('Looking.'),
              const ToolCallPart(
                id: 'call_1',
                name: 'findBooks',
                arguments: '{"q":"space"}',
              ),
            ]),
            ToolResponseMessage([
              const ToolResultPart(
                id: 'call_1',
                name: 'findBooks',
                result: '[]',
              ),
            ]),
          ])
          .user(
            'And these covers?',
            media: [
              Media.png([1, 2, 3]),
              Media.uri('image/jpeg', Uri.parse('https://covers.example/1')),
            ],
          )
          .options(
            const OpenAiChatOptions(
              temperature: 0.2,
              topP: 0.9,
              stopSequences: ['END'],
              maxTokens: 50,
              maxCompletionTokens: 2048,
              reasoningEffort: 'low',
              parallelToolCalls: false,
              serviceTier: 'flex',
              promptCacheKey: 'books-v1',
              safetyIdentifier: 'user-hash',
              systemRole: 'developer',
              extraBody: {'verbosity': 'low'},
            ),
          )
          .tools([_FindBooks()])
          // One request on the wire: the tool loop is tested on its own.
          .advisors(
            [],
            params: {AdvisorParams.toolCallingAdvisorAutoRegister: false},
          )
          .call()
          .chatResponse();

      final request = server.lastRequest;
      expect(request.headers['authorization'], 'Bearer sk-test');
      expect(request.headers['content-type'], startsWith('application/json'));
      expect(_json(request), {
        'model': 'gpt-5-mini',
        'messages': [
          {'role': 'developer', 'content': 'You recommend books.'},
          {'role': 'user', 'content': 'Something?'},
          {
            'role': 'assistant',
            // Sent back unless replayReasoningContent is false, as Spring.
            'reasoning_content': 'Looking.',
            'tool_calls': [
              {
                'id': 'call_1',
                'type': 'function',
                'function': {'name': 'findBooks', 'arguments': '{"q":"space"}'},
              },
            ],
          },
          {'role': 'tool', 'content': '[]', 'tool_call_id': 'call_1'},
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': 'And these covers?'},
              {
                'type': 'image_url',
                'image_url': {
                  'url': 'data:image/png;base64,${base64Encode([1, 2, 3])}',
                },
              },
              {
                'type': 'image_url',
                'image_url': {'url': 'https://covers.example/1'},
              },
            ],
          },
        ],
        'max_completion_tokens': 2048,
        'temperature': 0.2,
        'top_p': 0.9,
        'stop': ['END'],
        'tools': [
          {
            'type': 'function',
            'function': {
              'name': 'findBooks',
              'description': 'Finds books',
              'parameters': {
                'type': 'object',
                'properties': {
                  'q': {'type': 'string'},
                },
              },
              'strict': false,
            },
          },
        ],
        'parallel_tool_calls': false,
        'reasoning_effort': 'low',
        'service_tier': 'flex',
        'prompt_cache_key': 'books-v1',
        'safety_identifier': 'user-hash',
        'verbosity': 'low',
      });

      final output = response!.result!.output;
      expect(output.text, 'Dune.');
      final call = output.toolCalls.single;
      expect(call.id, 'call_2');
      expect(call.arguments, '{"q":"dune"}');
      expect(response.result!.metadata.finishReason, 'tool_calls');
      expect(response.result!.metadata.category, FinishReasonCategory.toolCall);
      expect(response.metadata.id, 'chatcmpl-1');
      expect(response.metadata.model, 'gpt-5-mini-2026-08-07');
      expect(response.metadata.usage.promptTokens, 120);
      expect(response.metadata.usage.cacheReadInputTokens, 100);
      expect(response.metadata.usage.cacheWriteInputTokens, 0);
      expect(response.metadata.usage.completionTokens, 7);
      expect(response.metadata.usage.totalTokens, 127);
    });
  });

  test('max_tokens only without max_completion_tokens; a request limit over '
      'a default completion limit stays in that parameter', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _completion());
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiChatModel>();
      await model.call(
        Prompt.text('x', options: const ChatOptions(maxTokens: 64)),
      );
      final json = _json(server.lastRequest);
      expect(json['max_tokens'], 64);
      expect(json.containsKey('max_completion_tokens'), isFalse);
      expect(json.containsKey('stream'), isFalse);
      expect(json.containsKey('store'), isFalse);
    });
    await _runner(server, [
      'spring.ai.openai.chat.max-completion-tokens=1024',
      'spring.ai.openai.chat.reasoning-effort=minimal',
    ]).runAsync((context) async {
      final model = context.getBean<OpenAiChatModel>();
      await model.call(Prompt.text('x'));
      var json = _json(server.lastRequest);
      expect(json['max_completion_tokens'], 1024);
      expect(json['reasoning_effort'], 'minimal');
      expect(json.containsKey('max_tokens'), isFalse);
      await model.call(
        Prompt.text('x', options: const ChatOptions(maxTokens: 64)),
      );
      json = _json(server.lastRequest);
      expect(json['max_completion_tokens'], 64);
      expect(json.containsKey('max_tokens'), isFalse);
    });
  });

  test('native structured output: response_format json_schema, strict for '
      'a closed schema only', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _url,
      ).respond(
        200,
        json: _completion(
          message: {'role': 'assistant', 'content': '{"title":"Dune"}'},
        ),
      );
    const closed = {
      'type': 'object',
      'properties': {
        'title': {'type': 'string'},
      },
      'required': ['title'],
      'additionalProperties': false,
    };
    const open = {
      'type': 'object',
      'properties': {
        'title': {'type': 'string'},
        'year': {'type': 'integer'},
      },
      'required': ['title'],
    };
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiChatModel>();
      final options = model.defaultOptions.withOutputSchema(closed);
      final answer = await model.call(Prompt.text('A book', options: options));
      expect(answer.text, '{"title":"Dune"}');
      expect(_json(server.lastRequest)['response_format'], {
        'type': 'json_schema',
        'json_schema': {
          'name': 'custom_schema',
          'schema': closed,
          'strict': true,
        },
      });
      await model.call(
        Prompt.text('A book', options: options.withOutputSchema(open)),
      );
      expect(
        (_json(server.lastRequest)['response_format']! as Map)['json_schema'],
        {'name': 'custom_schema', 'schema': open, 'strict': false},
      );
      await model.call(
        Prompt.text(
          'A book',
          options: const OpenAiChatOptions(
            responseFormat: OpenAiResponseFormat.jsonObject(),
          ),
        ),
      );
      expect(_json(server.lastRequest)['response_format'], {
        'type': 'json_object',
      });
    });
  });

  test('a refusal is the text, of the kind filtered; reasoning_content is '
      'reasoning', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(
          message: {
            'role': 'assistant',
            'content': null,
            'refusal': "I can't help with that.",
            'reasoning_content': 'Not allowed.',
          },
        ),
      );
    await _runner(server).runAsync((context) async {
      final response = await context.getBean<OpenAiChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.text, "I can't help with that.");
      expect(response.result!.output.reasoning, 'Not allowed.');
      expect(response.result!.metadata.category, FinishReasonCategory.filtered);
    });
  });

  test('a streamed answer: text and reasoning as they come, a tool call in '
      'pieces then whole, the usage, [DONE] ends it, one request', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respondEvents(
        [
          _chunk({'role': 'assistant', 'content': ''}),
          _chunk({'reasoning': 'Think'}),
          _chunk({'content': 'Du'}),
          _chunk({'content': 'ne'}),
          _chunk({
            'tool_calls': [
              {
                'index': 0,
                'id': 'call_s',
                'type': 'function',
                'function': {'name': 'findBooks', 'arguments': ''},
              },
            ],
          }),
          _chunk({
            'tool_calls': [
              {
                'index': 0,
                'function': {'arguments': '{"q":'},
              },
            ],
          }),
          _chunk({
            'tool_calls': [
              {
                'index': 0,
                'function': {'arguments': '"dune"}'},
              },
            ],
          }),
          _chunk(const {}, finishReason: 'tool_calls'),
          const ServerSentEvent<Object?>({
            'id': 'chatcmpl-s',
            'object': 'chat.completion.chunk',
            'model': 'gpt-5-mini',
            'choices': <Object?>[],
            'usage': {
              'prompt_tokens': 12,
              'completion_tokens': 30,
              'total_tokens': 42,
              'prompt_tokens_details': {'cached_tokens': 4},
            },
          }),
          const ServerSentEvent<Object?>('[DONE]'),
        ],
        // Open after [DONE]: the sentinel, not the connection, ends it.
        keepOpen: true,
      );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiChatModel>();
      final responses = await model
          .stream(Prompt.text('A book?'))
          .toList()
          .timeout(const Duration(seconds: 5));
      final json = _json(server.lastRequest);
      expect(json['stream'], isTrue);
      expect(json['stream_options'], {'include_usage': true});
      expect(
        server.lastRequest.headers['accept'],
        contains('text/event-stream'),
      );
      expect(
        server.requests.where((r) => r.method == HttpMethod.post),
        hasLength(1),
      );
      expect(responses.map((r) => r.text).where((t) => t.isNotEmpty), [
        'Du',
        'ne',
      ]);
      final pieces = [
        for (final response in responses)
          ...response.result!.output.parts.whereType<ToolCallPart>(),
      ];
      expect(pieces.where((p) => p.partial).map((p) => p.arguments), [
        '',
        '{"q":',
        '"dune"}',
      ]);
      expect(pieces.where((p) => !p.partial).single.arguments, '{"q":"dune"}');

      final whole = await MessageAggregator.aggregate(
        Stream.fromIterable(responses),
      );
      expect(whole.text, 'Dune');
      expect(whole.result!.output.reasoning, 'Think');
      final call = whole.result!.output.toolCalls.single;
      expect(call.id, 'call_s');
      expect(call.name, 'findBooks');
      expect(call.arguments, '{"q":"dune"}');
      expect(whole.result!.metadata.category, FinishReasonCategory.toolCall);
      expect(whole.metadata.id, 'chatcmpl-s');
      expect(whole.metadata.usage.promptTokens, 12);
      expect(whole.metadata.usage.completionTokens, 30);
      expect(whole.metadata.usage.cacheReadInputTokens, 4);
    });
  });

  test(
    'an error chunk fails the stream; a rate limit is worth a retry',
    () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respondEvents([
          _chunk({'content': 'Du'}),
          const ServerSentEvent<Object?>({
            'error': {
              'message': 'Rate limit reached',
              'type': 'requests',
              'code': 'rate_limit_exceeded',
            },
          }),
        ]);
      await _runner(server).runAsync((context) async {
        await expectLater(
          context.getBean<OpenAiChatModel>().stream(Prompt.text('x')).toList(),
          throwsA(isA<TransientAiException>()),
        );
      });
    },
  );

  test('a success that is no event stream (a page that answered in the '
      "server's place) fails the stream, sent once", () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        body: '<html><body>Sign in to the network</body></html>',
        headers: {'Content-Type': 'text/html; charset=utf-8'},
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<OpenAiChatModel>().stream(Prompt.text('x')).toList(),
        throwsA(
          isA<UnknownContentTypeException>()
              .having((e) => e.statusCode, 'status', 200)
              .having((e) => e.contentType, 'type', startsWith('text/html'))
              .having((e) => e.message, 'message', isNot(contains('Sign'))),
        ),
      );
      expect(server.requests, hasLength(1));
    });
  });

  test("an error status fails the call and the stream with Spring AI's "
      'exception, its cause the status', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        401,
        json: {
          'error': {
            'message': 'Incorrect API key provided',
            'type': 'invalid_request_error',
            'code': 'invalid_api_key',
          },
        },
      );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiChatModel>();
      await expectLater(
        model.call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>()
              .having(
                (e) => e.message,
                'message',
                allOf(startsWith('HTTP 401 - '), contains('invalid_api_key')),
              )
              .having(
                (e) => (e.cause! as RestClientResponseException).statusCode,
                'status',
                401,
              ),
        ),
      );
      await expectLater(
        model.stream(Prompt.text('x')).toList(),
        throwsA(isA<NonTransientAiException>()),
      );
    });
  });

  test('a successful answer that carries an error fails the call as a '
      'streamed error does, sent once', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'error': {'message': 'quota'},
        },
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<OpenAiChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'error: quota',
          ),
        ),
      );
      expect(server.requests, hasLength(1));
    });
  });

  test('a successful answer without choices fails the call naming the '
      'status, the content type and the size, never the body', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: const <String, Object?>{},
        headers: {'Content-Type': 'application/json', 'Content-Length': '2'},
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<OpenAiChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'The OpenAI chat completion answered 200 without choices '
                '(content type [application/json], 2 bytes)',
          ),
        ),
      );
      expect(server.requests, hasLength(1));
    });
    final marked = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: {'id': 'chatcmpl-marker-7f3a'});
    await _runner(marked).runAsync((context) async {
      await expectLater(
        context.getBean<OpenAiChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            allOf(contains('without choices'), isNot(contains('marker'))),
          ),
        ),
      );
    });
  });

  test('choices there and empty: a response without generations and one '
      'warning, as in Spring AI', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: {..._completion(), 'choices': <Object?>[]});
    await _runner(server).runAsync((context) async {
      final response = await context.getBean<OpenAiChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.results, isEmpty);
      expect(logs.atLevel(SpringLogLevel.warning), [
        isA<SpringLogRecord>().having(
          (r) => r.message,
          'message',
          'No choices returned for the OpenAI chat completion of gpt-5-mini',
        ),
      ]);
    });
  });

  test("Groq through base-url: the exact request and headers, Groq's "
      'recorded answer', () async {
    const groq = 'https://api.groq.com/openai/v1/chat/completions';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, groq).respond(
        200,
        json: {
          'id': 'chatcmpl-7f1c2b9e-4d0a-4a51-9c39-2f7f3c1e8a10',
          'object': 'chat.completion',
          'created': 1795776000,
          'model': 'qwen/qwen3.6-27b',
          'choices': [
            {
              'index': 0,
              'message': {
                'role': 'assistant',
                'content': 'Dune, by Frank Herbert.',
              },
              'logprobs': null,
              'finish_reason': 'stop',
            },
          ],
          'usage': {
            'queue_time': 0.051,
            'prompt_tokens': 24,
            'prompt_time': 0.004,
            'completion_tokens': 8,
            'completion_time': 0.021,
            'total_tokens': 32,
            'total_time': 0.025,
          },
          'usage_breakdown': null,
          'system_fingerprint': 'fp_3f1e2d4c5b',
          'x_groq': {
            'id': 'req_01kb2x9q7vfz3t8m5n4p6r2s1c',
            'seed': 1234567890,
          },
          'service_tier': 'on_demand',
        },
      );
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiOpenAiAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOpenAiCompletionsAutoConfiguration,
        )
        .withAutoConfiguration(
          springBootStarterAiOpenAiResponsesAutoConfiguration,
        )
        .withPropertyValues([
          'spring.ai.openai.base-url=https://api.groq.com/openai/v1',
          'spring.ai.openai.api-key=gsk_test',
          'spring.ai.openai.chat.model=qwen/qwen3.6-27b',
          'spring.ai.openai.chat.reasoning-effort=none',
          'spring.ai.openai.chat.max-completion-tokens=1024',
          // Groq's own fields (x_groq, queue_time) are still ignored.
          'spring.json.deserialization.fail-on-unknown-properties=true',
        ])
        .withBean<HttpTransport>(() => server)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final answer = await context
              .getBean<ChatClientBuilder>()
              .build()
              .prompt()
              .system('You recommend books.')
              .user('One science fiction book?')
              .call()
              .chatResponse();

          final request = server.lastRequest;
          expect(request.url.toString(), groq);
          expect(request.headers['authorization'], 'Bearer gsk_test');
          expect(request.headers['accept'], 'application/json');
          expect(
            request.headers['content-type'],
            startsWith('application/json'),
          );
          // The body exactly as sent (the mapper writes the properties in
          // alphabetical order).
          expect(
            utf8.decode(request.body!),
            [
              '{"max_completion_tokens":1024,',
              '"messages":[',
              '{"content":"You recommend books.","role":"system"},',
              '{"content":"One science fiction book?","role":"user"}],',
              '"model":"qwen/qwen3.6-27b",',
              '"reasoning_effort":"none"}',
            ].join(),
          );

          expect(answer!.text, 'Dune, by Frank Herbert.');
          expect(answer.result!.output.reasoning, isEmpty);
          expect(
            answer.result!.metadata.category,
            FinishReasonCategory.completed,
          );
          expect(answer.metadata.model, 'qwen/qwen3.6-27b');
          expect(answer.metadata.usage.promptTokens, 24);
          expect(answer.metadata.usage.completionTokens, 8);
          expect(answer.metadata.usage.totalTokens, 32);
          expect(answer.metadata.usage.cacheReadInputTokens, isNull);
        });
  });

  test(
    'the configured API picks the model: Chat Completions by default, '
    'the Responses API with chat.api=responses, another value none',
    () async {
      await _runner(MockHttpTransport()).runAsync((context) async {
        expect(context.getBean<ChatModel>(), isA<OpenAiChatModel>());
        expect(
          context.getBeanNamesForType<OpenAiResponsesChatModel>(),
          isEmpty,
        );
      });
      await _runner(MockHttpTransport(), [
        'spring.ai.openai.chat.api=Responses',
      ]).runAsync((context) async {
        expect(context.getBean<ChatModel>(), isA<OpenAiResponsesChatModel>());
        expect(context.getBeanNamesForType<OpenAiChatModel>(), isEmpty);
      });
      await _runner(MockHttpTransport(), [
        'spring.ai.openai.chat.api=response',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains(
            'spring.ai.openai.chat.api: failed to convert to OpenAiChatApi '
            '(one of chatCompletions, responses) (was "response")',
          ),
        );
      });
    },
  );

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiOpenAiAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOpenAiCompletionsAutoConfiguration,
        )
        .withAutoConfiguration(
          springBootStarterAiOpenAiResponsesAutoConfiguration,
        )
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<OpenAiChatModel>().call(Prompt.text('x')),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.openai.chat.model'),
              ),
            ),
          );
        });
  });

  test('every option on the wire: seed, logit bias, log probabilities, n, '
      'modalities and audio, tool choice, strict tools, user, metadata, '
      'verbosity; the headers of the request', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _completion());
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiChatModel>();
      await model.call(
        Prompt.text(
          'x',
          options: OpenAiChatOptions(
            seed: 7,
            logitBias: const {'50256': -100},
            logprobs: true,
            topLogprobs: 2,
            n: 2,
            outputModalities: const ['TEXT', 'audio'],
            outputAudio: const OpenAiAudioParameters(
              voice: 'ALLOY',
              format: OpenAiAudioFormat.wav,
            ),
            toolChoice: '{"type":"function","function":{"name":"findBooks"}}',
            strict: true,
            user: 'user-1',
            metadata: const {'shop': 'neon'},
            verbosity: 'low',
            reasoningEffort: 'HIGH',
            customHeaders: const {'x-trace': 't-1'},
            toolCallbacks: [_FindBooks()],
          ),
        ),
      );
      final request = server.lastRequest;
      expect(request.headers['x-trace'], 't-1');
      final json = _json(request);
      expect(json['seed'], 7);
      expect(json['logit_bias'], {'50256': -100});
      expect(json['logprobs'], isTrue);
      expect(json['top_logprobs'], 2);
      expect(json['n'], 2);
      expect(json['modalities'], ['text', 'audio']);
      expect(json['audio'], {'voice': 'alloy', 'format': 'wav'});
      expect(json['tool_choice'], {
        'type': 'function',
        'function': {'name': 'findBooks'},
      });
      expect(json['user'], 'user-1');
      expect(json['metadata'], {'shop': 'neon'});
      expect(json['verbosity'], 'low');
      expect(json['reasoning_effort'], 'high');
      // Strict: the schema closed, every property required, an optional
      // one nullable.
      expect(json['tools'], [
        {
          'type': 'function',
          'function': {
            'name': 'findBooks',
            'description': 'Finds books',
            'parameters': {
              'type': 'object',
              'properties': {
                'q': {
                  'type': ['string', 'null'],
                },
              },
              'additionalProperties': false,
              'required': ['q'],
            },
            'strict': true,
          },
        },
      ]);

      for (final (choice, expected) in [
        ('required', 'required'),
        ({'type': 'none'}, 'none'),
        (
          {'type': 'function', 'name': 'findBooks'},
          {
            'type': 'function',
            'function': {'name': 'findBooks'},
          },
        ),
      ]) {
        await model.call(
          Prompt.text('x', options: OpenAiChatOptions(toolChoice: choice)),
        );
        expect(_json(server.lastRequest)['tool_choice'], expected);
      }
      expect(
        () => model.request(
          Prompt.text(
            'x',
            options: const OpenAiChatOptions(toolChoice: {'type': 'custom'}),
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  test(r'strict tool schemas: nested objects, array items and $defs; a '
      'reference or anyOf joined with null; the given schema unchanged', () {
    const schema = {
      'type': 'object',
      'properties': {
        'title': {'type': 'string'},
        'author': {r'$ref': r'#/$defs/Author', 'description': 'Who'},
        'tags': {
          'type': 'array',
          'items': {
            'type': 'object',
            'properties': {
              'name': {'type': 'string'},
            },
          },
        },
        'year': {
          'anyOf': [
            {'type': 'integer'},
            {'type': 'string'},
          ],
        },
      },
      'required': ['title'],
      r'$defs': {
        'Author': {
          'type': 'object',
          'properties': {
            'name': {'type': 'string'},
          },
          'additionalProperties': true,
        },
      },
    };
    final strict = openAiStrictToolSchema(schema);
    expect(strict['required'], ['title', 'author', 'tags', 'year']);
    expect(strict['additionalProperties'], isFalse);
    final properties = strict['properties']! as Map;
    expect(properties['title'], {'type': 'string'});
    expect(properties['author'], {
      'description': 'Who',
      'anyOf': [
        {r'$ref': r'#/$defs/Author'},
        {'type': 'null'},
      ],
    });
    expect(properties['tags'], {
      'type': ['array', 'null'],
      'items': {
        'type': 'object',
        'properties': {
          'name': {
            'type': ['string', 'null'],
          },
        },
        'additionalProperties': false,
        'required': ['name'],
      },
    });
    expect((properties['year']! as Map)['anyOf'], [
      {'type': 'integer'},
      {'type': 'string'},
      {'type': 'null'},
    ]);
    // An explicit additionalProperties is kept.
    expect(
      ((strict[r'$defs']! as Map)['Author']! as Map)['additionalProperties'],
      isTrue,
    );
    expect((schema['properties']! as Map)['title'], {'type': 'string'});
  });

  test(
    'media of a user message: audio as input_audio, a PDF as a file, '
    'another type as the text of its data URL; audio by address fails',
    () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respond(200, json: _completion());
      await _runner(server).runAsync((context) async {
        final model = context.getBean<OpenAiChatModel>();
        await model.call(
          Prompt([
            UserMessage(
              'Listen and read',
              media: [
                Media.bytes('audio/wav', [1, 2]),
                Media.bytes('audio/mpeg', [3]),
                Media.bytes('audio/mp3', [4]),
                Media.pdf([5, 6], name: 'report'),
                Media.uri(
                  'application/pdf',
                  Uri.parse('https://files.example/a.pdf'),
                ),
                Media.bytes('text/plain', utf8.encode('hi')),
              ],
            ),
          ]),
        );
        expect((_json(server.lastRequest)['messages']! as List).single, {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': 'Listen and read'},
            {
              'type': 'input_audio',
              'input_audio': {
                'data': base64Encode([1, 2]),
                'format': 'wav',
              },
            },
            {
              'type': 'input_audio',
              'input_audio': {
                'data': base64Encode([3]),
                'format': 'mp3',
              },
            },
            {
              'type': 'input_audio',
              'input_audio': {
                'data': base64Encode([4]),
                'format': 'mp3',
              },
            },
            {
              'type': 'file',
              'file': {
                'file_data':
                    'data:application/pdf;base64,${base64Encode([5, 6])}',
                'filename': 'report.pdf',
              },
            },
            {
              'type': 'file',
              'file': {
                'file_data': 'https://files.example/a.pdf',
                'filename': 'file.pdf',
              },
            },
            {
              'type': 'text',
              'text':
                  'data:text/plain;base64,${base64Encode(utf8.encode('hi'))}',
            },
          ],
        });
        expect(
          () => model.request(
            Prompt([
              UserMessage(
                'x',
                media: [
                  Media.uri('audio/wav', Uri.parse('https://a.example/x.wav')),
                ],
              ),
            ]),
          ),
          throwsArgumentError,
        );
      });
    },
  );

  test('an audio answer: a MediaPart of the format asked for with the '
      "audio's id, the transcript as the text, the id and expiry in the "
      'metadata; none without audio asked for; not sent back', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(
          message: {
            'role': 'assistant',
            'content': null,
            'audio': {
              'id': 'audio_1',
              'data': base64Encode([9, 8, 7]),
              'transcript': 'Dune is a novel.',
              'expires_at': 1795776000,
            },
          },
        ),
      );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiChatModel>();
      final response = await model.call(
        Prompt.text(
          'Tell me about Dune',
          options: const OpenAiChatOptions(
            outputModalities: ['text', 'audio'],
            outputAudio: OpenAiAudioParameters(
              voice: 'marin',
              format: OpenAiAudioFormat.mp3,
            ),
          ),
        ),
      );
      final generation = response.result!;
      expect(generation.output.text, 'Dune is a novel.');
      final audio = generation.output.media.single;
      expect(audio.mimeType, 'audio/mp3');
      expect(audio.bytes, [9, 8, 7]);
      expect(audio.id, 'audio_1');
      expect(generation.metadata.values['audioId'], 'audio_1');
      expect(generation.metadata.values['audioExpiresAt'], 1795776000);

      // The audio answer is not sent back.
      await model.call(
        Prompt([UserMessage('Again'), generation.output, UserMessage('More')]),
      );
      expect((_json(server.lastRequest)['messages']! as List)[1], {
        'role': 'assistant',
        'content': 'Dune is a novel.',
      });

      final plain = await model.call(Prompt.text('x'));
      expect(plain.result!.output.media, isEmpty);
      expect(plain.result!.metadata.values.containsKey('audioId'), isFalse);
    });
  });

  test('the reasoning goes back as reasoning_content with '
      'replayReasoningContent, not when another provider signed it; the '
      'log probabilities in the metadata', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          ..._completion(),
          'choices': [
            {
              'index': 0,
              'message': {'role': 'assistant', 'content': 'Ok'},
              'finish_reason': 'stop',
              'logprobs': {
                'content': [
                  {'token': 'Ok', 'logprob': -0.1},
                ],
              },
            },
          ],
        },
      );
    await _runner(server, [
      'spring.ai.openai.chat.replay-reasoning-content=true',
    ]).runAsync((context) async {
      final model = context.getBean<OpenAiChatModel>();
      final response = await model.call(
        Prompt([
          UserMessage('Plan?'),
          AssistantMessage([
            const ReasoningPart('Think '),
            const ReasoningPart('more.'),
            const ToolCallPart(
              id: 'call_1',
              name: 'findBooks',
              arguments: '{}',
            ),
          ]),
          ToolResponseMessage([
            const ToolResultPart(id: 'call_1', name: 'findBooks', result: '[]'),
          ]),
          AssistantMessage([const ReasoningPart('Only thought.')]),
          AssistantMessage([
            const ReasoningPart(
              'Signed.',
              payload: OpaquePayload('anthropic', 'sig'),
            ),
            const TextPart('Hi'),
          ]),
        ]),
      );
      final messages = _json(server.lastRequest)['messages']! as List;
      expect(messages[1], {
        'role': 'assistant',
        'tool_calls': [
          {
            'id': 'call_1',
            'type': 'function',
            'function': {'name': 'findBooks', 'arguments': '{}'},
          },
        ],
        'reasoning_content': 'Think more.',
      });
      expect(messages[3], {
        'role': 'assistant',
        'reasoning_content': 'Only thought.',
      });
      expect(messages[4], {'role': 'assistant', 'content': 'Hi'});
      expect(response.result!.metadata.values['logprobs'], {
        'content': [
          {'token': 'Ok', 'logprob': -0.1},
        ],
      });
    });
  });

  test('the rate limits of the headers in the metadata; none without '
      'them', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(),
        headers: {
          'x-ratelimit-limit-requests': '5000',
          'x-ratelimit-remaining-requests': '4999',
          'x-ratelimit-reset-requests': '12ms',
          'x-ratelimit-limit-tokens': '2000000',
          'x-ratelimit-remaining-tokens': '1999950',
          'x-ratelimit-reset-tokens': '6m0.5s',
        },
      );
    await _runner(server).runAsync((context) async {
      final response = await context.getBean<OpenAiChatModel>().call(
        Prompt.text('x'),
      );
      final limit = response.metadata.rateLimit;
      expect(limit.requestsLimit, 5000);
      expect(limit.requestsRemaining, 4999);
      expect(limit.requestsReset, const Duration(milliseconds: 12));
      expect(limit.tokensLimit, 2000000);
      expect(limit.tokensRemaining, 1999950);
      expect(
        limit.tokensReset,
        const Duration(minutes: 6, milliseconds: 500),
      );
    });
    expect(
      OpenAiRateLimit.from(
        HttpHeaders({
          'x-ratelimit-reset-requests': '30',
          'x-ratelimit-reset-tokens': '1h2m3s',
          'x-ratelimit-limit-tokens': 'many',
        }),
      ),
      isA<AiRateLimit>()
          .having(
            (l) => l.requestsReset,
            'requests',
            const Duration(seconds: 30),
          )
          .having(
            (l) => l.tokensReset,
            'tokens',
            const Duration(hours: 1, minutes: 2, seconds: 3),
          )
          .having((l) => l.tokensLimit, 'limit', isNull),
    );
    expect(OpenAiRateLimit.from(HttpHeaders()).isEmpty, isTrue);
  });

  test('the properties: every option of spring.ai.openai.chat.*, the '
      'stream options; a request over the defaults', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _completion());
    await _runner(server, [
      'spring.ai.openai.chat.top-p=0.5',
      'spring.ai.openai.chat.frequency-penalty=0.1',
      'spring.ai.openai.chat.presence-penalty=0.2',
      'spring.ai.openai.chat.stop[0]=END',
      'spring.ai.openai.chat.seed=42',
      'spring.ai.openai.chat.logit-bias.50256=-100',
      'spring.ai.openai.chat.logprobs=true',
      'spring.ai.openai.chat.top-logprobs=3',
      'spring.ai.openai.chat.n=1',
      'spring.ai.openai.chat.output-modalities[0]=text',
      'spring.ai.openai.chat.output-audio.voice=ALLOY',
      'spring.ai.openai.chat.output-audio.format=WAV',
      'spring.ai.openai.chat.response-format.type=json_object',
      'spring.ai.openai.chat.stream-options.include-obfuscation=false',
      'spring.ai.openai.chat.tool-choice=none',
      'spring.ai.openai.chat.parallel-tool-calls=false',
      'spring.ai.openai.chat.verbosity=medium',
      'spring.ai.openai.chat.prompt-cache-key=books',
      'spring.ai.openai.chat.safety-identifier=hash',
      'spring.ai.openai.chat.user=u-1',
      'spring.ai.openai.chat.metadata.shop=neon',
      'spring.ai.openai.chat.extra-body.top_k=5',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final model = context.getBean<OpenAiChatModel>();
      await model.call(
        Prompt.text(
          'x',
          options: const OpenAiChatOptions(
            outputModalities: ['text', 'audio'],
            logitBias: {'1': 5},
            metadata: {'page': 'home'},
          ),
        ),
      );
      final json = _json(server.lastRequest);
      expect(json, {
        'model': 'gpt-5-mini',
        'messages': [
          {'role': 'user', 'content': 'x'},
        ],
        'top_p': 0.5,
        'frequency_penalty': 0.1,
        'presence_penalty': 0.2,
        'stop': ['END'],
        'seed': 42,
        'logit_bias': {'50256': -100, '1': 5},
        'logprobs': true,
        'top_logprobs': 3,
        'n': 1,
        'modalities': ['text', 'audio'],
        'audio': {'voice': 'alloy', 'format': 'wav'},
        'response_format': {'type': 'json_object'},
        'tool_choice': 'none',
        'parallel_tool_calls': false,
        'verbosity': 'medium',
        'prompt_cache_key': 'books',
        'safety_identifier': 'hash',
        'user': 'u-1',
        'metadata': {'shop': 'neon', 'page': 'home'},
        // A property's value is text, as Spring's binder gives it.
        'top_k': '5',
      });
    });
    final streaming = MockHttpTransport()
      ..when(HttpMethod.post, _url).respondEvents([
        _chunk({'content': 'Ok'}, finishReason: 'stop'),
        const ServerSentEvent<Object?>('[DONE]'),
      ]);
    await _runner(streaming, [
      'spring.ai.openai.chat.stream-options.include-obfuscation=false',
    ]).runAsync((context) async {
      final model = context.getBean<OpenAiChatModel>();
      await model.stream(Prompt.text('x')).toList();
      expect(_json(streaming.lastRequest)['stream_options'], {
        'include_usage': true,
        'include_obfuscation': false,
      });
      await model
          .stream(
            Prompt.text(
              'x',
              options: const OpenAiChatOptions(
                streamOptions: OpenAiStreamOptions(
                  includeUsage: false,
                  additionalProperties: {'continuous_usage_stats': true},
                ),
              ),
            ),
          )
          .toList();
      expect(_json(streaming.lastRequest)['stream_options'], {
        'include_usage': false,
        'continuous_usage_stats': true,
      });
    });
  });

  test('a streamed answer of several choices: each at its index', () async {
    ServerSentEvent<Object?> chunk(int index, String content, [String? end]) =>
        ServerSentEvent<Object?>({
          'id': 'chatcmpl-n',
          'object': 'chat.completion.chunk',
          'model': 'gpt-5-mini',
          'choices': [
            {
              'index': index,
              'delta': {'content': content},
              'finish_reason': end,
            },
          ],
        });
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respondEvents([
        chunk(0, 'Du'),
        chunk(1, 'Sol'),
        chunk(0, 'ne', 'stop'),
        chunk(1, 'aris', 'length'),
        const ServerSentEvent<Object?>('[DONE]'),
      ]);
    await _runner(server).runAsync((context) async {
      final whole = await MessageAggregator.aggregate(
        context.getBean<OpenAiChatModel>().stream(
          Prompt.text('x', options: const OpenAiChatOptions(n: 2)),
        ),
      );
      expect(whole.results.map((g) => g.output.text), ['Dune', 'Solaris']);
      expect(whole.results.map((g) => g.metadata.category), [
        FinishReasonCategory.completed,
        FinishReasonCategory.truncated,
      ]);
    });
  });

  test("merged options: the request's maps over the defaults', the "
      'modalities once each, every other value replaced', () {
    const defaults = OpenAiChatOptions(
      logitBias: {'1': 1, '2': 2},
      metadata: {'a': '1'},
      outputModalities: ['text'],
      customHeaders: {'x-a': '1'},
      seed: 1,
      replayReasoningContent: true,
    );
    final merged = defaults.mergedWith(
      const OpenAiChatOptions(
        logitBias: {'2': 5},
        metadata: {'b': '2'},
        outputModalities: ['text', 'audio'],
        customHeaders: {'x-b': '2'},
        seed: 2,
      ),
    );
    expect(merged.logitBias, {'1': 1, '2': 5});
    expect(merged.metadata, {'a': '1', 'b': '2'});
    expect(merged.outputModalities, ['text', 'audio']);
    expect(merged.customHeaders, {'x-a': '1', 'x-b': '2'});
    expect(merged.seed, 2);
    expect(merged.replayReasoningContent, isTrue);
  });

  group('Microsoft Foundry and GitHub Models', () {
    const endpoint = 'https://neon-books.openai.azure.com';

    test("a deployment's path with api-version, the key as api-key; the "
        'deployment name as the path and the model', () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          '$endpoint/openai/deployments/gpt-5-mini/'
          'chat/completions?api-version=2024-10-21',
        ).respond(
          200,
          json: _completion(),
        )
        ..when(
          HttpMethod.post,
          '$endpoint/openai/deployments/books/'
          'chat/completions?api-version=2025-04-01-preview',
        ).respond(
          200,
          json: _completion(),
        )
        ..when(
          HttpMethod.post,
          '$endpoint/openai/deployments/gpt-5-mini/'
          'chat/completions?api-version=2024-10-21',
        ).respondEvents([
          _chunk({'content': 'Ok'}, finishReason: 'stop'),
          const ServerSentEvent<Object?>('[DONE]'),
        ]);
      await _runner(server, [
        'spring.ai.openai.base-url=$endpoint/',
        'spring.ai.openai.api-key=az-key',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        await context.getBean<OpenAiChatModel>().call(Prompt.text('x'));
        final request = server.lastRequest;
        expect(
          request.url.toString(),
          '$endpoint/openai/deployments/gpt-5-mini/chat/completions'
          '?api-version=2024-10-21',
        );
        expect(request.headers['api-key'], 'az-key');
        expect(request.headers['authorization'], isNull);
        expect(_json(request)['model'], 'gpt-5-mini');
        // A stream too.
        final streamed = await context
            .getBean<OpenAiChatModel>()
            .stream(Prompt.text('x'))
            .toList();
        expect(streamed.map((r) => r.text).join(), 'Ok');
        expect(server.lastRequest.headers['api-key'], 'az-key');
      });
      await _runner(server, [
        'spring.ai.openai.base-url=$endpoint',
        'spring.ai.openai.api-key=az-key',
        'spring.ai.openai.chat.microsoft-deployment-name=books',
        'spring.ai.openai.microsoft-foundry-service-version=2025-04-01-preview',
      ]).runAsync((context) async {
        await context.getBean<OpenAiChatModel>().call(Prompt.text('x'));
        final request = server.lastRequest;
        expect(
          request.url.toString(),
          '$endpoint/openai/deployments/books/chat/completions'
          '?api-version=2025-04-01-preview',
        );
        expect(_json(request)['model'], 'books');
      });
    });

    test("the v1 API (/openai/v1): the path as OpenAI's, no api-version "
        'unless set; detected by the flag; the key and address of the '
        'environment variables', () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          '$endpoint/openai/v1/chat/completions',
        ).respond(200, json: _completion());
      await const ApplicationContextRunner()
          .withAutoConfiguration(springBootAutoConfiguration)
          .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
          .withAutoConfiguration(springBootStarterAiOpenAiAutoConfiguration)
          .withAutoConfiguration(
            springBootStarterAiOpenAiCompletionsAutoConfiguration,
          )
          .withPropertyValues([
            'spring.ai.openai.microsoft-foundry=true',
            'spring.ai.openai.chat.model=books-deployment',
          ])
          .withSystemEnvironment({
            'AZURE_OPENAI_BASE_URL': '$endpoint/openai/v1',
            'OPENAI_BASE_URL': 'https://ignored.example/v1',
            'MICROSOFT_FOUNDRY_API_KEY': 'az-env',
            'OPENAI_API_KEY': 'sk-ignored',
          })
          .withBean<HttpTransport>(() => server)
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            await context.getBean<OpenAiChatModel>().call(Prompt.text('x'));
            final request = server.lastRequest;
            expect(
              request.url.toString(),
              '$endpoint/openai/v1/chat/completions',
            );
            expect(request.headers['api-key'], 'az-env');
            expect(_json(request)['model'], 'books-deployment');
          });
    });

    test('the Responses API on Microsoft Foundry: /openai/responses (no '
        'deployment in the path, the deployment the model) with its '
        'api-version', () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          '$endpoint/openai/responses?api-version=2025-04-01-preview',
        ).respond(
          200,
          json: {
            'id': 'resp_1',
            'object': 'response',
            'model': 'books',
            'status': 'completed',
            'output': [
              {
                'id': 'msg_1',
                'type': 'message',
                'role': 'assistant',
                'status': 'completed',
                'content': [
                  {
                    'type': 'output_text',
                    'text': 'Ok',
                    'annotations': <Object?>[],
                  },
                ],
              },
            ],
          },
        );
      await _runner(server, [
        'spring.ai.openai.chat.api=responses',
        'spring.ai.openai.base-url=$endpoint',
        'spring.ai.openai.responses.model=gpt-5-mini',
        'spring.ai.openai.microsoft-deployment-name=books',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final answer = await context.getBean<ChatModel>().call(
          Prompt.text('x'),
        );
        expect(answer.text, 'Ok');
        final request = server.lastRequest;
        expect(
          request.url.toString(),
          '$endpoint/openai/responses?api-version=2025-04-01-preview',
        );
        expect(request.headers['api-key'], 'sk-test');
        expect(_json(request)['model'], 'books');
      });
    });

    test('Microsoft Foundry without a base URL fails to start', () async {
      await _runner(MockHttpTransport(), [
        'spring.ai.openai.chat.microsoft-foundry=true',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains('Base URL must be provided for Microsoft Foundry'),
        );
      });
    });

    test('GitHub Models: its address, GITHUB_TOKEN as the bearer; an '
        "organization's address kept; the Responses API refused", () async {
      const github = 'https://models.github.ai/inference/chat/completions';
      const org = 'https://models.github.ai/inference/orgs/neon';
      final server = MockHttpTransport()
        ..when(HttpMethod.post, github).respond(200, json: _completion())
        ..when(
          HttpMethod.post,
          '$org/chat/completions',
        ).respond(200, json: _completion());
      ApplicationContextRunner runner(List<String> properties) =>
          const ApplicationContextRunner()
              .withAutoConfiguration(springBootAutoConfiguration)
              .withAutoConfiguration(
                springBootStarterRestclientAutoConfiguration,
              )
              .withAutoConfiguration(springBootStarterAiOpenAiAutoConfiguration)
              .withAutoConfiguration(
                springBootStarterAiOpenAiCompletionsAutoConfiguration,
              )
              .withAutoConfiguration(
                springBootStarterAiOpenAiResponsesAutoConfiguration,
              )
              .withPropertyValues([
                'spring.ai.openai.chat.model=openai/gpt-5-mini',
                'spring.ai.openai.responses.model=openai/gpt-5-mini',
                ...properties,
              ])
              .withSystemEnvironment({'GITHUB_TOKEN': 'ghp-env'})
              .withBean<HttpTransport>(() => server);
      await runner([
        'spring.ai.openai.git-hub-models=true',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        await context.getBean<OpenAiChatModel>().call(Prompt.text('x'));
        expect(server.lastRequest.url.toString(), github);
        expect(server.lastRequest.headers['authorization'], 'Bearer ghp-env');
      });
      await runner(['spring.ai.openai.base-url=$org']).runAsync((
        context,
      ) async {
        await context.getBean<OpenAiChatModel>().call(Prompt.text('x'));
        expect(server.lastRequest.url.toString(), '$org/chat/completions');
      });
      await runner([
        'spring.ai.openai.base-url=https://models.github.ai/inference',
        'spring.ai.openai.chat.api=responses',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains('GitHub Models does not support the OpenAI Responses API'),
        );
      });
    });
  });
}
