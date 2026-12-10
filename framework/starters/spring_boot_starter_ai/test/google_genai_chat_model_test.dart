// Google GenAI's chat model on the Interactions API, on the wire: the JSON
// of the request the mock transport gets (steps, files, tools, options,
// headers, store false), the answer's steps read back as message parts
// (thoughts with their signatures, server-side tools' steps, function
// calls), a tool round trip through a ChatClient, the provider's
// structured output, a streamed answer, failures (a successful answer
// that carries an error, lacks its steps or has none), the properties and
// the build switches.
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

const _url = 'https://generativelanguage.googleapis.com/v1/interactions';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiGoogleGenAiAutoConfiguration)
    .withPropertyValues([
      'spring.ai.google.genai.api-key=gk-test',
      'spring.ai.google.genai.chat.model=gemini-3.8-flash',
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

const _thought = <String, Object?>{
  'type': 'thought',
  'signature': 'sig-2',
  'summary': [
    {'type': 'text', 'text': 'Dune fits.'},
  ],
};

const _search = <String, Object?>{
  'type': 'google_search_call',
  'id': 'gs_1',
  'arguments': {
    'queries': ['dune'],
  },
  'signature': 'sig-gs',
};

const _answer = <String, Object?>{
  'id': 'v1_abc',
  'object': 'interaction',
  'model': 'gemini-3.8-flash',
  'status': 'requires_action',
  'created': '2026-11-28T10:00:00Z',
  'updated': '2026-11-28T10:00:01Z',
  'service_tier': 'standard',
  'steps': [
    _thought,
    _search,
    {
      'type': 'model_output',
      'content': [
        {
          'type': 'text',
          'text': 'Dune.',
          'annotations': [
            {
              'type': 'url_citation',
              'url': 'https://books.example/dune',
              'start_index': 0,
              'end_index': 4,
            },
          ],
        },
      ],
    },
    {
      'type': 'function_call',
      'id': 'call_2',
      'name': 'findBooks',
      'arguments': {'q': 'dune'},
    },
  ],
  'usage': {
    'total_input_tokens': 120,
    'input_tokens_by_modality': [
      {'modality': 'text', 'tokens': 120},
    ],
    'total_cached_tokens': 100,
    'total_output_tokens': 7,
    'total_thought_tokens': 20,
    'total_tool_use_tokens': 0,
    'total_tokens': 147,
  },
};

Map<String, Object?> _text(String text, {String status = 'completed'}) => {
  'id': 'v1_text',
  'object': 'interaction',
  'model': 'gemini-3.8-flash',
  'status': status,
  'steps': [
    {
      'type': 'model_output',
      'content': [
        {'type': 'text', 'text': text},
      ],
    },
  ],
  'usage': {
    'total_input_tokens': 30,
    'total_output_tokens': 5,
    'total_tokens': 35,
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

// The test application's scan has every provider's chat model: Google's
// is the main one here.
final _googleMain = BeanModule('googleGenAiMain', [
  BeanDefinition<ChatModel>(
    name: 'mainChatModel',
    types: const [ChatModel],
    primary: true,
    source: 'google_genai_chat_model_test',
    create: (r) => r.dependency<GoogleGenAiChatModel>(),
  ),
]);

ServerSentEvent<Object?> _event(Map<String, Object?> data) =>
    ServerSentEvent<Object?>(data, event: data['event_type']! as String);

const _done = ServerSentEvent<Object?>('[DONE]', event: 'done');

const _titleSchema =
    '{"type":"object","properties":{"title":{"type":"string"}}}';

void main() {
  final logs = captureLogs();

  test('the request: system, steps, files, thoughts sent back, tools, '
      'options, headers, store false; the steps read back', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _answer);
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
                payload: OpaquePayload('google', {
                  'type': 'thought',
                  'signature': 'sig-1',
                  'summary': [
                    {'type': 'text', 'text': 'Let me look.'},
                  ],
                }),
              ),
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
              Media.uri(
                'application/pdf',
                Uri.parse('https://files.example/dune.pdf'),
              ),
            ],
          )
          .options(
            const GoogleGenAiChatOptions(
              maxTokens: 2048,
              stopSequences: ['END'],
              temperature: 0.2,
              thinkingLevel: GoogleGenAiThinkingLevel.low,
              includeThoughts: true,
              serviceTier: GoogleGenAiServiceTier.flex,
              toolChoice: GoogleGenAiToolChoice(
                GoogleGenAiToolChoiceMode.any,
                allowedFunctionNames: ['findBooks'],
              ),
              safetySettings: [
                GoogleGenAiSafetySetting(
                  category: 'harassment',
                  threshold: 'block_only_high',
                ),
              ],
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
      expect(request.headers['x-goog-api-key'], 'gk-test');
      // No Api-Revision: ignored since the legacy schema went (8 June
      // 2026), and refused by a browser's preflight.
      expect(request.headers['api-revision'], isNull);
      expect(request.headers['accept'], 'application/json');
      expect(request.headers['content-type'], startsWith('application/json'));
      expect(_json(request), {
        'model': 'gemini-3.8-flash',
        'input': [
          {
            'type': 'user_input',
            'content': [
              {'type': 'text', 'text': 'Something?'},
            ],
          },
          {
            'type': 'thought',
            'signature': 'sig-1',
            'summary': [
              {'type': 'text', 'text': 'Let me look.'},
            ],
          },
          {
            'type': 'model_output',
            'content': [
              {'type': 'text', 'text': 'Looking.'},
            ],
          },
          {
            'type': 'function_call',
            'id': 'call_1',
            'name': 'findBooks',
            'arguments': {'q': 'space'},
          },
          {
            'type': 'function_result',
            'name': 'findBooks',
            'call_id': 'call_1',
            'result': [
              {'type': 'text', 'text': '[]'},
            ],
          },
          {
            'type': 'user_input',
            'content': [
              {'type': 'text', 'text': 'And this cover?'},
              {
                'type': 'image',
                'data': base64Encode([1, 2, 3]),
                'mime_type': 'image/png',
              },
              {
                'type': 'document',
                'uri': 'https://files.example/dune.pdf',
                'mime_type': 'application/pdf',
              },
            ],
          },
        ],
        'system_instruction': 'You recommend books.',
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
          },
        ],
        'generation_config': {
          'max_output_tokens': 2048,
          'stop_sequences': ['END'],
          'thinking_level': 'low',
          'thinking_summaries': 'auto',
          'tool_choice': {
            'allowed_tools': {
              'mode': 'any',
              'tools': ['findBooks'],
            },
          },
        },
        'safety_settings': [
          {'type': 'harassment', 'threshold': 'block_only_high'},
        ],
        'service_tier': 'flex',
        'store': false,
      });

      final output = response!.result!.output;
      expect(output.reasoning, 'Dune fits.');
      expect(
        output.parts.whereType<ReasoningPart>().single.payload!.value,
        _thought,
      );
      expect(output.text, 'Dune.');
      final unknown = output.parts.whereType<UnknownPart>().single;
      expect(unknown.type, 'google_search_call');
      expect(unknown.payload.value, _search);
      // Spring AI's server-side tool invocations in the message's metadata.
      expect(output.metadata['serverSideToolInvocations'], [
        {
          'type': 'toolCall',
          'id': 'gs_1',
          'toolType': 'google_search',
          'args': {
            'queries': ['dune'],
          },
        },
      ]);
      expect(
        (response.metadata.usage.nativeUsage! as GoogleGenAiUsage)
            .inputTokensByModality!
            .single
            .tokens,
        120,
      );
      final call = output.toolCalls.single;
      expect(call.id, 'call_2');
      expect(call.name, 'findBooks');
      expect(call.arguments, '{"q":"dune"}');
      expect(response.result!.metadata.finishReason, 'requires_action');
      expect(response.result!.metadata.category, FinishReasonCategory.toolCall);
      expect(response.metadata.id, 'v1_abc');
      expect(response.metadata.model, 'gemini-3.8-flash');
      expect(response.metadata.usage.promptTokens, 120);
      expect(response.metadata.usage.cacheReadInputTokens, 100);
      expect(response.metadata.usage.completionTokens, 27);
      expect(response.metadata.usage.totalTokens, 147);
    });
  });

  test('a tool round trip through a ChatClient: the steps go back as they '
      'came, the result as a function_result, the usage added', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _answer)
      ..when(HttpMethod.post, _url).respond(200, json: _text('Dune is in.'));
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
      expect(response.metadata.usage.totalTokens, 147 + 35);
      final posts = _posts(server);
      expect(posts, hasLength(2));
      expect(_json(posts.last)['input'], [
        {
          'type': 'user_input',
          'content': [
            {'type': 'text', 'text': 'A book?'},
          ],
        },
        _thought,
        _search,
        {
          'type': 'model_output',
          'content': [
            {'type': 'text', 'text': 'Dune.'},
          ],
        },
        {
          'type': 'function_call',
          'id': 'call_2',
          'name': 'findBooks',
          'arguments': {'q': 'dune'},
        },
        {
          'type': 'function_result',
          'name': 'findBooks',
          'call_id': 'call_2',
          'result': [
            {'type': 'text', 'text': '[]'},
          ],
        },
      ]);
      expect(_json(posts.last)['tools'], hasLength(1));
    });
  });

  test("the provider's structured output: entity<T>() sends the schema as "
      'response_format, the JSON read back; a media type alone', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: _text('{"isbn":"978-0","title":"Dune"}'));
    await _runner(server)
        .withUserConfiguration($application)
        .withUserConfiguration(_googleMain)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final chat = context.getBean<ChatClientBuilder>().build();
          final book = await chat
              .prompt('A book')
              .call()
              .entity<Book>(useProviderStructuredOutput: true);
          expect(book.title, 'Dune');
          final json = _json(server.lastRequest);
          final format = json['response_format']! as Map<String, Object?>;
          expect(format['type'], 'text');
          expect(format['mime_type'], 'application/json');
          final schema = format['schema']! as Map<String, Object?>;
          expect(schema['type'], 'object');
          expect((schema['properties']! as Map).keys, ['isbn', 'title']);
          expect(json['input'], [
            {
              'type': 'user_input',
              'content': [
                {'type': 'text', 'text': 'A book'},
              ],
            },
          ]);

          await context.getBean<GoogleGenAiChatModel>().call(
            Prompt.text(
              'x',
              options: const GoogleGenAiChatOptions(
                responseMimeType: 'text/plain',
              ),
            ),
          );
          expect(_json(server.lastRequest)['response_format'], {
            'type': 'text',
            'mime_type': 'text/plain',
          });
        });
  });

  test(
    'a streamed answer: thought summaries and text as they come, the '
    'thought whole with its signature, a server-side step whole, a call in '
    'pieces then whole, one request; it goes back as it came',
    () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respondEvents([
          _event({
            'event_type': 'interaction.created',
            'event_id': 'e1',
            'interaction': {
              'id': 'v1_s',
              'status': 'in_progress',
              'object': 'interaction',
              'model': 'gemini-3.8-flash',
            },
          }),
          _event({
            'event_type': 'interaction.status_update',
            'interaction_id': 'v1_s',
            'status': 'in_progress',
          }),
          _event({
            'event_type': 'step.start',
            'index': 0,
            'step': {
              'type': 'thought',
              'signature': '',
              'summary': [
                {'type': 'text', 'text': 'Dune '},
              ],
            },
          }),
          _event({
            'event_type': 'step.delta',
            'index': 0,
            'delta': {
              'type': 'thought_summary',
              'content': {'type': 'text', 'text': 'fits.'},
            },
          }),
          _event({
            'event_type': 'step.delta',
            'index': 0,
            'delta': {'type': 'thought_signature', 'signature': 'sig-s'},
          }),
          _event({'event_type': 'step.stop', 'index': 0}),
          _event({
            'event_type': 'step.start',
            'index': 1,
            'step': {
              'type': 'model_output',
              'content': [
                {'type': 'text', 'text': 'Du'},
              ],
            },
          }),
          _event({
            'event_type': 'step.delta',
            'index': 1,
            'delta': {'type': 'text', 'text': 'ne'},
          }),
          _event({
            'event_type': 'step.delta',
            'index': 1,
            'delta': {
              'type': 'text_annotation_delta',
              'annotations': [
                {'type': 'url_citation', 'url': 'https://books.example'},
              ],
            },
          }),
          _event({'event_type': 'step.stop', 'index': 1}),
          _event({
            'event_type': 'step.start',
            'index': 2,
            'step': {
              'type': 'google_search_call',
              'id': 'gs_s',
              'signature': '',
            },
          }),
          _event({
            'event_type': 'step.delta',
            'index': 2,
            'delta': {
              'type': 'google_search_call',
              'arguments': {
                'queries': ['dune'],
              },
              'signature': 'sig-gs',
            },
          }),
          _event({'event_type': 'step.stop', 'index': 2}),
          _event({
            'event_type': 'step.start',
            'index': 3,
            'step': {
              'type': 'function_call',
              'id': 'call_s',
              'name': 'findBooks',
              'arguments': <String, Object?>{},
            },
          }),
          _event({
            'event_type': 'step.delta',
            'index': 3,
            'delta': {'type': 'arguments_delta', 'arguments': '{"q":'},
          }),
          _event({
            'event_type': 'step.delta',
            'index': 3,
            'delta': {'type': 'arguments_delta', 'arguments': '"dune"}'},
          }),
          _event({'event_type': 'step.stop', 'index': 3}),
          _event({
            'event_type': 'interaction.completed',
            'interaction': {
              'id': 'v1_s',
              'status': 'requires_action',
              'object': 'interaction',
              'model': 'gemini-3.8-flash',
              'created': '2026-11-28T10:00:00Z',
              'usage': {
                'total_input_tokens': 12,
                'total_output_tokens': 30,
                'total_thought_tokens': 5,
                'total_tokens': 47,
              },
            },
          }),
          _done,
        ])
        ..when(HttpMethod.post, _url).respond(200, json: _text('Dune is in.'));
      await _runner(server).runAsync((context) async {
        final model = context.getBean<GoogleGenAiChatModel>();
        final responses = await model.stream(Prompt.text('A book?')).toList();
        final request = server.lastRequest;
        expect(_json(request)['stream'], isTrue);
        expect(_json(request)['store'], isFalse);
        expect(request.headers['accept'], contains('text/event-stream'));
        expect(_posts(server), hasLength(1));
        expect(responses.map((r) => r.text).where((t) => t.isNotEmpty), [
          'Du',
          'ne',
        ]);

        final whole = await MessageAggregator.aggregate(
          Stream.fromIterable(responses),
        );
        final output = whole.result!.output;
        expect(whole.text, 'Dune');
        expect(output.reasoning, 'Dune fits.');
        const thought = {
          'type': 'thought',
          'signature': 'sig-s',
          'summary': [
            {'type': 'text', 'text': 'Dune '},
            {'type': 'text', 'text': 'fits.'},
          ],
        };
        expect(
          output.parts.whereType<ReasoningPart>().single.payload!.value,
          thought,
        );
        const search = {
          'type': 'google_search_call',
          'id': 'gs_s',
          'signature': 'sig-gs',
          'arguments': {
            'queries': ['dune'],
          },
        };
        final unknown = output.parts.whereType<UnknownPart>().single;
        expect(unknown.payload.value, search);
        expect(output.metadata['serverSideToolInvocations'], [
          {
            'type': 'toolCall',
            'id': 'gs_s',
            'toolType': 'google_search',
            'args': {
              'queries': ['dune'],
            },
          },
        ]);
        final call = output.toolCalls.single;
        expect(call.id, 'call_s');
        expect(call.name, 'findBooks');
        expect(call.arguments, '{"q":"dune"}');
        expect(whole.result!.metadata.finishReason, 'requires_action');
        expect(whole.result!.metadata.category, FinishReasonCategory.toolCall);
        expect(whole.metadata.id, 'v1_s');
        expect(whole.metadata.model, 'gemini-3.8-flash');
        expect(whole.metadata.usage.promptTokens, 12);
        expect(whole.metadata.usage.completionTokens, 35);
        expect(whole.metadata.usage.totalTokens, 47);

        await model.call(
          Prompt([
            UserMessage('A book?'),
            output,
            ToolResponseMessage([
              const ToolResultPart(
                id: 'call_s',
                name: 'findBooks',
                result: '[]',
              ),
            ]),
          ]),
        );
        expect(_json(server.lastRequest)['input'], [
          {
            'type': 'user_input',
            'content': [
              {'type': 'text', 'text': 'A book?'},
            ],
          },
          thought,
          {
            'type': 'model_output',
            'content': [
              {'type': 'text', 'text': 'Dune'},
            ],
          },
          search,
          {
            'type': 'function_call',
            'id': 'call_s',
            'name': 'findBooks',
            'arguments': {'q': 'dune'},
          },
          {
            'type': 'function_result',
            'name': 'findBooks',
            'call_id': 'call_s',
            'result': [
              {'type': 'text', 'text': '[]'},
            ],
          },
        ]);
      });
    },
  );

  test('an error event fails the stream, a timeout worth a retry, a bad '
      'request not; a blocked answer is filtered', () async {
    Future<Object?> streamFailure(Map<String, Object?> error) async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respondEvents([
          _event({'event_type': 'error', 'error': error}),
          _done,
        ]);
      Object? failure;
      await _runner(server).runAsync((context) async {
        try {
          await context
              .getBean<GoogleGenAiChatModel>()
              .stream(Prompt.text('x'))
              .toList();
        } on Exception catch (e) {
          failure = e;
        }
      });
      return failure;
    }

    expect(
      await streamFailure({
        'code': 'gateway_timeout',
        'message': 'Deadline expired before operation could complete.',
      }),
      isA<TransientAiException>(),
    );
    expect(
      await streamFailure({'code': 'invalid_request', 'message': 'Bad'}),
      isA<NonTransientAiException>().having(
        (e) => e.message,
        'message',
        'invalid_request: Bad',
      ),
    );

    final blocked = MockHttpTransport()
      ..when(HttpMethod.post, _url).respondEvents([
        _event({
          'event_type': 'error',
          'error': {'code': 'safety', 'message': 'Blocked'},
        }),
        _done,
      ]);
    await _runner(blocked).runAsync((context) async {
      final whole = await MessageAggregator.aggregate(
        context.getBean<GoogleGenAiChatModel>().stream(Prompt.text('x')),
      );
      expect(whole.result!.metadata.finishReason, 'safety');
      expect(whole.result!.metadata.category, FinishReasonCategory.filtered);
    });
  });

  test('a failed interaction: filtered when blocked (entity<T>() fails '
      'clearly), else its error, retried when transient', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'id': 'v1_f',
          'status': 'failed',
          'steps': <Object?>[],
          'errors': [
            {'code': 'prohibited_content', 'message': 'Blocked'},
          ],
        },
      )
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'id': 'v1_g',
          'status': 'failed',
          'steps': <Object?>[],
          'errors': [
            {'code': 'service_unavailable', 'message': 'Overloaded'},
          ],
        },
      );
    await _runner(server, [
          'spring.ai.retry.max-attempts=1',
          'spring.ai.retry.backoff.initial-interval=1ms',
        ])
        .withUserConfiguration($application)
        .withUserConfiguration(_googleMain)
        .runAsync((context) async {
          final chat = context.getBean<ChatClientBuilder>().build();
          await expectLater(
            chat.prompt('x').call().entity<Book>(),
            throwsA(
              isA<ContentFilteredException>().having(
                (e) => e.finishReason,
                'finishReason',
                'prohibited_content',
              ),
            ),
          );
          await expectLater(
            context.getBean<GoogleGenAiChatModel>().call(Prompt.text('x')),
            throwsA(isA<TransientAiException>()),
          );
          expect(server.requests, hasLength(3));
        });
  });

  test("an error status fails the call and the stream with Spring AI's "
      'exception, its cause the status', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        429,
        json: {
          'error': {
            'code': 'rate_limit_exceeded',
            'message': 'Too many requests',
          },
        },
      );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<GoogleGenAiChatModel>();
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

  test("a successful answer that carries Google's error fails the call as "
      'an error event does, sent once', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'error': {'message': 'quota'},
        },
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<GoogleGenAiChatModel>().call(Prompt.text('x')),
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
  });

  test('an interaction without steps fails the call naming the status, the '
      'content type and the size, never the body; a failed one without '
      'steps is read as failed', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: const <String, Object?>{},
        headers: {'Content-Type': 'application/json', 'Content-Length': '2'},
      );
    await _runner(server).runAsync((context) async {
      await expectLater(
        context.getBean<GoogleGenAiChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'The Google GenAI interaction answered 200 without steps '
                '(content type [application/json], 2 bytes)',
          ),
        ),
      );
      expect(_posts(server), hasLength(1));
    });
    final marked = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {'id': 'v1-marker-7f3a', 'status': 'completed'},
      );
    await _runner(marked).runAsync((context) async {
      await expectLater(
        context.getBean<GoogleGenAiChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            allOf(contains('without steps'), isNot(contains('marker'))),
          ),
        ),
      );
    });
    final blocked = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'id': 'v1_b',
          'status': 'failed',
          'errors': [
            {'code': 'prohibited_content', 'message': 'Blocked'},
          ],
        },
      );
    await _runner(blocked).runAsync((context) async {
      final response = await context.getBean<GoogleGenAiChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.result!.metadata.category, FinishReasonCategory.filtered);
      expect(response.result!.output.parts, isEmpty);
      expect(logs.atLevel(SpringLogLevel.warning), isEmpty);
    });
  });

  test('steps there and empty: one generation without parts, carrying its '
      'end, and one warning', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _url,
      ).respond(200, json: {..._text('Ok'), 'steps': <Object?>[]});
    await _runner(server).runAsync((context) async {
      final response = await context.getBean<GoogleGenAiChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.results, hasLength(1));
      expect(response.result!.output.parts, isEmpty);
      expect(
        response.result!.metadata.category,
        FinishReasonCategory.completed,
      );
      expect(response.metadata.usage.totalTokens, 35);
      expect(logs.atLevel(SpringLogLevel.warning), [
        isA<SpringLogRecord>().having(
          (r) => r.message,
          'message',
          'No steps returned for the Google GenAI interaction of '
              'gemini-3.8-flash',
        ),
      ]);
    });
  });

  test('the properties: base URL, store, thinking, tool choice, service '
      'tier; sampling options not sent', () async {
    const v1 = 'https://generativelanguage.googleapis.com/v1';
    const chat = 'spring.ai.google.genai.chat';
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        '$v1/interactions',
      ).respond(200, json: _text('Ok'));
    await _runner(server, [
      'spring.ai.google.genai.base-url=$v1',
      '$chat.store=true',
      '$chat.max-output-tokens=512',
      '$chat.thinking-level=HIGH',
      '$chat.include-thoughts=false',
      '$chat.response-mime-type=text/plain',
      '$chat.service-tier=PRIORITY',
      '$chat.tool-choice.mode=VALIDATED',
      '$chat.tool-choice.allowed-function-names=findBooks,reserve',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final response = await context.getBean<ChatModel>().call(
        Prompt.text(
          'x',
          options: const ChatOptions(temperature: 0.2, topP: 0.9, topK: 40),
        ),
      );
      expect(response.text, 'Ok');
      expect(_json(server.lastRequest), {
        'model': 'gemini-3.8-flash',
        'input': [
          {
            'type': 'user_input',
            'content': [
              {'type': 'text', 'text': 'x'},
            ],
          },
        ],
        'generation_config': {
          'max_output_tokens': 512,
          'thinking_level': 'high',
          'thinking_summaries': 'none',
          'tool_choice': {
            'allowed_tools': {
              'mode': 'validated',
              'tools': ['findBooks', 'reserve'],
            },
          },
        },
        'response_format': {'type': 'text', 'mime_type': 'text/plain'},
        'service_tier': 'priority',
        'store': true,
      });

      await context.getBean<ChatModel>().call(
        Prompt.text(
          'x',
          options: const GoogleGenAiChatOptions(
            store: false,
            toolChoice: GoogleGenAiToolChoice(
              GoogleGenAiToolChoiceMode.none,
              allowedFunctionNames: ['findBooks'],
            ),
          ),
        ),
      );
      final json = _json(server.lastRequest);
      expect(json['store'], isFalse);
      expect((json['generation_config']! as Map)['tool_choice'], 'none');
    });
  });

  test("Google Search grounding, labels, safety settings in Spring AI's "
      'names, the stop sequences and the response schema from the '
      "properties; the search's call and result in the metadata; the "
      'basic usage without the extended metadata', () async {
    const chat = 'spring.ai.google.genai.chat';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: {
          'id': 'v1_g',
          'object': 'interaction',
          'model': 'gemini-3.8-flash',
          'status': 'completed',
          'steps': [
            _search,
            {
              'type': 'google_search_result',
              'call_id': 'gs_1',
              'signature': 'sig-gr',
              'result': [
                {'url': 'https://books.example/dune', 'title': 'Dune'},
              ],
            },
            {
              'type': 'model_output',
              'content': [
                {'type': 'text', 'text': '{"title":"Dune"}'},
              ],
            },
          ],
          'usage': {
            'total_input_tokens': 40,
            'total_cached_tokens': 10,
            'total_output_tokens': 6,
            'total_tokens': 46,
            'grounding_tool_count': [
              {'type': 'google_search', 'count': 1},
            ],
          },
        },
      );
    await _runner(server, [
      '$chat.google-search-retrieval=true',
      '$chat.labels.team=books',
      '$chat.labels.env=test',
      '$chat.safety-settings[0].category=HARM_CATEGORY_HARASSMENT',
      '$chat.safety-settings[0].threshold=BLOCK_NONE',
      '$chat.safety-settings[1].category=dangerous_content',
      '$chat.safety-settings[1].threshold=block_only_high',
      '$chat.safety-settings[1].method=SEVERITY',
      '$chat.stop-sequences=END,STOP',
      '$chat.response-schema=$_titleSchema',
      '$chat.include-extended-usage-metadata=false',
      '$chat.temperature=0.3',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final response = await context.getBean<GoogleGenAiChatModel>().call(
        Prompt.text('A book?'),
      );
      expect(_json(server.lastRequest), {
        'model': 'gemini-3.8-flash',
        'input': [
          {
            'type': 'user_input',
            'content': [
              {'type': 'text', 'text': 'A book?'},
            ],
          },
        ],
        'tools': [
          {'type': 'google_search'},
        ],
        'generation_config': {
          'stop_sequences': ['END', 'STOP'],
        },
        'response_format': {
          'type': 'text',
          'mime_type': 'application/json',
          'schema': {
            'type': 'object',
            'properties': {
              'title': {'type': 'string'},
            },
          },
        },
        'safety_settings': [
          {'type': 'harassment', 'threshold': 'off'},
          {
            'type': 'dangerous_content',
            'threshold': 'block_only_high',
            'method': 'severity',
          },
        ],
        'labels': {'team': 'books', 'env': 'test'},
        'store': false,
      });
      final output = response.result!.output;
      expect(output.text, '{"title":"Dune"}');
      expect(output.parts.whereType<UnknownPart>().map((p) => p.type), [
        'google_search_call',
        'google_search_result',
      ]);
      expect(output.metadata['serverSideToolInvocations'], [
        {
          'type': 'toolCall',
          'id': 'gs_1',
          'toolType': 'google_search',
          'args': {
            'queries': ['dune'],
          },
        },
        {
          'type': 'toolResponse',
          'id': 'gs_1',
          'toolType': 'google_search',
          'response': [
            {'url': 'https://books.example/dune', 'title': 'Dune'},
          ],
        },
      ]);
      final usage = response.metadata.usage;
      expect(usage.promptTokens, 40);
      expect(usage.totalTokens, 46);
      expect(usage.cacheReadInputTokens, isNull);
      expect(usage.nativeUsage, isNull);

      // A prompt's own options win: function tools first, then the
      // search; the extended usage back; no labels when empty.
      await context.getBean<GoogleGenAiChatModel>().call(
        Prompt.text(
          'x',
          options: GoogleGenAiChatOptions(
            toolCallbacks: [_FindBooks()],
            labels: const {},
            includeExtendedUsageMetadata: true,
          ),
        ),
      );
      final json = _json(server.lastRequest);
      expect(
        (json['tools']! as List).map((t) => (t as Map)['type']),
        ['function', 'google_search'],
      );
      expect(json, isNot(contains('labels')));
    });
  });

  test('a safety setting without a threshold or a response schema that is '
      'no JSON object fails the start naming the property', () async {
    const chat = 'spring.ai.google.genai.chat';
    for (final (properties, named) in [
      (['$chat.safety-settings[0].category=harassment'], 'safety-settings[0]'),
      (['$chat.response-schema=[1]'], 'response-schema'),
    ]) {
      await _runner(MockHttpTransport(), properties).runAsync((context) {
        expect(context.startupFailure, isNotNull);
        expect('${context.startupFailure}', contains(named));
      });
    }
  });

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiGoogleGenAiAutoConfiguration)
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<GoogleGenAiChatModel>().call(Prompt.text('x')),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.google.genai.chat.model'),
              ),
            ),
          );
        });
  });

  test('the build switches: chat by spring.ai.model.chat, embeddings by '
      'spring.ai.model.embedding.text, both google-genai, never when '
      'missing', () {
    expect(
      _buildSwitch('springBootStarterAiGoogleGenAiAutoConfiguration'),
      allOf(
        contains("'spring.ai.model.chat'"),
        contains("'google-genai'"),
        contains('whenMissing: BuildInclusion.never'),
      ),
    );
    expect(
      _buildSwitch('springBootStarterAiGoogleGenAiEmbeddingAutoConfiguration'),
      allOf(
        contains("'spring.ai.model.embedding.text'"),
        contains("'google-genai'"),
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
