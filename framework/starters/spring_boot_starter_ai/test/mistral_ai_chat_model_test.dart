// Mistral AI's chat model on the wire: the JSON of the request the mock
// transport gets (messages, images and documents, thinking sent back with
// its signature, a reference chunk as it came, tools, options, headers),
// the answer's chunks read back as message parts, a tool round trip
// through a ChatClient, the provider's structured output, a streamed
// answer ending at `[DONE]`, failures (a successful answer that carries
// an error, lacks its choices or has none), the properties and the build
// switches.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/tools_app.dart';
import 'spring_gen/app/tools_app.spring.dart';
import 'support/package_files.dart';

const _url = 'https://api.mistral.ai/v1/chat/completions';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiMistralAiAutoConfiguration)
    .withPropertyValues([
      'spring.ai.mistralai.api-key=mk-test',
      'spring.ai.mistralai.chat.model=mistral-medium-3-5',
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

const _thinking = <String, Object?>{
  'type': 'thinking',
  'thinking': [
    {'type': 'text', 'text': 'Dune fits.'},
  ],
  'signature': 'sig-2',
};

const _reference = <String, Object?>{
  'type': 'reference',
  'reference_ids': [1, 'doc-2'],
};

Map<String, Object?> _completion({
  Object? content = 'Ok',
  List<Object?>? toolCalls,
  String finishReason = 'stop',
}) => {
  'id': 'cmpl-1',
  'object': 'chat.completion',
  'model': 'mistral-medium-3-5',
  'created': 1764320000,
  'choices': [
    {
      'index': 0,
      'message': {
        'role': 'assistant',
        'content': content,
        'tool_calls': toolCalls,
        'prefix': false,
      },
      'finish_reason': finishReason,
      'logprobs': null,
    },
  ],
  'usage': {
    'prompt_tokens': 120,
    'completion_tokens': 7,
    'total_tokens': 127,
    'prompt_audio_seconds': null,
    'prompt_tokens_details': {'cached_tokens': 100, 'audio_tokens': 0},
    'service_tier': 'standard',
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

// The test application's scan has every provider's chat model: Mistral's
// is the main one here.
final _mistralMain = BeanModule('mistralAiMain', [
  BeanDefinition<ChatModel>(
    name: 'mainChatModel',
    types: const [ChatModel],
    primary: true,
    source: 'mistral_ai_chat_model_test',
    create: (r) => r.dependency<MistralAiChatModel>(),
  ),
]);

ServerSentEvent<Object?> _chunk(
  Map<String, Object?> delta, {
  String? finishReason,
  Map<String, Object?>? usage,
}) => ServerSentEvent<Object?>({
  'id': 'cmpl-s',
  'object': 'chat.completion.chunk',
  'created': 1764320000,
  'model': 'mistral-medium-3-5',
  'choices': [
    {'index': 0, 'delta': delta, 'finish_reason': finishReason},
  ],
  'usage': ?usage,
});

void main() {
  final logs = captureLogs();

  test('the request: system, images and documents, thinking sent back '
      'with its signature, a reference as it came, tools, options; the '
      'chunks read back', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(
          content: [
            _thinking,
            {'type': 'text', 'text': 'Dune.'},
            _reference,
          ],
          toolCalls: [
            {
              'id': 'call_2',
              'type': 'function',
              'function': {'name': 'findBooks', 'arguments': '{"q":"dune"}'},
              'index': 0,
            },
          ],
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
              const ReasoningPart(
                'Let me look.',
                payload: OpaquePayload('mistral', {'signature': 'sig-1'}),
              ),
              const ReasoningPart(
                'not sent',
                payload: OpaquePayload('anthropic', {'signature': 'x'}),
              ),
              const ReasoningPart('nor this'),
              const TextPart('Looking.'),
              const UnknownPart(
                'reference',
                OpaquePayload('mistral', _reference),
              ),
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
            'And these?',
            media: [
              Media.png([1, 2, 3]),
              Media.uri(
                'application/pdf',
                Uri.parse('https://files.example/dune.pdf'),
                name: 'dune.pdf',
              ),
            ],
          )
          .options(
            const MistralAiChatOptions(
              maxTokens: 512,
              temperature: 0.2,
              topK: 40,
              stopSequences: ['END'],
              safePrompt: true,
              randomSeed: 42,
              toolChoice: MistralAiToolChoice.any,
              reasoningEffort: 'high',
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
      expect(request.headers['authorization'], 'Bearer mk-test');
      expect(request.headers['accept'], 'application/json');
      expect(_json(request), {
        'model': 'mistral-medium-3-5',
        'messages': [
          {'role': 'system', 'content': 'You recommend books.'},
          {'role': 'user', 'content': 'Something?'},
          {
            'role': 'assistant',
            'content': [
              {
                'type': 'thinking',
                'thinking': [
                  {'type': 'text', 'text': 'Let me look.'},
                ],
                'signature': 'sig-1',
              },
              {'type': 'text', 'text': 'Looking.'},
              _reference,
            ],
            'tool_calls': [
              {
                'id': 'call_1',
                'type': 'function',
                'function': {'name': 'findBooks', 'arguments': '{"q":"space"}'},
              },
            ],
          },
          {
            'role': 'tool',
            'content': '[]',
            'name': 'findBooks',
            'tool_call_id': 'call_1',
          },
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': 'And these?'},
              {
                'type': 'image_url',
                'image_url': {
                  'url': 'data:image/png;base64,${base64Encode([1, 2, 3])}',
                },
              },
              {
                'type': 'document_url',
                'document_url': 'https://files.example/dune.pdf',
                'document_name': 'dune.pdf',
              },
            ],
          },
        ],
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
            },
          },
        ],
        'tool_choice': 'any',
        'temperature': 0.2,
        'max_tokens': 512,
        'safe_prompt': true,
        'stop': ['END'],
        'reasoning_effort': 'high',
        'random_seed': 42,
      });

      final output = response!.result!.output;
      final reasoning = output.parts.first as ReasoningPart;
      expect(reasoning.text, 'Dune fits.');
      expect(reasoning.payload!.provider, 'mistral');
      expect(reasoning.payload!.value, {'signature': 'sig-2'});
      expect(output.text, 'Dune.');
      final unknown = output.parts[2] as UnknownPart;
      expect(unknown.type, 'reference');
      expect(unknown.payload.value, _reference);
      expect(output.toolCalls.single.arguments, '{"q":"dune"}');
      expect(response.result!.metadata.category, FinishReasonCategory.toolCall);
      expect(response.metadata.id, 'cmpl-1');
      expect(response.metadata.usage.promptTokens, 120);
      expect(response.metadata.usage.cacheReadInputTokens, 100);
      expect(response.metadata.usage.completionTokens, 7);
      expect(response.metadata.values['created'], 1764320000);
    });
  });

  test('topK is not sent, with one warning: Mistral has no top_k', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _completion());
    await _runner(server).runAsync((context) async {
      final model = context.getBean<MistralAiChatModel>();
      const options = MistralAiChatOptions(topK: 40, topP: 0.5);
      await model.call(Prompt.text('x', options: options));
      await model.call(Prompt.text('x', options: options));
      final json = _json(server.lastRequest);
      expect(json.containsKey('top_k'), isFalse);
      expect(json['top_p'], 0.5);
      final warnings = logs.atLevel(SpringLogLevel.warning);
      expect(warnings, hasLength(1));
      expect(warnings.single.message, contains('top_k'));
    });
  });

  test("tools of the application's own: sent without callbacks, a "
      "prompt's added to the default ones, the callbacks' tools over "
      'them; from the properties too', () async {
    const chat = 'spring.ai.mistralai.chat';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _completion());
    const promptTool = MistralAiTool(
      function: MistralAiFunction(
        name: 'spell',
        description: 'Spells a word',
        parameters: {'type': 'object'},
      ),
    );
    const schema = '{"type":"object","properties":{"word":{"type":"string"}}}';
    await _runner(server, [
      '$chat.tools[0].function.name=lookUp',
      '$chat.tools[0].function.description=Looks up a word',
      '$chat.tools[0].function.json-schema=$schema',
      '$chat.tools[1].type=function',
      '$chat.tools[1].function.name=define',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final model = context.getBean<MistralAiChatModel>();
      await model.call(Prompt.text('x'));
      expect(_json(server.lastRequest)['tools'], [
        {
          'type': 'function',
          'function': {
            'name': 'lookUp',
            'description': 'Looks up a word',
            'parameters': {
              'type': 'object',
              'properties': {
                'word': {'type': 'string'},
              },
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'define',
            'description': '',
            'parameters': {'type': 'object', 'properties': <String, Object?>{}},
          },
        },
      ]);

      await model.call(
        Prompt.text(
          'x',
          options: const MistralAiChatOptions(tools: [promptTool]),
        ),
      );
      expect(
        [
          for (final tool in _json(server.lastRequest)['tools']! as List)
            ((tool as Map)['function'] as Map)['name'],
        ],
        ['lookUp', 'define', 'spell'],
      );

      await model.call(
        Prompt.text(
          'x',
          options: MistralAiChatOptions(toolCallbacks: [_FindBooks()]),
        ),
      );
      expect(
        [
          for (final tool in _json(server.lastRequest)['tools']! as List)
            ((tool as Map)['function'] as Map)['name'],
        ],
        ['findBooks'],
      );
    });

    await _runner(server, [
      '$chat.tools[0].function.description=No name',
    ]).runAsync((context) async {
      expect(
        '${context.startupFailure}',
        contains('spring.ai.mistralai.chat.tools has no function.name'),
      );
    });
  });

  test(
    'a document by its bytes is refused: Mistral takes its address',
    () async {
      final server = MockHttpTransport();
      await _runner(server).runAsync((context) async {
        expect(
          () => context.getBean<MistralAiChatModel>().call(
            Prompt([
              UserMessage(
                'x',
                media: [
                  Media.pdf([1]),
                ],
              ),
            ]),
          ),
          throwsArgumentError,
        );
        expect(server.requests, isEmpty);
      });
    },
  );

  test('a tool round trip through a ChatClient: the thinking and the call '
      'go back as they came, the result as a tool message', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _completion(
          content: [_thinking],
          toolCalls: [
            {
              'id': 'call_1',
              'type': 'function',
              'function': {'name': 'findBooks', 'arguments': '{"q":"dune"}'},
              'index': 0,
            },
          ],
          finishReason: 'tool_calls',
        ),
      )
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: _completion(content: 'Dune is in.'));
    await _runner(server).runAsync((context) async {
      final response = await context
          .getBean<ChatClientBuilder>()
          .build()
          .prompt('A book?')
          .tools([_FindBooks()])
          .call()
          .chatResponse();

      expect(response!.text, 'Dune is in.');
      expect(
        response.result!.metadata.category,
        FinishReasonCategory.completed,
      );
      expect(response.metadata.usage.totalTokens, 254);
      final posts = _posts(server);
      expect(posts, hasLength(2));
      expect(_json(posts.last)['messages'], [
        {'role': 'user', 'content': 'A book?'},
        {
          'role': 'assistant',
          'content': [_thinking],
          'tool_calls': [
            {
              'id': 'call_1',
              'type': 'function',
              'function': {'name': 'findBooks', 'arguments': '{"q":"dune"}'},
            },
          ],
        },
        {
          'role': 'tool',
          'content': '[]',
          'name': 'findBooks',
          'tool_call_id': 'call_1',
        },
      ]);
    });
  });

  test(
    "the provider's structured output: entity<T>() sends a strict "
    'json_schema, the JSON read back; JSON mode from the properties',
    () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respond(
          200,
          json: _completion(content: '{"isbn":"978-0","title":"Dune"}'),
        );
      await _runner(server)
          .withUserConfiguration($application)
          .withUserConfiguration(_mistralMain)
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final chat = context.getBean<ChatClientBuilder>().build();
            final book = await chat
                .prompt('A book')
                .call()
                .entity<Book>(useProviderStructuredOutput: true);
            expect(book.title, 'Dune');
            final format =
                _json(server.lastRequest)['response_format']!
                    as Map<String, Object?>;
            expect(format['type'], 'json_schema');
            final schema = format['json_schema']! as Map<String, Object?>;
            expect(schema['name'], 'custom_schema');
            expect(schema['strict'], isTrue);
            expect(
              ((schema['schema']! as Map)['properties']! as Map).keys,
              ['isbn', 'title'],
            );
          });

      await _runner(server, [
        'spring.ai.mistralai.chat.response-format.type=json_object',
      ]).runAsync((context) async {
        await context.getBean<ChatModel>().call(Prompt.text('x'));
        expect(_json(server.lastRequest)['response_format'], {
          'type': 'json_object',
        });
      });
    },
  );

  test('a streamed answer: thinking and text as they come, the thinking '
      'closed with its signature, a tool call in pieces then whole, the '
      'usage, one request', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respondEvents([
        _chunk({'role': 'assistant', 'content': ''}),
        _chunk({
          'content': [
            {
              'type': 'thinking',
              'thinking': [
                {'type': 'text', 'text': 'Dune '},
              ],
            },
          ],
        }),
        _chunk({
          'content': [
            {
              'type': 'thinking',
              'thinking': [
                {'type': 'text', 'text': 'fits.'},
              ],
              'signature': 'sig-s',
            },
          ],
        }),
        _chunk({'content': 'Du'}),
        _chunk({
          'content': [
            {'type': 'text', 'text': 'ne'},
          ],
        }),
        _chunk({
          'tool_calls': [
            {
              'id': 'call_s',
              'type': 'function',
              'function': {'name': 'findBooks', 'arguments': '{"q":'},
              'index': 0,
            },
          ],
        }),
        _chunk({
          'tool_calls': [
            {
              'function': {'arguments': '"dune"}'},
              'index': 0,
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
          },
        ),
        const ServerSentEvent<Object?>('[DONE]'),
      ]);
    await _runner(server).runAsync((context) async {
      final model = context.getBean<MistralAiChatModel>();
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
      final reasoning = whole.result!.output.parts.first as ReasoningPart;
      expect(reasoning.text, 'Dune fits.');
      expect(reasoning.payload!.value, {'signature': 'sig-s'});
      expect(whole.text, 'Dune');
      final call = whole.result!.output.toolCalls.single;
      expect(call.id, 'call_s');
      expect(call.arguments, '{"q":"dune"}');
      expect(whole.result!.metadata.category, FinishReasonCategory.toolCall);
      expect(whole.metadata.id, 'cmpl-s');
      expect(whole.metadata.usage.promptTokens, 12);
      expect(whole.metadata.usage.completionTokens, 30);
    });
  });

  test('the ends: model_length is truncated, error is other; an error '
      "status fails the call and the stream with Spring AI's exception "
      '(a 4xx is not tried again)', () async {
    final ends = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: _completion(finishReason: 'model_length'))
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: _completion(finishReason: 'error'));
    await _runner(ends).runAsync((context) async {
      final model = context.getBean<MistralAiChatModel>();
      expect(
        (await model.call(Prompt.text('x'))).result!.metadata.category,
        FinishReasonCategory.truncated,
      );
      expect(
        (await model.call(Prompt.text('x'))).result!.metadata.category,
        FinishReasonCategory.other,
      );
    });

    final limited = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        429,
        json: {
          'object': 'error',
          'message': 'Requests rate limit exceeded',
          'type': 'rate_limited',
          'param': null,
          'code': '1300',
        },
      );
    await _runner(limited).runAsync((context) async {
      final model = context.getBean<MistralAiChatModel>();
      await expectLater(
        model.call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => (e.cause! as RestClientResponseException).statusCode.value,
            'status',
            429,
          ),
        ),
      );
      await expectLater(
        model.stream(Prompt.text('x')).toList(),
        throwsA(isA<NonTransientAiException>()),
      );
      expect(_posts(limited), hasLength(2));
    });
  });

  test('a successful answer or a chunk that carries an error fails the '
      'call or the stream, sent once', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'error': {'message': 'quota'},
        },
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<MistralAiChatModel>().call(Prompt.text('x')),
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
    final streamed = MockHttpTransport()
      ..when(HttpMethod.post, _url).respondEvents([
        _chunk({'role': 'assistant', 'content': 'Du'}),
        const ServerSentEvent<Object?>({
          'error': {'message': 'quota', 'code': 'quota_exceeded'},
        }),
      ]);
    await _runner(streamed).runAsync((context) async {
      await expectLater(
        context.getBean<MistralAiChatModel>().stream(Prompt.text('x')).toList(),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'quota_exceeded: quota',
          ),
        ),
      );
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
        context.getBean<MistralAiChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'The Mistral AI chat completion answered 200 without choices '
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
      ).respond(200, json: {'id': 'cmpl-marker-7f3a'});
    await _runner(marked).runAsync((context) async {
      await expectLater(
        context.getBean<MistralAiChatModel>().call(Prompt.text('x')),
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
      final response = await context.getBean<MistralAiChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.results, isEmpty);
      expect(response.metadata.id, 'cmpl-1');
      expect(response.metadata.usage.totalTokens, 127);
      expect(logs.atLevel(SpringLogLevel.warning), [
        isA<SpringLogRecord>().having(
          (r) => r.message,
          'message',
          'No choices returned for the Mistral AI chat completion of '
              'mistral-medium-3-5',
        ),
      ]);
    });
  });

  test(
    "the properties: the chat model's own base URL and key over the "
    "common ones, the chat options; Mistral's defaults for the rest",
    () async {
      const chat = 'spring.ai.mistralai.chat';
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          'https://api.eu.mistral.ai/v1/chat/completions',
        ).respond(200, json: _completion());
      await _runner(server, [
        'spring.ai.mistralai.base-url=https://api.us.mistral.ai',
        '$chat.base-url=https://api.eu.mistral.ai',
        '$chat.api-key=mk-chat',
        '$chat.model=magistral-medium-latest',
        '$chat.temperature=0.3',
        '$chat.top-p=0.9',
        '$chat.max-tokens=256',
        '$chat.safe-prompt=false',
        '$chat.random-seed=7',
        '$chat.stop=END,STOP',
        '$chat.frequency-penalty=0.5',
        '$chat.presence-penalty=0.25',
        '$chat.n=2',
        '$chat.tool-choice=NONE',
        '$chat.reasoning-effort=none',
        '$chat.response-format.schema={"type":"object"}',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final response = await context.getBean<ChatModel>().call(
          Prompt.text('x'),
        );
        expect(response.text, 'Ok');
        expect(server.lastRequest.headers['authorization'], 'Bearer mk-chat');
        expect(_json(server.lastRequest), {
          'model': 'magistral-medium-latest',
          'messages': [
            {'role': 'user', 'content': 'x'},
          ],
          'tool_choice': 'none',
          'temperature': 0.3,
          'top_p': 0.9,
          'max_tokens': 256,
          'n': 2,
          'presence_penalty': 0.25,
          'frequency_penalty': 0.5,
          'safe_prompt': false,
          'stop': ['END', 'STOP'],
          'reasoning_effort': 'none',
          'random_seed': 7,
          'response_format': {
            'type': 'json_schema',
            'json_schema': {
              'name': 'custom_schema',
              'schema': {'type': 'object'},
              'strict': true,
            },
          },
        });

        await context.getBean<ChatModel>().call(
          Prompt.text(
            'x',
            options: const MistralAiChatOptions(
              responseFormat: MistralAiResponseFormat.text(),
            ),
          ),
        );
        expect(
          (_json(server.lastRequest)['response_format']! as Map)['type'],
          'text',
          reason: "the prompt's format over the properties' schema",
        );
      });

      final plain = MockHttpTransport()
        ..when(HttpMethod.post, _url).respond(200, json: _completion());
      await _runner(plain).runAsync((context) async {
        await context.getBean<ChatModel>().call(Prompt.text('x'));
        expect(_json(plain.lastRequest), {
          'model': 'mistral-medium-3-5',
          'messages': [
            {'role': 'user', 'content': 'x'},
          ],
        });
      });
    },
  );

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiMistralAiAutoConfiguration)
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<MistralAiChatModel>().call(Prompt.text('x')),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.mistralai.chat.model'),
              ),
            ),
          );
        });
  });

  test('the build switches: chat by spring.ai.model.chat, embeddings by '
      'spring.ai.model.embedding, both mistral, never when missing', () {
    expect(
      _buildSwitch('springBootStarterAiMistralAiAutoConfiguration'),
      allOf(
        contains("'spring.ai.model.chat'"),
        contains("'mistral'"),
        contains('whenMissing: BuildInclusion.never'),
      ),
    );
    expect(
      _buildSwitch('springBootStarterAiMistralAiEmbeddingAutoConfiguration'),
      allOf(
        contains("'spring.ai.model.embedding'"),
        contains("'mistral'"),
        contains('whenMissing: BuildInclusion.never'),
      ),
    );
  });
}

// The `@AutoConfigurationModule` annotation of [module], as the starter
// writes it.
String _buildSwitch(String module) {
  final source = File(inPackage('lib/spring_auto_configuration.dart'))
      .readAsStringSync();
  final declaration = RegExp(
    'final BeanModule\\s+$module\\b',
  ).firstMatch(source);
  expect(declaration, isNotNull, reason: module);
  final annotation = source.lastIndexOf(
    '@AutoConfigurationModule(',
    declaration!.start,
  );
  return source.substring(annotation, declaration.start);
}
