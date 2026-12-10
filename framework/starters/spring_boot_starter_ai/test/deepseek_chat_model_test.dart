// DeepSeek's chat model on the wire: the JSON of the request the mock
// transport gets (messages, images, reasoning_content sent back, tools,
// thinking, the tool choice, headers), its answer in OpenAI's format read
// back (reasoning_content a ReasoningPart, DeepSeek's own fields ignored
// even with fail-on-unknown-properties), a tool round trip through a
// ChatClient, entity<T>() from the prompt's instructions, a streamed
// answer ending at `[DONE]`, a chat prefix completion on /beta, the
// options DeepSeek lacks dropped with one warning, failures (a successful
// answer that carries an error, lacks its choices or has none), the
// properties and the build switch.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_mapping.dart'
    show openAiUsage;
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/tools_app.dart';
import 'spring_gen/app/tools_app.spring.dart';
import 'support/package_files.dart';

const _url = 'https://api.deepseek.com/chat/completions';
const _beta = 'https://api.deepseek.com/beta/chat/completions';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiDeepSeekAutoConfiguration)
    .withPropertyValues([
      'spring.ai.deepseek.api-key=ds-test',
      'spring.ai.deepseek.chat.model=deepseek-flash',
      // Fields this version does not know are left, not a failure.
      'spring.json.deserialization.fail-on-unknown-properties=true',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

Map<String, Object?> _json(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

List<HttpRequest> _posts(MockHttpTransport server) => [
  for (final request in server.requests)
    if (request.method == HttpMethod.post) request,
];

Map<String, Object?> _completion({
  Map<String, Object?> message = const {'role': 'assistant', 'content': 'Ok'},
  String finishReason = 'stop',
}) => {
  'id': 'ds-1',
  'object': 'chat.completion',
  'created': 1764320000,
  'model': 'deepseek-flash',
  'system_fingerprint': 'fp_1',
  'choices': [
    {
      'index': 0,
      'message': message,
      'finish_reason': finishReason,
      'logprobs': null,
    },
  ],
  'usage': {
    'prompt_tokens': 120,
    'completion_tokens': 7,
    'total_tokens': 127,
    'prompt_cache_hit_tokens': 100,
    'prompt_cache_miss_tokens': 20,
    'prompt_tokens_details': {'cached_tokens': 100},
    'completion_tokens_details': {'reasoning_tokens': 5},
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

// The test application's scan has every provider's chat model: DeepSeek's
// is the main one here.
final _deepSeekMain = BeanModule('deepSeekMain', [
  BeanDefinition<ChatModel>(
    name: 'mainChatModel',
    types: const [ChatModel],
    primary: true,
    source: 'deepseek_chat_model_test',
    create: (r) => r.dependency<DeepSeekChatModel>(),
  ),
]);

ServerSentEvent<Object?> _chunk(
  Map<String, Object?> delta, {
  String? finishReason,
  Map<String, Object?>? usage,
}) => ServerSentEvent<Object?>({
  'id': 'ds-s',
  'object': 'chat.completion.chunk',
  'created': 1764320000,
  'model': 'deepseek-flash',
  'system_fingerprint': 'fp_1',
  'choices': [
    {
      'index': 0,
      'delta': delta,
      'logprobs': null,
      'finish_reason': finishReason,
    },
  ],
  'usage': usage,
});

void main() {
  final logs = captureLogs();

  test('the request: system, images, reasoning_content sent back, tool '
      'calls and results, tools, thinking, the tool choice; the answer '
      'read back', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(
          message: {
            'role': 'assistant',
            'content': 'Dune.',
            'reasoning_content': 'Dune fits.',
            'tool_calls': [
              {
                'index': 0,
                'id': 'call_2',
                'type': 'function',
                'function': {'name': 'findBooks', 'arguments': '{"q":"dune"}'},
              },
            ],
            'annotations': <Object?>[],
            'title': null,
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
              const ReasoningPart('Let me look.'),
              const ReasoningPart(
                'not sent',
                payload: OpaquePayload('anthropic', {'signature': 'x'}),
              ),
              const TextPart('Looking.'),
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
            'And this cover?',
            media: [
              Media.png([1, 2, 3]),
            ],
          )
          .options(
            DeepSeekChatOptions(
              maxTokens: 512,
              stopSequences: const ['END'],
              thinking: DeepSeekThinking.disabled,
              temperature: 0.2,
              toolChoice: DeepSeekToolChoice.function('findBooks'),
            ),
          )
          .tools([_FindBooks()])
          .advisors(
            [],
            params: {AdvisorParams.toolCallingAdvisorAutoRegister: false},
          )
          .call()
          .chatResponse();

      final request = server.lastRequest;
      expect(request.headers['authorization'], 'Bearer ds-test');
      expect(request.headers['accept'], 'application/json');
      expect(_json(request), {
        'model': 'deepseek-flash',
        'messages': [
          {'role': 'system', 'content': 'You recommend books.'},
          {'role': 'user', 'content': 'Something?'},
          {
            'role': 'assistant',
            'content': 'Looking.',
            'tool_calls': [
              {
                'id': 'call_1',
                'type': 'function',
                'function': {'name': 'findBooks', 'arguments': '{"q":"space"}'},
              },
            ],
            'reasoning_content': 'Let me look.',
          },
          {'role': 'tool', 'content': '[]', 'tool_call_id': 'call_1'},
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': 'And this cover?'},
              {
                'type': 'image_url',
                'image_url': {
                  'url': 'data:image/png;base64,${base64Encode([1, 2, 3])}',
                },
              },
            ],
          },
        ],
        'max_tokens': 512,
        'stop': ['END'],
        'temperature': 0.2,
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
        'tool_choice': {
          'type': 'function',
          'function': {'name': 'findBooks'},
        },
        'thinking': {'type': 'disabled'},
      });
      expect(logs.atLevel(SpringLogLevel.warning), isEmpty);

      final output = response!.result!.output;
      expect(output.parts.first, isA<ReasoningPart>());
      expect(output.reasoning, 'Dune fits.');
      expect(output.text, 'Dune.');
      expect(output.toolCalls.single.arguments, '{"q":"dune"}');
      expect(response.result!.metadata.category, FinishReasonCategory.toolCall);
      expect(response.metadata.id, 'ds-1');
      expect(response.metadata.usage.promptTokens, 120);
      expect(response.metadata.usage.cacheReadInputTokens, 100);
      expect(response.metadata.usage.completionTokens, 7);
    });
  });

  test('a tool round trip through a ChatClient: the reasoning goes back '
      'as reasoning_content with the call, as DeepSeek needs', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(
          message: {
            'role': 'assistant',
            'content': '',
            'reasoning_content': 'A search first.',
            'tool_calls': [
              {
                'index': 0,
                'id': 'call_1',
                'type': 'function',
                'function': {'name': 'findBooks', 'arguments': '{"q":"dune"}'},
              },
            ],
          },
          finishReason: 'tool_calls',
        ),
      )
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(
          message: {
            'role': 'assistant',
            'content': 'Dune is in.',
            'reasoning_content': 'Found it.',
          },
        ),
      );
    await _runner(server).runAsync((context) async {
      final response = await context
          .getBean<ChatClientBuilder>()
          .build()
          .prompt('A book?')
          .tools([_FindBooks()])
          .call()
          .chatResponse();

      expect(response!.text, 'Dune is in.');
      expect(response.result!.output.reasoning, 'Found it.');
      expect(response.metadata.usage.totalTokens, 254);
      final posts = _posts(server);
      expect(posts, hasLength(2));
      expect(_json(posts.last)['messages'], [
        {'role': 'user', 'content': 'A book?'},
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {
              'id': 'call_1',
              'type': 'function',
              'function': {'name': 'findBooks', 'arguments': '{"q":"dune"}'},
            },
          ],
          'reasoning_content': 'A search first.',
        },
        {'role': 'tool', 'content': '[]', 'tool_call_id': 'call_1'},
      ]);
    });
  });

  test('entity<T>(): no JSON Schema on DeepSeek, so the prompt asks for '
      'the JSON; JSON mode from the properties', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(
          message: {
            'role': 'assistant',
            'content': '{"isbn":"978-0","title":"Dune"}',
          },
        ),
      );
    await _runner(server, [
          'spring.ai.deepseek.chat.response-format.type=json_object',
        ])
        .withUserConfiguration($application)
        .withUserConfiguration(_deepSeekMain)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final chat = context.getBean<ChatClientBuilder>().build();
          final book = await chat.prompt('A book').call().entity<Book>();
          expect(book.title, 'Dune');
          final json = _json(server.lastRequest);
          expect(json['response_format'], {'type': 'json_object'});
          final user = (json['messages']! as List).last as Map;
          expect(user['content'], contains('A book'));
          expect(user['content'], contains('"title"'));
        });
  });

  test('a streamed answer: reasoning and text as they come, a tool call '
      'in pieces then whole, the usage, one request', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respondEvents([
        _chunk({'role': 'assistant', 'content': null, 'reasoning_content': ''}),
        _chunk({'reasoning_content': 'Dune '}),
        _chunk({'reasoning_content': 'fits.'}),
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
        _chunk(
          {'content': ''},
          finishReason: 'tool_calls',
          usage: {
            'prompt_tokens': 12,
            'completion_tokens': 30,
            'total_tokens': 42,
            'prompt_cache_hit_tokens': 0,
            'prompt_cache_miss_tokens': 12,
          },
        ),
        const ServerSentEvent<Object?>('[DONE]'),
      ]);
    await _runner(server).runAsync((context) async {
      final model = context.getBean<DeepSeekChatModel>();
      final responses = await model.stream(Prompt.text('A book?')).toList();
      expect(_json(server.lastRequest)['stream'], isTrue);
      expect(server.lastRequest.headers['accept'], 'text/event-stream');
      expect(_posts(server), hasLength(1));
      expect(responses.map((r) => r.text).where((t) => t.isNotEmpty), [
        'Du',
        'ne',
      ]);
      final whole = await MessageAggregator.aggregate(
        Stream.fromIterable(responses),
      );
      expect(whole.result!.output.reasoning, 'Dune fits.');
      expect(whole.text, 'Dune');
      final call = whole.result!.output.toolCalls.single;
      expect(call.id, 'call_s');
      expect(call.arguments, '{"q":"dune"}');
      expect(whole.result!.metadata.category, FinishReasonCategory.toolCall);
      expect(whole.metadata.usage.promptTokens, 12);
      expect(whole.metadata.usage.completionTokens, 30);
    });
  });

  test('a prefix completion: the last assistant message, flagged, is a '
      'prefix sent to /beta, also streamed', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _beta).respond(
        200,
        json: _completion(
          message: {'role': 'assistant', 'content': '\n    return 42\n```'},
        ),
      )
      ..when(HttpMethod.post, _beta).respondEvents([
        _chunk({'content': ' 42'}, finishReason: 'stop'),
        const ServerSentEvent<Object?>('[DONE]'),
      ])
      ..when(HttpMethod.post, _url).respond(200, json: _completion());
    final prompt = Prompt([
      UserMessage('Write a function answer().'),
      AssistantMessage.text(
        '```python\ndef answer():',
        metadata: {DeepSeekChatModel.prefixMetadataKey: true},
      ),
    ]);
    await _runner(server).runAsync((context) async {
      final model = context.getBean<DeepSeekChatModel>();
      final response = await model.call(prompt);
      expect(response.text, '\n    return 42\n```');
      expect(server.lastRequest.url.toString(), _beta);
      expect((_json(server.lastRequest)['messages']! as List).last, {
        'role': 'assistant',
        'content': '```python\ndef answer():',
        'prefix': true,
      });

      final streamed = await model.stream(prompt).toList();
      expect(streamed.map((r) => r.text).join(), ' 42');
      expect(server.lastRequest.url.toString(), _beta);

      await model.call(
        Prompt([
          AssistantMessage.text(
            'Earlier.',
            metadata: {DeepSeekChatModel.prefixMetadataKey: true},
          ),
          UserMessage('Now?'),
        ]),
      );
      expect(server.lastRequest.url.toString(), _url);
      expect(
        ((_json(server.lastRequest)['messages']! as List).first as Map)
            .containsKey('prefix'),
        isFalse,
      );
    });
  });

  test('the penalties and topK are dropped with one warning; temperature in '
      'thinking mode is sent with one warning', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _completion());
    await _runner(server).runAsync((context) async {
      final model = context.getBean<DeepSeekChatModel>();
      const options = ChatOptions(
        frequencyPenalty: 0.5,
        presencePenalty: 0.5,
        topK: 40,
        temperature: 0.7,
      );
      await model.call(Prompt.text('x', options: options));
      await model.call(Prompt.text('x', options: options));
      final json = _json(server.lastRequest);
      expect(json.containsKey('frequency_penalty'), isFalse);
      expect(json.containsKey('presence_penalty'), isFalse);
      expect(json.containsKey('top_k'), isFalse);
      expect(json['temperature'], 0.7);
      final warnings = [
        for (final record in logs.atLevel(SpringLogLevel.warning))
          record.message,
      ];
      expect(warnings, hasLength(2));
      expect(warnings.first, contains('frequencyPenalty, presencePenalty'));
      expect(warnings.last, contains('thinking mode'));

      await model.call(
        Prompt.text(
          'x',
          options: const DeepSeekChatOptions(
            reasoningEffort: 'none',
            temperature: 0.7,
          ),
        ),
      );
      expect(logs.atLevel(SpringLogLevel.warning), hasLength(2));
    });
  });

  test("an error status fails the call and the stream with Spring AI's "
      'exception; a 5xx call is tried again', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        503,
        json: {
          'error': {
            'message': 'Server overloaded',
            'type': 'service_unavailable_error',
            'param': null,
            'code': 'service_unavailable',
          },
        },
      );
    await _runner(server, [
      'spring.ai.retry.max-attempts=2',
      'spring.ai.retry.backoff.initial-interval=1ms',
      'spring.ai.retry.backoff.multiplier=1',
    ]).runAsync((context) async {
      final model = context.getBean<DeepSeekChatModel>();
      await expectLater(
        model.call(Prompt.text('x')),
        throwsA(
          isA<TransientAiException>().having(
            (e) => (e.cause! as RestClientResponseException).statusCode.value,
            'status',
            503,
          ),
        ),
      );
      expect(server.requests, hasLength(3));
      await expectLater(
        model.stream(Prompt.text('x')).toList(),
        throwsA(isA<TransientAiException>()),
      );
      expect(server.requests, hasLength(4));
    });
  });

  test('a successful answer that carries an error fails the call as a '
      'streamed error does: sent once, or tried again as its status would '
      'be for a server error', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'error': {'message': 'quota'},
        },
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<DeepSeekChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'error: quota',
          ),
        ),
      );
      expect(_posts(server), hasLength(1));
    });
    final busy = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'error': {'message': 'Server busy', 'code': 'server_error'},
        },
      );
    await _runner(busy, [
      'spring.ai.retry.max-attempts=2',
      'spring.ai.retry.backoff.initial-interval=1ms',
      'spring.ai.retry.backoff.multiplier=1',
    ]).runAsync((context) async {
      await expectLater(
        context.getBean<DeepSeekChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<TransientAiException>().having(
            (e) => e.message,
            'message',
            'server_error: Server busy',
          ),
        ),
      );
      expect(_posts(busy), hasLength(3));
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
        context.getBean<DeepSeekChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'The DeepSeek chat completion answered 200 without choices '
                '(content type [application/json], 2 bytes)',
          ),
        ),
      );
      expect(_posts(server), hasLength(1));
    });
    final marked = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: {'id': 'ds-marker-7f3a'});
    await _runner(marked).runAsync((context) async {
      await expectLater(
        context.getBean<DeepSeekChatModel>().call(Prompt.text('x')),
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

  test('choices there and empty: a response without generations, with the '
      "answer's metadata, and one warning, as Spring AI maps it", () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: {..._completion(), 'choices': <Object?>[]});
    await _runner(server).runAsync((context) async {
      final response = await context.getBean<DeepSeekChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.results, isEmpty);
      expect(response.metadata.id, 'ds-1');
      expect(response.metadata.usage.totalTokens, 127);
      expect(logs.atLevel(SpringLogLevel.warning), [
        isA<SpringLogRecord>().having(
          (r) => r.message,
          'message',
          'No choices returned for the DeepSeek chat completion of '
              'deepseek-flash',
        ),
      ]);
    });
  });

  test('the log probabilities asked for and read back; tools of the '
      "application's own, replaced by the callbacks' tools", () async {
    const logprobs = {
      'content': [
        {
          'token': 'Ok',
          'logprob': -0.01,
          'bytes': [79, 107],
          'top_logprobs': [
            {'token': 'Ok', 'logprob': -0.01, 'bytes': null},
          ],
        },
      ],
    };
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
              'logprobs': logprobs,
            },
          ],
        },
      );
    const ownTool = OpenAiTool(
      function: OpenAiFunction(
        name: 'lookUp',
        description: 'Looks up a word',
        parameters: {'type': 'object'},
        strict: true,
      ),
    );
    const promptTool = OpenAiTool(
      function: OpenAiFunction(
        name: 'spell',
        description: 'Spells a word',
        parameters: {'type': 'object'},
      ),
    );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<DeepSeekChatModel>();
      final response = await model.call(
        Prompt.text(
          'x',
          options: const DeepSeekChatOptions(
            logprobs: true,
            topLogprobs: 1,
            tools: [ownTool],
          ),
        ),
      );
      final json = _json(server.lastRequest);
      expect(json['logprobs'], isTrue);
      expect(json['top_logprobs'], 1);
      expect(json['tools'], [
        {
          'type': 'function',
          'function': {
            'name': 'lookUp',
            'description': 'Looks up a word',
            'parameters': {'type': 'object'},
            'strict': true,
          },
        },
      ]);
      expect(response.result!.metadata.values['logprobs'], isNotNull);

      const base = DeepSeekChatOptions(tools: [ownTool]);
      final merged = base.mergedWith(
        const DeepSeekChatOptions(tools: [promptTool]),
      );
      expect(
        [for (final tool in merged.tools!) tool.function.name],
        [
          'lookUp',
          'spell',
        ],
      );

      await model.call(
        Prompt.text(
          'x',
          options: DeepSeekChatOptions(
            tools: const [ownTool],
            toolCallbacks: [_FindBooks()],
          ),
        ),
      );
      final tools = _json(server.lastRequest)['tools']! as List;
      expect(
        [
          for (final tool in tools) ((tool as Map)['function'] as Map)['name'],
        ],
        ['findBooks'],
      );
    });
  });

  test('the paths of chat.completions-path and beta-prefix-path, after '
      "the base URL's own path", () async {
    const chat = 'spring.ai.deepseek.chat';
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://gateway.example/deepseek/v1/chat/completions',
      ).respond(200, json: _completion())
      ..when(
        HttpMethod.post,
        'https://gateway.example/deepseek/v1-beta/v1/chat/completions',
      ).respond(200, json: _completion());
    await _runner(server, [
      'spring.ai.deepseek.base-url=https://gateway.example/deepseek',
      '$chat.completions-path=/v1/chat/completions',
      '$chat.beta-prefix-path=/v1-beta',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final model = context.getBean<ChatModel>();
      await model.call(Prompt.text('x'));
      expect(
        '${server.lastRequest.url}',
        'https://gateway.example/deepseek/v1/chat/completions',
      );
      await model.call(
        Prompt([
          UserMessage('Write it'),
          AssistantMessage.text(
            'def',
            metadata: {DeepSeekChatModel.prefixMetadataKey: true},
          ),
        ]),
      );
      expect(
        '${server.lastRequest.url}',
        'https://gateway.example/deepseek/v1-beta/v1/chat/completions',
      );
      expect(server.lastRequest.headers['authorization'], 'Bearer ds-test');
    });
    final properties = DeepSeekProperties();
    expect(properties.chat.completionsPath, '/chat/completions');
    expect(properties.chat.betaPrefixPath, '/beta');
  });

  test("the properties: the chat model's own base URL and key over the "
      'common ones, thinking, the effort, the format', () async {
    const chat = 'spring.ai.deepseek.chat';
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://deepseek.example/chat/completions',
      ).respond(200, json: _completion());
    await _runner(server, [
      'spring.ai.deepseek.base-url=https://other.example',
      '$chat.base-url=https://deepseek.example',
      '$chat.api-key=ds-chat',
      '$chat.model=deepseek-v4-pro',
      '$chat.max-tokens=256',
      '$chat.top-p=0.95',
      '$chat.stop=END,STOP',
      '$chat.thinking.type=enabled',
      '$chat.reasoning-effort=max',
      '$chat.response-format.type=text',
      '$chat.logprobs=true',
      '$chat.top-logprobs=3',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      await context.getBean<ChatModel>().call(Prompt.text('x'));
      expect(server.lastRequest.headers['authorization'], 'Bearer ds-chat');
      expect(_json(server.lastRequest), {
        'model': 'deepseek-v4-pro',
        'messages': [
          {'role': 'user', 'content': 'x'},
        ],
        'max_tokens': 256,
        'response_format': {'type': 'text'},
        'stop': ['END', 'STOP'],
        'top_p': 0.95,
        'logprobs': true,
        'top_logprobs': 3,
        'thinking': {'type': 'enabled'},
        'reasoning_effort': 'max',
      });
    });
  });

  test('the tool choice of the properties: sent with tools, not without; '
      'another value stops the start', () async {
    const chat = 'spring.ai.deepseek.chat';
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://api.deepseek.com/chat/completions',
      ).respond(200, json: _completion());
    await _runner(server, [
      '$chat.model=deepseek-v4-pro',
      '$chat.tool-choice=required',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final chatModel = context.getBean<ChatModel>();
      await chatModel.call(Prompt.text('x'));
      expect(_json(server.lastRequest), isNot(contains('tool_choice')));
      await ChatClient.create(chatModel)
          .prompt('Find a book')
          .tools([_FindBooks()])
          .advisors(
            [],
            params: {AdvisorParams.toolCallingAdvisorAutoRegister: false},
          )
          .call()
          .chatResponse();
      expect(_json(server.lastRequest)['tool_choice'], 'required');
    });
    await _runner(server, [
      '$chat.model=deepseek-v4-pro',
      '$chat.tool-choice=sometimes',
    ]).runAsync((context) async {
      expect(
        '${context.startupFailure}',
        contains('is auto, none or required'),
      );
    });
  });

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiDeepSeekAutoConfiguration)
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<DeepSeekChatModel>().call(Prompt.text('x')),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.deepseek.chat.model'),
              ),
            ),
          );
        });
  });

  test('the build switch: spring.ai.model.chat names deepseek, never when '
      'missing', () {
    final source = File(inPackage('lib/spring_auto_configuration.dart'))
        .readAsStringSync();
    final declaration = RegExp(
      r'final BeanModule\s+springBootStarterAiDeepSeekAutoConfiguration\b',
    ).firstMatch(source)!;
    final annotation = source.substring(
      source.lastIndexOf('@AutoConfigurationModule(', declaration.start),
      declaration.start,
    );
    expect(
      annotation,
      allOf(
        contains("'spring.ai.model.chat'"),
        contains("'deepseek'"),
        contains('whenMissing: BuildInclusion.never'),
      ),
    );
  });

  test("DeepSeek's cache hits count when only prompt_cache_hit_tokens "
      'says so', () {
    final usage = openAiUsage(
      const OpenAiUsage(
        promptTokens: 120,
        completionTokens: 7,
        promptCacheHitTokens: 96,
        promptCacheMissTokens: 24,
      ),
    );
    expect(usage.cacheReadInputTokens, 96);
  });
}
