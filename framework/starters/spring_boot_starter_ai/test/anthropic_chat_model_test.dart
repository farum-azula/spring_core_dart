// Anthropic's chat model on the wire: the JSON of the Messages API request
// the mock transport gets (blocks, tools, thinking, headers), the answer
// read back as message parts, a streamed answer with a tool call, and a
// block of an unknown kind sent back as it came; the metadata, the tool
// choice, prompt caching (the strategies, the time to live and the
// minimum lengths, the 4 breakpoints), citation documents and the
// citations read back, the web search and its results, Agent Skills with
// their beta header, the request's own headers, the connection's timeout
// and headers, the options merged, every property bound, and a
// successful answer that carries an error, lacks its content or has none.
import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _url = 'https://api.anthropic.com/v1/messages';

ApplicationContextRunner _runner(MockHttpTransport server) =>
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAnthropicAutoConfiguration)
        .withPropertyValues([
          'spring.ai.anthropic.api-key=sk-test',
          'spring.ai.anthropic.chat.model=claude-sonnet-5-5',
          // Fields this version does not know are left, not a failure.
          'spring.json.deserialization.fail-on-unknown-properties=true',
        ])
        .withBean<HttpTransport>(() => server);

Map<String, Object?> _json(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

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

final class _Tool implements ToolCallback {
  _Tool(this.name);

  final String name;

  @override
  ToolDefinition get definition => ToolDefinition(
    name: name,
    description: 'The $name tool',
    inputSchema: const {'type': 'object'},
  );

  @override
  ToolMetadata get metadata => const ToolMetadata();

  @override
  FutureOr<String> call(String arguments, [ToolContext? context]) => '';
}

const Map<String, Object?> _answer = {
  'id': 'msg_1',
  'model': 'claude-sonnet-5-5',
  'content': [
    {'type': 'text', 'text': 'OK.'},
  ],
  'stop_reason': 'end_turn',
};

MockHttpTransport _server([Map<String, Object?> answer = _answer]) =>
    MockHttpTransport()..when(HttpMethod.post, _url).respond(200, json: answer);

List<Map<String, Object?>> _blocks(Map<String, Object?> json, int turn) => [
  for (final block
      in ((json['messages']! as List)[turn]! as Map)['content']! as List)
    (block! as Map).cast<String, Object?>(),
];

const _fiveMinutes = {'type': 'ephemeral', 'ttl': '5m'};
const _oneHour = {'type': 'ephemeral', 'ttl': '1h'};

void main() {
  final logs = captureLogs();

  test(
    'the request: system, turns, thinking sent back, tools, headers',
    () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respond(
          200,
          json: {
            'id': 'msg_1',
            'type': 'message',
            'role': 'assistant',
            'model': 'claude-sonnet-5-5',
            'content': [
              {
                'type': 'thinking',
                'thinking': 'Dune fits.',
                'signature': 'sig-2',
              },
              {'type': 'text', 'text': 'Dune.'},
              {
                'type': 'tool_use',
                'id': 'toolu_2',
                'name': 'findBooks',
                'input': {'q': 'dune'},
              },
            ],
            'stop_reason': 'tool_use',
            'stop_details': null,
            'usage': {
              'input_tokens': 20,
              'output_tokens': 7,
              'cache_read_input_tokens': 100,
              'server_tool_use': {'web_search_requests': 0},
            },
          },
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
                  payload: OpaquePayload('anthropic', {'signature': 'sig-1'}),
                ),
                const ToolCallPart(
                  id: 'toolu_1',
                  name: 'findBooks',
                  arguments: '{"q":"space"}',
                ),
              ]),
              ToolResponseMessage([
                const ToolResultPart(
                  id: 'toolu_1',
                  name: 'findBooks',
                  result: '[]',
                ),
              ]),
            ])
            .user(
              'And this cover?',
              media: [
                Media.png([1, 2, 3]),
                Media.pdf([4]),
                Media.bytes('text/plain', utf8.encode('Chapter 1')),
              ],
            )
            .options(const ChatOptions(temperature: 0.2))
            .tools([_FindBooks()])
            // One request on the wire: the tool loop is tested on its own.
            .advisors(
              [],
              params: {AdvisorParams.toolCallingAdvisorAutoRegister: false},
            )
            .call()
            .chatResponse();

        final request = server.lastRequest;
        expect(request.headers['x-api-key'], 'sk-test');
        expect(request.headers['authorization'], isNull);
        expect(request.headers['anthropic-version'], '2026-10-21');
        expect(request.headers['accept'], 'application/json');
        final json = _json(request);
        expect(json['model'], 'claude-sonnet-5-5');
        expect(json['max_tokens'], 4096);
        expect(json.containsKey('temperature'), isFalse);
        expect(json['system'], [
          {'type': 'text', 'text': 'You recommend books.'},
        ]);
        expect(json['messages'], [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': 'Something?'},
            ],
          },
          {
            'role': 'assistant',
            'content': [
              {
                'type': 'thinking',
                'thinking': 'Let me look.',
                'signature': 'sig-1',
              },
              {
                'type': 'tool_use',
                'id': 'toolu_1',
                'name': 'findBooks',
                'input': {'q': 'space'},
              },
            ],
          },
          {
            'role': 'user',
            'content': [
              {
                'type': 'tool_result',
                'tool_use_id': 'toolu_1',
                'content': '[]',
              },
              {'type': 'text', 'text': 'And this cover?'},
              {
                'type': 'image',
                'source': {
                  'type': 'base64',
                  'media_type': 'image/png',
                  'data': base64Encode([1, 2, 3]),
                },
              },
              {
                'type': 'document',
                'source': {
                  'type': 'base64',
                  'media_type': 'application/pdf',
                  'data': base64Encode([4]),
                },
              },
              {
                'type': 'document',
                'source': {
                  'type': 'text',
                  'media_type': 'text/plain',
                  'data': 'Chapter 1',
                },
              },
            ],
          },
        ]);
        expect(json['tools'], [
          {
            'name': 'findBooks',
            'description': 'Finds books',
            'input_schema': {
              'type': 'object',
              'properties': {
                'q': {'type': 'string'},
              },
            },
          },
        ]);

        final output = response!.result!.output;
        expect(output.reasoning, 'Dune fits.');
        expect(output.text, 'Dune.');
        expect(output.toolCalls.single.arguments, '{"q":"dune"}');
        expect(
          response.result!.metadata.category,
          FinishReasonCategory.toolCall,
        );
        expect(response.metadata.id, 'msg_1');
        expect(response.metadata.usage.promptTokens, 120);
        expect(response.metadata.usage.cacheReadInputTokens, 100);
        expect(response.metadata.usage.completionTokens, 7);
      });
    },
  );

  test('a block of an unknown kind goes back as it came', () async {
    final unknown = {
      'type': 'web_search_tool_result',
      'tool_use_id': 'srv_1',
      'content': [
        {'type': 'web_search_result', 'url': 'https://dune.example'},
      ],
    };
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'id': 'msg_1',
          'content': [
            unknown,
            {'type': 'text', 'text': 'Found.'},
          ],
          'stop_reason': 'end_turn',
        },
      );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<AnthropicChatModel>();
      final first = await model.call(Prompt.text('Search'));
      final part = first.result!.output.parts.first as UnknownPart;
      expect(part.type, 'web_search_tool_result');
      await model.call(
        Prompt([
          UserMessage('Search'),
          first.result!.output,
          UserMessage('More'),
        ]),
      );
      final sent = (_json(server.lastRequest)['messages']! as List)[1] as Map;
      expect((sent['content']! as List).first, unknown);
    });
  });

  test(
    'a streamed answer: text as it comes, a tool call whole, one request',
    () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respondEvents([
          const ServerSentEvent<Object?>({
            'type': 'message_start',
            'message': {
              'id': 'msg_s',
              'model': 'claude-sonnet-5-5',
              'content': <Object?>[],
              'usage': {'input_tokens': 12, 'output_tokens': 1},
            },
          }, event: 'message_start'),
          const ServerSentEvent<Object?>({
            'type': 'content_block_start',
            'index': 0,
            'content_block': {'type': 'text', 'text': ''},
          }),
          const ServerSentEvent<Object?>({
            'type': 'content_block_delta',
            'index': 0,
            'delta': {'type': 'text_delta', 'text': 'Du'},
          }),
          const ServerSentEvent<Object?>({
            'type': 'content_block_delta',
            'index': 0,
            'delta': {'type': 'text_delta', 'text': 'ne'},
          }),
          const ServerSentEvent<Object?>({
            'type': 'content_block_stop',
            'index': 0,
          }),
          const ServerSentEvent<Object?>({'type': 'ping'}),
          const ServerSentEvent<Object?>({
            'type': 'content_block_start',
            'index': 1,
            'content_block': {
              'type': 'tool_use',
              'id': 'toolu_s',
              'name': 'findBooks',
              'input': <String, Object?>{},
            },
          }),
          const ServerSentEvent<Object?>({
            'type': 'content_block_delta',
            'index': 1,
            'delta': {'type': 'input_json_delta', 'partial_json': '{"q":'},
          }),
          const ServerSentEvent<Object?>({
            'type': 'content_block_delta',
            'index': 1,
            'delta': {'type': 'input_json_delta', 'partial_json': '"dune"}'},
          }),
          const ServerSentEvent<Object?>({
            'type': 'content_block_stop',
            'index': 1,
          }),
          const ServerSentEvent<Object?>({
            'type': 'message_delta',
            'delta': {'stop_reason': 'tool_use'},
            'usage': {'output_tokens': 30},
          }),
          const ServerSentEvent<Object?>({'type': 'message_stop'}),
        ]);
      await _runner(server).runAsync((context) async {
        final model = context.getBean<AnthropicChatModel>();
        final responses = await model.stream(Prompt.text('A book?')).toList();
        expect(_json(server.lastRequest)['stream'], isTrue);
        expect(server.lastRequest.headers['accept'], 'text/event-stream');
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
        expect(whole.text, 'Dune');
        final call = whole.result!.output.toolCalls.single;
        expect(call.id, 'toolu_s');
        expect(call.arguments, '{"q":"dune"}');
        expect(whole.result!.metadata.category, FinishReasonCategory.toolCall);
        expect(whole.metadata.usage.promptTokens, 12);
        expect(whole.metadata.usage.completionTokens, 30);
      });
    },
  );

  test(
    'an error event fails the stream; overloaded is worth a retry',
    () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respondEvents([
          const ServerSentEvent<Object?>({
            'type': 'error',
            'error': {'type': 'overloaded_error', 'message': 'Overloaded'},
          }),
        ]);
      await _runner(server).runAsync((context) async {
        await expectLater(
          context
              .getBean<AnthropicChatModel>()
              .stream(Prompt.text('x'))
              .toList(),
          throwsA(isA<TransientAiException>()),
        );
      });
    },
  );

  test('a successful answer that carries an error fails the call as an '
      'error event does, sent once', () async {
    final server = _server({
      'error': {'message': 'quota'},
    });
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<AnthropicChatModel>().call(Prompt.text('x')),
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

  test('a successful answer without content fails the call naming the '
      'status, the content type and the size, never the body', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: const <String, Object?>{},
        headers: {'Content-Type': 'application/json', 'Content-Length': '2'},
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<AnthropicChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'The Anthropic message answered 200 without content '
                '(content type [application/json], 2 bytes)',
          ),
        ),
      );
      expect(server.requests, hasLength(1));
    });
    final marked = _server({'id': 'msg-marker-7f3a'});
    await _runner(marked).runAsync((context) async {
      await expectLater(
        context.getBean<AnthropicChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            allOf(contains('without content'), isNot(contains('marker'))),
          ),
        ),
      );
    });
  });

  test('content there and empty: a response without generations and one '
      'warning, as in Spring AI', () async {
    final server = _server({..._answer, 'content': <Object?>[]});
    await _runner(server).runAsync((context) async {
      final response = await context.getBean<AnthropicChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.results, isEmpty);
      expect(logs.atLevel(SpringLogLevel.warning), [
        isA<SpringLogRecord>().having(
          (r) => r.message,
          'message',
          'No content blocks returned for the Anthropic message of '
              'claude-sonnet-5-5',
        ),
      ]);
    });
  });

  test('the rate limits of the headers in the metadata, the input and '
      'output tokens too; none without them', () async {
    final now = DateTime.now().toUtc();
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _answer,
        headers: {
          'anthropic-ratelimit-requests-limit': '50',
          'anthropic-ratelimit-requests-remaining': '49',
          'anthropic-ratelimit-requests-reset': now
              .add(const Duration(hours: 1))
              .toIso8601String(),
          'anthropic-ratelimit-tokens-limit': '90000',
          'anthropic-ratelimit-tokens-remaining': '89000',
          'anthropic-ratelimit-input-tokens-limit': '40000',
          'anthropic-ratelimit-input-tokens-remaining': '39500',
          'anthropic-ratelimit-output-tokens-limit': '8000',
          'anthropic-ratelimit-output-tokens-remaining': '7500',
          'anthropic-ratelimit-output-tokens-reset': '2000-01-01T00:00:00Z',
        },
      );
    await _runner(server).runAsync((context) async {
      final response = await context.getBean<AnthropicChatModel>().call(
        Prompt.text('x'),
      );
      final limit = response.metadata.rateLimit as AnthropicRateLimit;
      expect(limit.requestsLimit, 50);
      expect(limit.requestsRemaining, 49);
      expect(
        limit.requestsReset!.inMinutes,
        inInclusiveRange(58, 60),
        reason: 'the time from now until the moment of the header',
      );
      expect(limit.tokensLimit, 90000);
      expect(limit.tokensRemaining, 89000);
      expect(limit.tokensReset, isNull);
      expect(limit.inputTokensLimit, 40000);
      expect(limit.inputTokensRemaining, 39500);
      expect(limit.outputTokensLimit, 8000);
      expect(limit.outputTokensRemaining, 7500);
      expect(limit.outputTokensReset, Duration.zero, reason: 'passed');
    });
    final at = DateTime.utc(2026, 11, 29, 12);
    expect(
      AnthropicRateLimit.from(
        HttpHeaders({
          'anthropic-ratelimit-tokens-reset': '2026-11-29T12:00:30Z',
          'anthropic-ratelimit-input-tokens-reset': '2026-11-29T13:00:00+01:00',
          'anthropic-ratelimit-requests-limit': 'many',
          'anthropic-ratelimit-requests-reset': 'soon',
        }),
        now: at,
      ),
      isA<AnthropicRateLimit>()
          .having((l) => l.tokensReset, 'tokens', const Duration(seconds: 30))
          .having((l) => l.inputTokensReset, 'input tokens', Duration.zero)
          .having((l) => l.requestsLimit, 'limit', isNull)
          .having((l) => l.requestsReset, 'reset', isNull),
    );
    expect(AnthropicRateLimit.from(HttpHeaders()), same(AiRateLimit.empty));
    expect(
      AnthropicRateLimit.from(
        HttpHeaders({'anthropic-ratelimit-output-tokens-limit': '8000'}),
      ).isEmpty,
      isFalse,
    );

    final plain = _server();
    await _runner(plain).runAsync((context) async {
      final response = await context.getBean<AnthropicChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.metadata.rateLimit.isEmpty, isTrue);
    });
  });

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiAnthropicAutoConfiguration)
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<AnthropicChatModel>().call(Prompt.text('x')),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.anthropic.chat.model'),
              ),
            ),
          );
        });
  });

  group('the metadata and the tool choice', () {
    test(
      'the metadata always; the tool choice with one call at most only with '
      'tools',
      () async {
        final server = _server();
        await _runner(server).runAsync((context) async {
          final model = context.getBean<AnthropicChatModel>();
          await model.call(
            Prompt.text(
              'A book?',
              options: AnthropicChatOptions(
                metadata: const AnthropicMetadata(userId: 'u-1'),
                toolChoice: const AnthropicToolChoice.tool('findBooks'),
                disableParallelToolUse: true,
                toolCallbacks: [_FindBooks()],
              ),
            ),
          );
          var json = _json(server.lastRequest);
          expect(json['metadata'], {'user_id': 'u-1'});
          expect(json['tool_choice'], {
            'type': 'tool',
            'name': 'findBooks',
            'disable_parallel_tool_use': true,
          });

          // No tools: no tool choice.
          await model.call(
            Prompt.text(
              'A book?',
              options: const AnthropicChatOptions(
                metadata: AnthropicMetadata(userId: 'u-1'),
                toolChoice: AnthropicToolChoice.any(),
                disableParallelToolUse: true,
              ),
            ),
          );
          json = _json(server.lastRequest);
          expect(json['metadata'], {'user_id': 'u-1'});
          expect(json.containsKey('tool_choice'), isFalse);
          expect(json.containsKey('tools'), isFalse);

          // One call at most without a choice: auto.
          await model.call(
            Prompt.text(
              'A book?',
              options: AnthropicChatOptions(
                disableParallelToolUse: true,
                toolCallbacks: [_FindBooks()],
              ),
            ),
          );
          expect(_json(server.lastRequest)['tool_choice'], {
            'type': 'auto',
            'disable_parallel_tool_use': true,
          });

          // `none` stays as it is.
          await model.call(
            Prompt.text(
              'A book?',
              options: AnthropicChatOptions(
                toolChoice: const AnthropicToolChoice.none(),
                disableParallelToolUse: true,
                toolCallbacks: [_FindBooks()],
              ),
            ),
          );
          expect(_json(server.lastRequest)['tool_choice'], {'type': 'none'});

          // Neither: none sent.
          await model.call(
            Prompt.text(
              'A book?',
              options: AnthropicChatOptions(toolCallbacks: [_FindBooks()]),
            ),
          );
          json = _json(server.lastRequest);
          expect(json.containsKey('tool_choice'), isFalse);
          expect(json.containsKey('metadata'), isFalse);
        });
      },
    );
  });

  group('prompt caching', () {
    test('off by default: one system block, no breakpoint', () async {
      final server = _server();
      await _runner(server).runAsync((context) async {
        await context.getBean<AnthropicChatModel>().call(
          Prompt(
            [SystemMessage('A'), SystemMessage('B'), UserMessage('Hi')],
            options: AnthropicChatOptions(toolCallbacks: [_FindBooks()]),
          ),
        );
        final body = utf8.decode(server.lastRequest.body!);
        expect(body, isNot(contains('cache_control')));
        expect(_json(server.lastRequest)['system'], [
          {'type': 'text', 'text': 'A\n\nB'},
        ]);
      });
    });

    test(
      'system and tools: the system block and the last tool, of the '
      "system messages' time to live",
      () async {
        final server = _server();
        await _runner(server).runAsync((context) async {
          await context.getBean<AnthropicChatModel>().call(
            Prompt(
              [SystemMessage('A'), SystemMessage('B'), UserMessage('Hi')],
              options: AnthropicChatOptions(
                cacheOptions: const AnthropicCacheOptions(
                  strategy: AnthropicCacheStrategy.systemAndTools,
                  messageTypeTtl: {
                    MessageType.system: AnthropicCacheTtl.oneHour,
                  },
                ),
                toolCallbacks: [_FindBooks(), _Tool('other')],
              ),
            ),
          );
          final json = _json(server.lastRequest);
          expect(json['system'], [
            {'type': 'text', 'text': 'A\n\nB', 'cache_control': _oneHour},
          ]);
          final tools = json['tools']! as List;
          expect((tools[0] as Map).containsKey('cache_control'), isFalse);
          expect((tools[1] as Map)['cache_control'], _oneHour);
          expect(_blocks(json, 0), [
            {'type': 'text', 'text': 'Hi'},
          ]);
        });
      },
    );

    test('tools only and system only', () async {
      final server = _server();
      await _runner(server).runAsync((context) async {
        final model = context.getBean<AnthropicChatModel>();
        Future<Map<String, Object?>> send(
          AnthropicCacheStrategy strategy,
        ) async {
          await model.call(
            Prompt(
              [SystemMessage('A'), UserMessage('Hi')],
              options: AnthropicChatOptions(
                cacheOptions: AnthropicCacheOptions(strategy: strategy),
                toolCallbacks: [_FindBooks()],
              ),
            ),
          );
          return _json(server.lastRequest);
        }

        var json = await send(AnthropicCacheStrategy.toolsOnly);
        expect(json['system'], [
          {'type': 'text', 'text': 'A'},
        ]);
        expect(
          ((json['tools']! as List).single as Map)['cache_control'],
          _fiveMinutes,
        );

        json = await send(AnthropicCacheStrategy.systemOnly);
        expect(json['system'], [
          {'type': 'text', 'text': 'A', 'cache_control': _fiveMinutes},
        ]);
        expect(
          ((json['tools']! as List).single as Map).containsKey('cache_control'),
          isFalse,
        );
      });
    });

    test(
      'conversation history: the system prompt, the citation document, the '
      'last user text and the last tool result take the 4 breakpoints; the '
      'tools get none',
      () async {
        final server = _server();
        await _runner(server).runAsync((context) async {
          await context.getBean<AnthropicChatModel>().call(
            Prompt(
              [
                SystemMessage('You are a helpful assistant.'),
                UserMessage('What is the weather?'),
                AssistantMessage([
                  const ToolCallPart(
                    id: 'toolu_1',
                    name: 'getWeather',
                    arguments: '{}',
                  ),
                ]),
                ToolResponseMessage([
                  const ToolResultPart(
                    id: 'toolu_0',
                    name: 'getWeather',
                    result: 'Rainy',
                  ),
                  const ToolResultPart(
                    id: 'toolu_1',
                    name: 'getWeather',
                    result: 'Sunny',
                  ),
                ]),
              ],
              options: AnthropicChatOptions(
                citationDocuments: [
                  AnthropicCitationDocument.plainText('Reference'),
                ],
                cacheOptions: const AnthropicCacheOptions(
                  strategy: AnthropicCacheStrategy.conversationHistory,
                  cacheToolResults: true,
                  messageTypeTtl: {MessageType.user: AnthropicCacheTtl.oneHour},
                ),
                toolCallbacks: [_Tool('getWeather')],
              ),
            ),
          );
          final json = _json(server.lastRequest);
          expect((json['system']! as List).single, {
            'type': 'text',
            'text': 'You are a helpful assistant.',
            'cache_control': _fiveMinutes,
          });
          final first = _blocks(json, 0);
          expect(first[0]['type'], 'document');
          expect(first[0]['cache_control'], _fiveMinutes);
          expect(first[1], {
            'type': 'text',
            'text': 'What is the weather?',
            'cache_control': _oneHour,
          });
          final results = _blocks(json, 2);
          expect(results[0].containsKey('cache_control'), isFalse);
          expect(results[1]['cache_control'], _fiveMinutes);
          expect(
            ((json['tools']! as List).single as Map).containsKey(
              'cache_control',
            ),
            isFalse,
          );
          expect(
            RegExp('cache_control')
                .allMatches(utf8.decode(server.lastRequest.body!)),
            hasLength(4),
          );
        });
      },
    );

    test(
      'the last user text of an interleaved message; the tool results only '
      'when asked; a content shorter than its minimum is not cached',
      () async {
        final server = _server();
        await _runner(server).runAsync((context) async {
          final model = context.getBean<AnthropicChatModel>();
          final conversation = [
            UserMessage('First question'),
            AssistantMessage([
              const ToolCallPart(
                id: 'toolu_1',
                name: 'findBooks',
                arguments: '',
              ),
            ]),
            ToolResponseMessage([
              const ToolResultPart(
                id: 'toolu_1',
                name: 'findBooks',
                result: '[]',
              ),
            ]),
            UserMessage.parts([
              const TextPart('Look at'),
              MediaPart(Media.png([1])),
              const TextPart('this cover'),
            ]),
          ];
          await model.call(
            Prompt(
              conversation,
              options: const AnthropicChatOptions(
                cacheOptions: AnthropicCacheOptions(
                  strategy: AnthropicCacheStrategy.conversationHistory,
                ),
              ),
            ),
          );
          var json = _json(server.lastRequest);
          // The tool result and the last user message are one user turn.
          final turn = _blocks(json, 2);
          expect(turn[0]['type'], 'tool_result');
          expect(turn[0].containsKey('cache_control'), isFalse);
          expect(turn[1].containsKey('cache_control'), isFalse);
          expect(turn[2]['type'], 'image');
          expect(turn[3], {
            'type': 'text',
            'text': 'this cover',
            'cache_control': _fiveMinutes,
          });
          expect(_blocks(json, 0), [
            {'type': 'text', 'text': 'First question'},
          ]);

          // The conversation's text is 'First questionLook atthis cover':
          // 31 characters, shorter than 100.
          await model.call(
            Prompt(
              conversation,
              options: const AnthropicChatOptions(
                cacheOptions: AnthropicCacheOptions(
                  strategy: AnthropicCacheStrategy.conversationHistory,
                  messageTypeMinContentLengths: {MessageType.user: 100},
                ),
              ),
            ),
          );
          json = _json(server.lastRequest);
          expect(
            utf8.decode(server.lastRequest.body!),
            isNot(contains('cache_control')),
          );

          // A length of the application's.
          await model.call(
            Prompt(
              conversation,
              options: AnthropicChatOptions(
                cacheOptions: AnthropicCacheOptions(
                  strategy: AnthropicCacheStrategy.conversationHistory,
                  messageTypeMinContentLengths: const {MessageType.user: 100},
                  contentLength: (content) => (content?.length ?? 0) * 10,
                ),
              ),
            ),
          );
          expect(
            _blocks(_json(server.lastRequest), 2)[3]['cache_control'],
            _fiveMinutes,
          );
        });
      },
    );

    test(
      'several system messages as blocks: the breakpoint on the one before '
      'the last',
      () async {
        final server = _server();
        await _runner(server).runAsync((context) async {
          await context.getBean<AnthropicChatModel>().call(
            Prompt(
              [
                SystemMessage('Rules'),
                SystemMessage('Catalog'),
                SystemMessage('Today'),
                UserMessage('Hi'),
              ],
              options: const AnthropicChatOptions(
                cacheOptions: AnthropicCacheOptions(
                  strategy: AnthropicCacheStrategy.systemOnly,
                  multiBlockSystemCaching: true,
                ),
              ),
            ),
          );
          expect(_json(server.lastRequest)['system'], [
            {'type': 'text', 'text': 'Rules'},
            {'type': 'text', 'text': 'Catalog', 'cache_control': _fiveMinutes},
            {'type': 'text', 'text': 'Today'},
          ]);
        });
      },
    );

    test('the cache read and written are in the usage', () async {
      final server = _server({
        ..._answer,
        'usage': {
          'input_tokens': 5,
          'output_tokens': 2,
          'cache_creation_input_tokens': 40,
          'cache_read_input_tokens': 100,
        },
      });
      await _runner(server).runAsync((context) async {
        final usage = (await context.getBean<AnthropicChatModel>().call(
          Prompt.text('Hi'),
        )).metadata.usage;
        expect(usage.promptTokens, 145);
        expect(usage.cacheReadInputTokens, 100);
        expect(usage.cacheWriteInputTokens, 40);
      });
    });
  });

  group('citations', () {
    test(
      'the documents go before the first user message only; the citations '
      'come back in the metadata',
      () async {
        final server = _server({
          'id': 'msg_c',
          'content': [
            {'type': 'text', 'text': 'According to the documents, '},
            {
              'type': 'text',
              'text': 'the grass is green',
              'citations': [
                {
                  'type': 'char_location',
                  'cited_text': 'The grass is green.',
                  'document_index': 0,
                  'document_title': 'Colors',
                  'start_char_index': 0,
                  'end_char_index': 19,
                },
              ],
            },
            {
              'type': 'text',
              'text': ' and the report says so',
              'citations': [
                {
                  'type': 'page_location',
                  'cited_text': 'Green.',
                  'document_index': 1,
                  'document_title': null,
                  'start_page_number': 2,
                  'end_page_number': 3,
                },
                {
                  'type': 'content_block_location',
                  'cited_text': 'Blue.',
                  'document_index': 2,
                  'document_title': 'Notes',
                  'start_block_index': 0,
                  'end_block_index': 2,
                },
              ],
            },
          ],
          'stop_reason': 'end_turn',
        });
        await _runner(server).runAsync((context) async {
          final response = await context.getBean<AnthropicChatModel>().call(
            Prompt(
              [
                UserMessage('What color is the grass?'),
                AssistantMessage([const TextPart('Green.')]),
                UserMessage('And the sky?'),
              ],
              options: AnthropicChatOptions(
                citationDocuments: [
                  AnthropicCitationDocument.plainText(
                    'The grass is green. The sky is blue.',
                    title: 'Colors',
                    context: 'A children book',
                    citationsEnabled: true,
                  ),
                  AnthropicCitationDocument.pdf([1, 2], citationsEnabled: true),
                  AnthropicCitationDocument.customContent(
                    ['Green.', 'Blue.'],
                    title: 'Notes',
                    citationsEnabled: true,
                  ),
                ],
              ),
            ),
          );
          final json = _json(server.lastRequest);
          expect(_blocks(json, 0), [
            {
              'type': 'document',
              'source': {
                'type': 'text',
                'media_type': 'text/plain',
                'data': 'The grass is green. The sky is blue.',
              },
              'title': 'Colors',
              'context': 'A children book',
              'citations': {'enabled': true},
            },
            {
              'type': 'document',
              'source': {
                'type': 'base64',
                'media_type': 'application/pdf',
                'data': base64Encode([1, 2]),
              },
              'citations': {'enabled': true},
            },
            {
              'type': 'document',
              'source': {
                'type': 'content',
                'content': [
                  {'type': 'text', 'text': 'Green.'},
                  {'type': 'text', 'text': 'Blue.'},
                ],
              },
              'title': 'Notes',
              'citations': {'enabled': true},
            },
            {'type': 'text', 'text': 'What color is the grass?'},
          ]);
          expect(_blocks(json, 2), [
            {'type': 'text', 'text': 'And the sky?'},
          ]);

          expect(
            response.text,
            'According to the documents, the grass is green and the report '
            'says so',
          );
          final values = response.metadata.values;
          expect(values['citationCount'], 3);
          final citations = values['citations']! as List<AnthropicCitation>;
          expect(
            citations.first,
            const AnthropicCitation.charLocation(
              'The grass is green.',
              documentIndex: 0,
              documentTitle: 'Colors',
              startCharIndex: 0,
              endCharIndex: 19,
            ),
          );
          expect(citations.map((c) => c.locationDescription), [
            'Characters 0-19',
            'Page 2',
            'Blocks 0-1',
          ]);
          expect(citations[1].type, AnthropicCitationLocationType.pageLocation);
          expect(citations[2].documentTitle, 'Notes');
        });
      },
    );

    test('documents that do not all enable citations are refused', () async {
      final server = _server();
      await _runner(server).runAsync((context) async {
        await expectLater(
          context.getBean<AnthropicChatModel>().call(
            Prompt.text(
              'Hi',
              options: AnthropicChatOptions(
                citationDocuments: [
                  AnthropicCitationDocument.plainText(
                    'A',
                    citationsEnabled: true,
                  ),
                  AnthropicCitationDocument.plainText('B'),
                ],
              ),
            ),
          ),
          throwsArgumentError,
        );
        expect(server.requests, isEmpty);
      });
      expect(
        () => AnthropicCitationDocument.plainText(' '),
        throwsArgumentError,
      );
      expect(() => AnthropicCitationDocument.pdf([]), throwsArgumentError);
    });
  });

  group('the web search', () {
    test(
      'sent as the tool web_search_20260318 (allowed_callers only when set), '
      'its pages in the metadata, its blocks sent back as they came',
      () async {
        final serverToolUse = {
          'type': 'server_tool_use',
          'id': 'srvtoolu_1',
          'name': 'web_search',
          'input': {'query': 'dart 4 release'},
        };
        final searchResult = {
          'type': 'web_search_tool_result',
          'tool_use_id': 'srvtoolu_1',
          'content': [
            {
              'type': 'web_search_result',
              'title': 'Dart 4',
              'url': 'https://dart.dev/4',
              'page_age': '2 days ago',
              'encrypted_content': 'enc-1',
            },
            {
              'type': 'web_search_result',
              'title': 'Pub',
              'url': 'https://pub.dev',
              'encrypted_content': 'enc-2',
            },
          ],
        };
        final server = _server({
          'id': 'msg_w',
          'content': [
            serverToolUse,
            searchResult,
            {
              'type': 'text',
              'text': 'Dart 4 is out.',
              'citations': [
                {
                  'type': 'web_search_result_location',
                  'cited_text': 'Dart 4 is out',
                  'url': 'https://dart.dev/4',
                  'title': 'Dart 4',
                  'encrypted_index': 'idx',
                },
              ],
            },
          ],
          'stop_reason': 'end_turn',
          'usage': {
            'input_tokens': 10,
            'output_tokens': 5,
            'server_tool_use': {'web_search_requests': 1},
          },
        });
        await _runner(server).runAsync((context) async {
          final model = context.getBean<AnthropicChatModel>();
          const options = AnthropicChatOptions(
            webSearchTool: AnthropicWebSearchTool(
              allowedDomains: ['dart.dev', 'pub.dev'],
              maxUses: 3,
              userLocation: AnthropicWebSearchUserLocation(
                city: 'Berlin',
                country: 'DE',
                timezone: 'Europe/Berlin',
              ),
            ),
            disableParallelToolUse: true,
          );
          final response = await model.call(
            Prompt.text('News of Dart?', options: options),
          );
          final json = _json(server.lastRequest);
          expect(json['tools'], [
            {
              'name': 'web_search',
              'type': 'web_search_20260318',
              'allowed_domains': ['dart.dev', 'pub.dev'],
              'max_uses': 3,
              'user_location': {
                'city': 'Berlin',
                'country': 'DE',
                'timezone': 'Europe/Berlin',
                'type': 'approximate',
              },
            },
          ]);
          // The web search is a tool: the tool choice goes with it.
          expect(json['tool_choice'], {
            'type': 'auto',
            'disable_parallel_tool_use': true,
          });

          expect(response.metadata.values['web-search-results'], const [
            AnthropicWebSearchResult(
              title: 'Dart 4',
              url: 'https://dart.dev/4',
              pageAge: '2 days ago',
            ),
            AnthropicWebSearchResult(title: 'Pub', url: 'https://pub.dev'),
          ]);
          final citation =
              (response.metadata.values['citations']! as List).single
                  as AnthropicCitation;
          expect(citation.url, 'https://dart.dev/4');
          expect(citation.documentTitle, 'Dart 4');
          expect(citation.locationDescription, 'https://dart.dev/4');

          final output = response.result!.output;
          expect(output.parts.whereType<UnknownPart>().map((p) => p.type), [
            'server_tool_use',
            'web_search_tool_result',
          ]);
          await model.call(
            Prompt([UserMessage('News of Dart?'), output, UserMessage('More')]),
          );
          final sent = _blocks(_json(server.lastRequest), 1);
          expect(sent[0], serverToolUse);
          expect(sent[1], searchResult);
          expect(sent[2], {'type': 'text', 'text': 'Dart 4 is out.'});

          // Called directly: a model without programmatic tool calling.
          await model.call(
            Prompt.text(
              'News of Dart?',
              options: const AnthropicChatOptions(
                webSearchTool: AnthropicWebSearchTool(
                  allowedCallers: ['direct'],
                ),
              ),
            ),
          );
          expect(_json(server.lastRequest)['tools'], [
            {
              'name': 'web_search',
              'type': 'web_search_20260318',
              'allowed_callers': ['direct'],
            },
          ]);
        });
      },
    );

    test(
      'streamed: the server tool use whole with its input, the pages and '
      'the citations at the end',
      () async {
        final server = MockHttpTransport()
          ..when(HttpMethod.post, _url).respondEvents([
            const ServerSentEvent<Object?>({
              'type': 'message_start',
              'message': {
                'id': 'msg_s',
                'model': 'claude-sonnet-5-5',
                'content': <Object?>[],
                'usage': {'input_tokens': 12, 'output_tokens': 1},
              },
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_start',
              'index': 0,
              'content_block': {
                'type': 'server_tool_use',
                'id': 'srvtoolu_1',
                'name': 'web_search',
                'input': <String, Object?>{},
              },
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_delta',
              'index': 0,
              'delta': {
                'type': 'input_json_delta',
                'partial_json': '{"query": ',
              },
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_delta',
              'index': 0,
              'delta': {'type': 'input_json_delta', 'partial_json': '"dart"}'},
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_stop',
              'index': 0,
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_start',
              'index': 1,
              'content_block': {
                'type': 'web_search_tool_result',
                'tool_use_id': 'srvtoolu_1',
                'content': [
                  {
                    'type': 'web_search_result',
                    'title': 'Dart',
                    'url': 'https://dart.dev',
                    'encrypted_content': 'enc',
                  },
                ],
              },
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_stop',
              'index': 1,
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_start',
              'index': 2,
              'content_block': {'type': 'text', 'text': '', 'citations': null},
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_delta',
              'index': 2,
              'delta': {
                'type': 'citations_delta',
                'citation': {
                  'type': 'web_search_result_location',
                  'cited_text': 'Dart is a language',
                  'url': 'https://dart.dev',
                  'title': 'Dart',
                  'encrypted_index': 'i',
                },
              },
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_delta',
              'index': 2,
              'delta': {'type': 'text_delta', 'text': 'Dart is a language.'},
            }),
            const ServerSentEvent<Object?>({
              'type': 'content_block_stop',
              'index': 2,
            }),
            const ServerSentEvent<Object?>({
              'type': 'message_delta',
              'delta': {'stop_reason': 'end_turn'},
              'usage': {'output_tokens': 30},
            }),
            const ServerSentEvent<Object?>({'type': 'message_stop'}),
          ]);
        await _runner(server).runAsync((context) async {
          final model = context.getBean<AnthropicChatModel>();
          final responses = await model
              .stream(
                Prompt.text(
                  'Dart?',
                  options: const AnthropicChatOptions(
                    webSearchTool: AnthropicWebSearchTool(),
                  ),
                ),
              )
              .toList();
          expect(
            responses.expand((r) => r.result?.output.toolCalls ?? const []),
            isEmpty,
          );
          final whole = await MessageAggregator.aggregate(
            Stream.fromIterable(responses),
          );
          expect(whole.text, 'Dart is a language.');
          final unknown = whole.result!.output.parts
              .whereType<UnknownPart>()
              .toList();
          expect(unknown.map((p) => p.type), [
            'server_tool_use',
            'web_search_tool_result',
          ]);
          expect((unknown.first.payload.value! as Map)['input'], {
            'query': 'dart',
          });
          expect(whole.metadata.values['web-search-results'], const [
            AnthropicWebSearchResult(title: 'Dart', url: 'https://dart.dev'),
          ]);
          expect(whole.metadata.values['citationCount'], 1);
          expect(
            (whole.metadata.values['citations']! as List).single,
            const AnthropicCitation.webSearchResultLocation(
              'Dart is a language',
              url: 'https://dart.dev',
              documentTitle: 'Dart',
            ),
          );
        });
      },
    );
  });

  group('Agent Skills', () {
    test(
      'the container and the code execution tool, without betas (Agent '
      'Skills, the Files API and the code execution are out of beta); the '
      'headers of the options as they are',
      () async {
        final server = _server();
        await _runner(server).runAsync((context) async {
          final model = context.getBean<AnthropicChatModel>();
          await model.call(
            Prompt.text(
              'A spreadsheet of my books',
              options: AnthropicChatOptions(
                skillContainer: AnthropicSkillContainer.of([
                  'XLSX',
                  'my-skill',
                ]),
                toolCallbacks: [_FindBooks()],
              ),
            ),
          );
          var request = server.lastRequest;
          var json = _json(request);
          expect(json['container'], {
            'skills': [
              {'type': 'anthropic', 'skill_id': 'xlsx', 'version': 'latest'},
              {'type': 'custom', 'skill_id': 'my-skill', 'version': 'latest'},
            ],
          });
          final tools = json['tools']! as List;
          expect((tools.first as Map)['name'], 'findBooks');
          expect(tools.last, {
            'name': 'code_execution',
            'type': 'code_execution_20260120',
          });
          expect(request.headers['anthropic-beta'], isNull);

          await model.call(
            Prompt.text(
              'A deck',
              options: AnthropicChatOptions(
                skillContainer: AnthropicSkillContainer([
                  AnthropicSkill.pptx.toSkill('20251013'),
                ]),
                httpHeaders: const {
                  'anthropic-beta': 'context-1m-2025-08-07,skills-2025-10-02',
                  'x-trace': 't-1',
                },
                // A tool of that name: no other code execution tool.
                toolCallbacks: [_Tool('my_code_execution')],
              ),
            ),
          );
          request = server.lastRequest;
          json = _json(request);
          expect((json['container']! as Map)['skills'], [
            {'type': 'anthropic', 'skill_id': 'pptx', 'version': '20251013'},
          ]);
          expect((json['tools']! as List).map((t) => (t as Map)['name']), [
            'my_code_execution',
          ]);
          expect(
            request.headers['anthropic-beta'],
            'context-1m-2025-08-07,skills-2025-10-02',
          );
          expect(request.headers['x-trace'], 't-1');

          // Skills alone: the code execution tool is the only one.
          await model.call(
            Prompt.text(
              'A PDF',
              options: AnthropicChatOptions(
                skillContainer: AnthropicSkillContainer.of(['pdf']),
                disableParallelToolUse: true,
              ),
            ),
          );
          json = _json(server.lastRequest);
          expect(json['tools'], [
            {'name': 'code_execution', 'type': 'code_execution_20260120'},
          ]);
          expect(json.containsKey('tool_choice'), isFalse);
        });
      },
    );

    test('a container takes 1 to 8 skills', () {
      expect(() => AnthropicSkillContainer([]), throwsArgumentError);
      expect(
        () => AnthropicSkillContainer.of([for (var i = 0; i < 9; i++) 's$i']),
        throwsArgumentError,
      );
      expect(AnthropicSkill.fromId('DOCX'), AnthropicSkill.docx);
      expect(AnthropicSkill.fromId('other'), isNull);
      expect(
        AnthropicSkillRecord.of('mine', '2').toJson(),
        {'type': 'custom', 'skill_id': 'mine', 'version': '2'},
      );
    });
  });

  group('the request headers', () {
    test(
      "the defaults' and the prompt's merged, on a call and a stream",
      () async {
        final server = MockHttpTransport()
          ..when(HttpMethod.post, _url).respond(200, json: _answer);
        await _runner(server)
            .withPropertyValues([
              'spring.ai.anthropic.chat.http-headers.x-a=1',
              'spring.ai.anthropic.chat.http-headers.x-b=1',
            ])
            .runAsync((context) async {
              final model = context.getBean<AnthropicChatModel>();
              await model.call(
                Prompt.text(
                  'Hi',
                  options: const AnthropicChatOptions(
                    httpHeaders: {'x-b': '2'},
                  ),
                ),
              );
              final headers = server.lastRequest.headers;
              expect(headers['x-a'], '1');
              expect(headers['x-b'], '2');
              expect(headers['anthropic-version'], '2026-10-21');
              expect(
                model.requestHeaders(Prompt.text('Hi')),
                {'x-a': '1', 'x-b': '1'},
              );
            });

        final streaming = MockHttpTransport()
          ..when(HttpMethod.post, _url).respondEvents([
            const ServerSentEvent<Object?>({'type': 'message_stop'}),
          ]);
        await _runner(streaming).runAsync((context) async {
          await context
              .getBean<AnthropicChatModel>()
              .stream(
                Prompt.text(
                  'Hi',
                  options: const AnthropicChatOptions(
                    httpHeaders: {'x-c': '3'},
                  ),
                ),
              )
              .toList();
          expect(streaming.lastRequest.headers['x-c'], '3');
        });
      },
    );
  });

  test(
    'the options merged: documents of both, headers merged, cache options '
    'of a strategy, the rest replaced',
    () {
      final colors = AnthropicCitationDocument.plainText('Colors');
      final shapes = AnthropicCitationDocument.plainText('Shapes');
      final base = AnthropicChatOptions(
        model: 'claude-sonnet-5-5',
        stopSequences: const ['END'],
        metadata: const AnthropicMetadata(userId: 'u-1'),
        toolChoice: const AnthropicToolChoice.auto(),
        disableParallelToolUse: true,
        citationDocuments: [colors],
        cacheOptions: const AnthropicCacheOptions(
          strategy: AnthropicCacheStrategy.systemOnly,
        ),
        httpHeaders: const {'x-a': '1', 'x-b': '1'},
        skillContainer: AnthropicSkillContainer.of(['xlsx']),
        webSearchTool: const AnthropicWebSearchTool(maxUses: 1),
        effort: 'low',
      );
      final merged = base.mergedWith(
        AnthropicChatOptions(
          stopSequences: const ['STOP'],
          metadata: const AnthropicMetadata(userId: 'u-2'),
          toolChoice: const AnthropicToolChoice.any(),
          disableParallelToolUse: false,
          citationDocuments: [shapes],
          httpHeaders: const {'x-b': '2'},
          webSearchTool: const AnthropicWebSearchTool(maxUses: 2),
          outputSchema: const {'type': 'object'},
        ),
      );
      expect(merged.model, 'claude-sonnet-5-5');
      expect(merged.stopSequences, ['END', 'STOP']);
      expect(merged.metadata!.userId, 'u-2');
      expect(merged.toolChoice!.type, 'any');
      expect(merged.disableParallelToolUse, isFalse);
      expect(merged.citationDocuments, [colors, shapes]);
      // A prompt's cache options without a strategy keep the defaults'.
      expect(merged.cacheOptions.strategy, AnthropicCacheStrategy.systemOnly);
      expect(merged.httpHeaders, {'x-a': '1', 'x-b': '2'});
      expect(merged.skillContainer, same(base.skillContainer));
      expect(merged.webSearchTool!.maxUses, 2);
      expect(merged.effort, 'low');
      expect(merged.outputSchema, {'type': 'object'});

      final cached = base.mergedWith(
        const AnthropicChatOptions(
          cacheOptions: AnthropicCacheOptions(
            strategy: AnthropicCacheStrategy.conversationHistory,
          ),
        ),
      );
      expect(
        cached.cacheOptions.strategy,
        AnthropicCacheStrategy.conversationHistory,
      );
      // A portable prompt option keeps every Anthropic one.
      final portable = base.mergedWith(const ChatOptions(maxTokens: 10));
      expect(portable.maxTokens, 10);
      expect(portable.httpHeaders, base.httpHeaders);
      expect(portable.citationDocuments, [colors]);
    },
  );

  test(
    r'the output config: the effort and the schema without its $schema',
    () async {
      final server = _server();
      await _runner(server).runAsync((context) async {
        await context.getBean<AnthropicChatModel>().call(
          Prompt.text(
            'A book as JSON',
            options: const AnthropicChatOptions(
              effort: 'high',
              outputSchema: {
                r'$schema': 'https://json-schema.org/draft/2020-12/schema',
                'type': 'object',
                'properties': {
                  'author': {r'$ref': r'#/$defs/Author'},
                  'shelves': {
                    'type': 'array',
                    'items': {
                      'type': 'object',
                      'properties': {
                        'name': {'type': 'string'},
                      },
                    },
                  },
                  'note': {
                    'anyOf': [
                      {'type': 'object'},
                      {'type': 'null'},
                    ],
                  },
                  'extra': {'type': 'object', 'additionalProperties': true},
                },
                r'$defs': {
                  'Author': {'type': 'object'},
                },
              },
            ),
          ),
        );
        // Every object closed, as the API asks (it refuses an object
        // without additionalProperties: false); one that says otherwise
        // is left as it is.
        expect(_json(server.lastRequest)['output_config'], {
          'effort': 'high',
          'format': {
            'type': 'json_schema',
            'schema': {
              'type': 'object',
              'properties': {
                'author': {r'$ref': r'#/$defs/Author'},
                'shelves': {
                  'type': 'array',
                  'items': {
                    'type': 'object',
                    'properties': {
                      'name': {'type': 'string'},
                    },
                    'additionalProperties': false,
                  },
                },
                'note': {
                  'anyOf': [
                    {'type': 'object', 'additionalProperties': false},
                    {'type': 'null'},
                  ],
                },
                'extra': {'type': 'object', 'additionalProperties': true},
              },
              r'$defs': {
                'Author': {'type': 'object', 'additionalProperties': false},
              },
              'additionalProperties': false,
            },
          },
        });
      });
    },
  );

  test(
    'every spring.ai.anthropic property bound: the connection and the '
    "chat model's default options",
    () async {
      const chat = 'spring.ai.anthropic.chat';
      const web = '$chat.web-search-tool';
      const cache = '$chat.cache-options';
      final server = _server();
      await _runner(server)
          .withPropertyValues([
            'spring.ai.anthropic.timeout=90s',
            'spring.ai.anthropic.custom-headers.x-team=books',
            '$chat.max-tokens=1024',
            '$chat.metadata.user-id=u-42',
            '$chat.stop-sequences=END,STOP',
            '$chat.temperature=0.3',
            '$chat.top-p=0.9',
            '$chat.top-k=5',
            '$chat.tool-choice.type=tool',
            '$chat.tool-choice.name=findBooks',
            '$chat.disable-parallel-tool-use=true',
            '$chat.thinking.type=enabled',
            '$chat.thinking.budget-tokens=2048',
            '$chat.thinking.display=summarized',
            '$chat.output-config.effort=high',
            '$web.max-uses=2',
            '$web.allowed-callers=direct',
            '$web.allowed-domains=dart.dev,pub.dev',
            '$web.blocked-domains=example.com',
            '$web.user-location.city=Berlin',
            '$web.user-location.country=DE',
            '$web.user-location.region=Berlin',
            '$web.user-location.timezone=Europe/Berlin',
            '$chat.service-tier=standard_only',
            '$chat.inference-geo=eu',
            '$cache.strategy=SYSTEM_AND_TOOLS',
            '$cache.message-type-ttl.system=ONE_HOUR',
            '$cache.message-type-min-content-lengths.user=1000',
            '$cache.multi-block-system-caching=true',
            '$cache.cache-tool-results=true',
            '$chat.http-headers.x-request-source=test',
          ])
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final model = context.getBean<AnthropicChatModel>();
            final defaults = model.defaultOptions;
            expect(defaults.temperature, 0.3);
            expect(defaults.topP, 0.9);
            expect(defaults.topK, 5);
            final cache = defaults.cacheOptions;
            expect(cache.minContentLengthOf(MessageType.user), 1000);
            expect(cache.minContentLengthOf(MessageType.tool), 1);
            expect(
              cache.ttlOf(MessageType.user),
              AnthropicCacheTtl.fiveMinutes,
            );
            expect(cache.cacheToolResults, isTrue);

            await model.call(
              Prompt(
                [
                  SystemMessage('Rules'),
                  SystemMessage('Today'),
                  UserMessage('Hi'),
                ],
                options: AnthropicChatOptions(toolCallbacks: [_FindBooks()]),
              ),
            );
            final request = server.lastRequest;
            expect(request.readTimeout, const Duration(seconds: 90));
            expect(request.headers['x-team'], 'books');
            expect(request.headers['x-request-source'], 'test');
            final json = _json(request);
            expect(json['model'], 'claude-sonnet-5-5');
            expect(json['max_tokens'], 1024);
            expect(json['metadata'], {'user_id': 'u-42'});
            expect(json['stop_sequences'], ['END', 'STOP']);
            expect(json.containsKey('temperature'), isFalse);
            expect(json.containsKey('top_p'), isFalse);
            expect(json.containsKey('top_k'), isFalse);
            expect(json['tool_choice'], {
              'type': 'tool',
              'name': 'findBooks',
              'disable_parallel_tool_use': true,
            });
            expect(json['thinking'], {
              'type': 'enabled',
              'budget_tokens': 2048,
              'display': 'summarized',
            });
            expect(json['output_config'], {'effort': 'high'});
            expect(json['service_tier'], 'standard_only');
            expect(json['inference_geo'], 'eu');
            expect(json['system'], [
              {'type': 'text', 'text': 'Rules', 'cache_control': _oneHour},
              {'type': 'text', 'text': 'Today'},
            ]);
            final tools = json['tools']! as List;
            expect((tools.first as Map)['cache_control'], _oneHour);
            expect(tools.last, {
              'name': 'web_search',
              'type': 'web_search_20260318',
              'allowed_callers': ['direct'],
              'allowed_domains': ['dart.dev', 'pub.dev'],
              'blocked_domains': ['example.com'],
              'max_uses': 2,
              'user_location': {
                'city': 'Berlin',
                'country': 'DE',
                'region': 'Berlin',
                'timezone': 'Europe/Berlin',
                'type': 'approximate',
              },
            });
          });
    },
  );

  test('the connection: a timeout of 60 seconds unless set', () async {
    final server = _server();
    await _runner(server).runAsync((context) async {
      final model = context.getBean<AnthropicChatModel>();
      expect(
        model.defaultOptions.cacheOptions.strategy,
        AnthropicCacheStrategy.none,
      );
      expect(model.defaultOptions.webSearchTool, isNull);
      expect(model.defaultOptions.toolChoice, isNull);
      await model.call(Prompt.text('Hi'));
      expect(server.lastRequest.readTimeout, const Duration(seconds: 60));
      final json = _json(server.lastRequest);
      expect(
        json.keys,
        unorderedEquals(['model', 'max_tokens', 'messages']),
      );
    });
  });
}
