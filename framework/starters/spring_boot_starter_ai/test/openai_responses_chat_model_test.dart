// OpenAI's chat model on the Responses API (spring.ai.openai.chat.api:
// responses, set from spring.ai.openai.responses.*), on the wire: the
// instructions and the input items of the request (messages, images and
// files, function calls and outputs, reasoning items sent back as they
// came), always stateless with the reasoning's encrypted content; tools,
// hosted tools, the tool choice, options and the text format; the output
// items read back as message parts; a streamed answer; failures, and a
// successful answer that carries an error, lacks its output or has none.
import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_responses_mapping.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _url = 'https://api.openai.com/v1/responses';

const _hosted = 'spring.ai.openai.responses.hosted-tools';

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
      'spring.ai.openai.chat.api=responses',
      'spring.ai.openai.responses.model=gpt-5-mini',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

Map<String, Object?> _json(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

const _reasoning = <String, Object?>{
  'id': 'rs_1',
  'type': 'reasoning',
  'summary': [
    {'type': 'summary_text', 'text': 'Dune fits.'},
  ],
  'encrypted_content': 'gAAAA-opaque',
};

const _webSearch = <String, Object?>{
  'id': 'ws_1',
  'type': 'web_search_call',
  'status': 'completed',
  'action': {'type': 'search', 'query': 'dune'},
};

const _answer = <String, Object?>{
  'id': 'resp_1',
  'object': 'response',
  'model': 'gpt-5-mini-2026-08-07',
  'status': 'completed',
  'output': [
    _reasoning,
    _webSearch,
    {
      'id': 'msg_1',
      'type': 'message',
      'role': 'assistant',
      'status': 'completed',
      'content': [
        {'type': 'output_text', 'text': 'Dune.', 'annotations': <Object?>[]},
      ],
    },
    {
      'id': 'fc_1',
      'type': 'function_call',
      'status': 'completed',
      'call_id': 'call_1',
      'name': 'findBooks',
      'arguments': '{"q":"dune"}',
    },
  ],
  'usage': {
    'input_tokens': 120,
    'input_tokens_details': {'cached_tokens': 100, 'cache_write_tokens': 0},
    'output_tokens': 30,
    'output_tokens_details': {'reasoning_tokens': 20},
    'total_tokens': 150,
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

ServerSentEvent<Object?> _event(Map<String, Object?> data) =>
    ServerSentEvent<Object?>(data, event: data['type']! as String);

void main() {
  final logs = captureLogs();

  test('the request: input items, tools, options, the text format; the '
      'output items read back', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _answer);
    await _runner(server).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final model = context.getBean<OpenAiResponsesChatModel>();
      final response = await model.call(
        Prompt(
          [
            SystemMessage('You recommend books.'),
            SystemMessage('Be brief.'),
            UserMessage(
              'This cover?',
              media: [
                Media.png([1, 2, 3]),
                Media.pdf([4, 5], name: 'catalog'),
                Media.uri('application/pdf', Uri.parse('https://x.test/a.pdf')),
              ],
            ),
          ],
          options: OpenAiResponsesChatOptions(
            maxOutputTokens: 2048,
            reasoningEffort: 'low',
            reasoningSummary: 'auto',
            temperature: 1,
            promptCacheKey: 'books-v1',
            toolCallbacks: [_FindBooks()],
            outputSchema: const {
              'type': 'object',
              'properties': {
                'title': {'type': 'string'},
              },
            },
            truncation: 'auto',
            verbosity: 'low',
            toolChoice:
                '{"type": "function", "function": {"name": "findBooks"}}',
            hostedTools: const [WebSearchTool(searchContextSize: 'low')],
            include: const ['web_search_call.action.sources'],
            metadata: const {'app': 'books'},
            customHeaders: const {'x-trace': 't1'},
          ),
        ),
      );

      final request = server.lastRequest;
      expect(request.headers['authorization'], 'Bearer sk-test');
      expect(request.headers['x-trace'], 't1');
      expect(_json(request), {
        'model': 'gpt-5-mini',
        'instructions': 'You recommend books.',
        'include': [
          'reasoning.encrypted_content',
          'web_search_call.action.sources',
        ],
        'input': [
          {'type': 'message', 'role': 'developer', 'content': 'Be brief.'},
          {
            'type': 'message',
            'role': 'user',
            'content': [
              {'type': 'input_text', 'text': 'This cover?'},
              {
                'type': 'input_image',
                'image_url': 'data:image/png;base64,${base64Encode([1, 2, 3])}',
                'detail': 'auto',
              },
              {
                'type': 'input_file',
                'file_data':
                    'data:application/pdf;base64,${base64Encode([4, 5])}',
                'filename': 'catalog.pdf',
              },
              {'type': 'input_file', 'file_url': 'https://x.test/a.pdf'},
            ],
          },
        ],
        'max_output_tokens': 2048,
        'temperature': 1.0,
        'tools': [
          {
            'type': 'function',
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
          {'type': 'web_search', 'search_context_size': 'low'},
        ],
        'tool_choice': {'type': 'function', 'name': 'findBooks'},
        'reasoning': {'effort': 'low', 'summary': 'auto'},
        'text': {
          'verbosity': 'low',
          'format': {
            'type': 'json_schema',
            'name': 'custom_schema',
            'schema': {
              'type': 'object',
              'properties': {
                'title': {'type': 'string'},
              },
            },
            'strict': false,
          },
        },
        'truncation': 'auto',
        'prompt_cache_key': 'books-v1',
        'metadata': {'app': 'books'},
        'store': false,
      });

      final output = response.result!.output;
      expect(output.reasoning, 'Dune fits.');
      expect(output.text, 'Dune.');
      expect(
        output.parts.whereType<UnknownPart>().single.type,
        'web_search_call',
      );
      final call = output.toolCalls.single;
      expect(call.id, 'call_1');
      expect(call.name, 'findBooks');
      expect(call.arguments, '{"q":"dune"}');
      expect(response.result!.metadata.finishReason, 'completed');
      expect(response.result!.metadata.category, FinishReasonCategory.toolCall);
      expect(response.metadata.id, 'resp_1');
      expect(response.metadata.usage.promptTokens, 120);
      expect(response.metadata.usage.cacheReadInputTokens, 100);
      expect(response.metadata.usage.completionTokens, 30);
      expect(response.metadata.usage.totalTokens, 150);
    });
  });

  test('the answer goes back as it came: reasoning with its encrypted '
      'content, a hosted call, the text, the call and its output', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _answer);
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiResponsesChatModel>();
      final first = await model.call(Prompt.text('A book?'));
      await model.call(
        Prompt([
          UserMessage('A book?'),
          first.result!.output,
          ToolResponseMessage([
            const ToolResultPart(
              id: 'call_1',
              name: 'findBooks',
              result: '[{"title":"Dune"}]',
            ),
          ]),
        ]),
      );
      final json = _json(server.lastRequest);
      expect(json['include'], ['reasoning.encrypted_content']);
      expect(json['store'], isFalse);
      expect(json.containsKey('instructions'), isFalse);
      expect(json['input'], [
        {'type': 'message', 'role': 'user', 'content': 'A book?'},
        _reasoning,
        _webSearch,
        {'type': 'message', 'role': 'assistant', 'content': 'Dune.'},
        {
          'type': 'function_call',
          'id': 'fc_1',
          'call_id': 'call_1',
          'name': 'findBooks',
          'arguments': '{"q":"dune"}',
        },
        {
          'type': 'function_call_output',
          'call_id': 'call_1',
          'output': '[{"title":"Dune"}]',
        },
      ]);
    });
  });

  test('always stateless, a closed schema strict, stop sequences not sent; '
      'an incomplete answer is truncated', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'id': 'resp_2',
          'status': 'incomplete',
          'incomplete_details': {'reason': 'max_output_tokens'},
          'output': [
            {
              'id': 'msg_2',
              'type': 'message',
              'role': 'assistant',
              'content': [
                {
                  'type': 'output_text',
                  'text': 'Du',
                  'annotations': <Object?>[],
                },
              ],
            },
          ],
        },
      );
    const closed = {
      'type': 'object',
      'properties': {
        'title': {'type': 'string'},
      },
      'required': ['title'],
      'additionalProperties': false,
    };
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiResponsesChatModel>();
      final response = await model.call(
        Prompt.text(
          'x',
          options: model.defaultOptions
              .withOutputSchema(closed)
              .mergedWith(const ChatOptions(stopSequences: ['END'])),
        ),
      );
      final json = _json(server.lastRequest);
      expect(json['store'], isFalse);
      expect(json.containsKey('stop'), isFalse);
      expect((json['text']! as Map)['format'], {
        'type': 'json_schema',
        'name': 'custom_schema',
        'schema': closed,
        'strict': true,
      });
      expect(response.text, 'Du');
      expect(response.result!.metadata.finishReason, 'max_output_tokens');
      expect(
        response.result!.metadata.category,
        FinishReasonCategory.truncated,
      );
    });
  });

  test(
    'a streamed answer: the reasoning summary and text as they come, the '
    'reasoning item whole, a call in pieces then whole, one request',
    () async {
      final encrypted = <String, Object?>{
        ..._reasoning,
        'summary': [
          {'type': 'summary_text', 'text': 'Dune fits.'},
          {'type': 'summary_text', 'text': 'Check stock.'},
        ],
      };
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respondEvents([
          _event({
            'type': 'response.created',
            'sequence_number': 0,
            'response': {
              'id': 'resp_s',
              'model': 'gpt-5-mini',
              'status': 'in_progress',
              'output': <Object?>[],
            },
          }),
          _event({
            'type': 'response.output_item.added',
            'output_index': 0,
            'item': {'id': 'rs_1', 'type': 'reasoning', 'summary': <Object?>[]},
          }),
          _event({
            'type': 'response.reasoning_summary_text.delta',
            'item_id': 'rs_1',
            'output_index': 0,
            'summary_index': 0,
            'delta': 'Dune fits.',
          }),
          _event({
            'type': 'response.reasoning_summary_text.delta',
            'item_id': 'rs_1',
            'output_index': 0,
            'summary_index': 1,
            'delta': 'Check stock.',
          }),
          _event({
            'type': 'response.output_item.done',
            'output_index': 0,
            'item': encrypted,
          }),
          _event({
            'type': 'response.output_item.added',
            'output_index': 1,
            'item': {
              'id': 'msg_s',
              'type': 'message',
              'role': 'assistant',
              'content': <Object?>[],
            },
          }),
          _event({
            'type': 'response.output_text.delta',
            'item_id': 'msg_s',
            'output_index': 1,
            'content_index': 0,
            'delta': 'Du',
            'logprobs': <Object?>[],
          }),
          _event({
            'type': 'response.output_text.delta',
            'item_id': 'msg_s',
            'output_index': 1,
            'content_index': 0,
            'delta': 'ne',
            'logprobs': <Object?>[],
          }),
          _event({
            'type': 'response.output_item.added',
            'output_index': 2,
            'item': {
              'id': 'fc_s',
              'type': 'function_call',
              'status': 'in_progress',
              'call_id': 'call_s',
              'name': 'findBooks',
              'arguments': '',
            },
          }),
          _event({
            'type': 'response.function_call_arguments.delta',
            'item_id': 'fc_s',
            'output_index': 2,
            'delta': '{"q":',
          }),
          _event({
            'type': 'response.function_call_arguments.delta',
            'item_id': 'fc_s',
            'output_index': 2,
            'delta': '"dune"}',
          }),
          _event({
            'type': 'response.function_call_arguments.done',
            'item_id': 'fc_s',
            'output_index': 2,
            'arguments': '{"q":"dune"}',
          }),
          _event({
            'type': 'response.output_item.done',
            'output_index': 2,
            'item': {
              'id': 'fc_s',
              'type': 'function_call',
              'status': 'completed',
              'call_id': 'call_s',
              'name': 'findBooks',
              'arguments': '{"q":"dune"}',
            },
          }),
          _event({
            'type': 'response.completed',
            'response': {
              'id': 'resp_s',
              'model': 'gpt-5-mini',
              'status': 'completed',
              'output': <Object?>[],
              'usage': {
                'input_tokens': 12,
                'input_tokens_details': {'cached_tokens': 0},
                'output_tokens': 30,
                'total_tokens': 42,
              },
            },
          }),
        ]);
      await _runner(server, [
        // The events' fields this version does not read are still ignored.
        'spring.json.deserialization.fail-on-unknown-properties=true',
      ]).runAsync((context) async {
        final model = context.getBean<OpenAiResponsesChatModel>();
        final responses = await model.stream(Prompt.text('A book?')).toList();
        expect(_json(server.lastRequest)['stream'], isTrue);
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

        final whole = await MessageAggregator.aggregate(
          Stream.fromIterable(responses),
        );
        final output = whole.result!.output;
        expect(whole.text, 'Dune');
        expect(output.reasoning, 'Dune fits.\n\nCheck stock.');
        final reasoning = output.parts.whereType<ReasoningPart>().single;
        expect(reasoning.payload!.value, encrypted);
        final call = output.toolCalls.single;
        expect(call.id, 'call_s');
        expect(call.name, 'findBooks');
        expect(call.arguments, '{"q":"dune"}');
        expect(call.payload!.value, {'id': 'fc_s'});
        expect(whole.result!.metadata.category, FinishReasonCategory.toolCall);
        expect(whole.metadata.id, 'resp_s');
        expect(whole.metadata.usage.promptTokens, 12);
        expect(whole.metadata.usage.completionTokens, 30);
      });
    },
  );

  test('an error event fails the stream, a server error worth a retry; a '
      'failed response is not', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respondEvents([
        _event({
          'type': 'error',
          'code': 'server_error',
          'message': 'The server had an error',
          'sequence_number': 1,
        }),
      ]);
    await _runner(server).runAsync((context) async {
      await expectLater(
        context
            .getBean<OpenAiResponsesChatModel>()
            .stream(Prompt.text('x'))
            .toList(),
        throwsA(isA<TransientAiException>()),
      );
    });
    final failing = MockHttpTransport()
      ..when(HttpMethod.post, _url).respondEvents([
        _event({
          'type': 'response.failed',
          'response': {
            'id': 'resp_f',
            'status': 'failed',
            'output': <Object?>[],
            'error': {'code': 'invalid_prompt', 'message': 'Not allowed'},
          },
        }),
      ]);
    await _runner(failing).runAsync((context) async {
      await expectLater(
        context
            .getBean<OpenAiResponsesChatModel>()
            .stream(Prompt.text('x'))
            .toList(),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            contains('Not allowed'),
          ),
        ),
      );
    });
  });

  test("an error status fails the call and the stream with Spring AI's "
      'exception, its cause the status', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        429,
        json: {
          'error': {
            'message': 'Rate limit reached',
            'type': 'requests',
            'code': 'rate_limit_exceeded',
          },
        },
      );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiResponsesChatModel>();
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
    });
  });

  test('a successful answer that carries an error, or a failed one, fails '
      'the call as a streamed error does, sent once', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'error': {'message': 'quota'},
        },
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<OpenAiResponsesChatModel>().call(Prompt.text('x')),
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
    final failed = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'id': 'resp_f',
          'status': 'failed',
          'output': <Object?>[],
          'error': {'code': 'invalid_prompt', 'message': 'Not allowed'},
        },
      );
    await _runner(failed).runAsync((context) async {
      await expectLater(
        context.getBean<OpenAiResponsesChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'invalid_prompt: Not allowed',
          ),
        ),
      );
    });
  });

  test('a successful answer without output fails the call naming the '
      'status, the content type and the size, never the body', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: const <String, Object?>{},
        headers: {'Content-Type': 'application/json', 'Content-Length': '2'},
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<OpenAiResponsesChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'The OpenAI response answered 200 without output '
                '(content type [application/json], 2 bytes)',
          ),
        ),
      );
      expect(server.requests, hasLength(1));
    });
    final marked = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {'id': 'resp-marker-7f3a', 'status': 'completed'},
      );
    await _runner(marked).runAsync((context) async {
      await expectLater(
        context.getBean<OpenAiResponsesChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            allOf(contains('without output'), isNot(contains('marker'))),
          ),
        ),
      );
    });
  });

  test('output there and empty: one generation without parts and one '
      'warning, as Spring AI maps it', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: {..._answer, 'output': <Object?>[]});
    await _runner(server).runAsync((context) async {
      final response = await context.getBean<OpenAiResponsesChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.results, hasLength(1));
      expect(response.result!.output.parts, isEmpty);
      expect(response.metadata.usage.totalTokens, 150);
      expect(logs.atLevel(SpringLogLevel.warning), [
        isA<SpringLogRecord>().having(
          (r) => r.message,
          'message',
          'No output returned for the OpenAI response of gpt-5-mini',
        ),
      ]);
    });
  });

  test("spring.ai.openai.responses.*: the model's own connection, options "
      'and hosted tools; spring.ai.openai.model when it names none', () async {
    const other = 'https://proxy.test/v1/responses';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, other).respond(200, json: _answer);
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiOpenAiAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOpenAiResponsesAutoConfiguration,
        )
        .withPropertyValues([
          'spring.ai.openai.api-key=sk-common',
          'spring.ai.openai.model=gpt-5-nano',
          'spring.ai.openai.custom-headers.x-common=1',
          'spring.ai.openai.chat.api=responses',
          'spring.ai.openai.responses.base-url=https://proxy.test/v1',
          'spring.ai.openai.responses.api-key=sk-own',
          'spring.ai.openai.responses.custom-headers.x-own=2',
          'spring.ai.openai.responses.reasoning-effort=LOW',
          'spring.ai.openai.responses.verbosity=high',
          'spring.ai.openai.responses.max-tool-calls=3',
          'spring.ai.openai.responses.include[0]=file_search_call.results',
          'spring.ai.openai.responses.tool-choice=required',
          '$_hosted.web-search.enabled=true',
          '$_hosted.web-search.allowed-domains[0]=dart.dev',
          '$_hosted.file-search.vector-store-ids[0]=vs_1',
          '$_hosted.code-interpreter.enabled=true',
        ])
        .withBean<HttpTransport>(() => server)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          await context.getBean<ChatModel>().call(Prompt.text('x'));
          final request = server.lastRequest;
          expect(request.headers['authorization'], 'Bearer sk-own');
          expect(request.headers['x-own'], '2');
          expect(request.headers['x-common'], isNull);
          final json = _json(request);
          expect(json['model'], 'gpt-5-nano');
          expect(json['reasoning'], {'effort': 'low'});
          expect(json['text'], {'verbosity': 'high'});
          expect(json['max_tool_calls'], 3);
          expect(json['tool_choice'], 'required');
          expect(json['include'], [
            'reasoning.encrypted_content',
            'file_search_call.results',
          ]);
          expect(json['tools'], [
            {
              'type': 'web_search',
              'filters': {
                'allowed_domains': ['dart.dev'],
              },
            },
            {
              'type': 'file_search',
              'vector_store_ids': ['vs_1'],
            },
            {
              'type': 'code_interpreter',
              'container': {'type': 'auto'},
            },
          ]);
        });
  });

  test('audio is refused; a tool choice that is none of the kinds is '
      'refused; a hosted MCP tool that needs approvals is refused', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _answer);
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OpenAiResponsesChatModel>();
      await expectLater(
        model.call(
          Prompt([
            UserMessage(
              'x',
              media: [
                Media.bytes('audio/wav', [1]),
              ],
            ),
          ]),
        ),
        throwsArgumentError,
      );
      await expectLater(
        model.call(
          Prompt.text(
            'x',
            options: const OpenAiResponsesChatOptions(toolChoice: 'any'),
          ),
        ),
        throwsArgumentError,
      );
      await model.call(
        Prompt.text(
          'x',
          options: const OpenAiResponsesChatOptions(
            toolChoice: {'type': 'web_search'},
          ),
        ),
      );
      expect(_json(server.lastRequest)['tool_choice'], {'type': 'web_search'});
    });
    expect(
      () => RemoteMcpTool('docs', requireApproval: 'always'),
      throwsArgumentError,
    );
    expect(
      RemoteMcpTool('docs', serverUrl: 'https://mcp.test').toJson(),
      {
        'type': 'mcp',
        'server_label': 'docs',
        'server_url': 'https://mcp.test',
        'require_approval': 'never',
      },
    );
  });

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
        .withPropertyValues(['spring.ai.openai.chat.api=responses'])
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<OpenAiResponsesChatModel>().call(Prompt.text('x')),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.openai.responses.model'),
              ),
            ),
          );
        });
  });

  test('strict function tools: each schema made strict, as for Chat '
      'Completions; not strict, as it is', () {
    final strict = openAiResponsesTools([_FindBooks()], strict: true)!;
    expect((strict.single as OpenAiResponsesTool).parameters, {
      'type': 'object',
      'properties': {
        'q': {
          'type': ['string', 'null'],
        },
      },
      'additionalProperties': false,
      'required': ['q'],
    });
    final open = openAiResponsesTools([_FindBooks()])!;
    expect(
      (open.single as OpenAiResponsesTool).parameters,
      _FindBooks().definition.inputSchema,
    );
  });
}
