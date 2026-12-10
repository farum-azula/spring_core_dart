// Ollama's chat model on the wire: the JSON of the request the mock
// transport gets (messages, images, thinking sent back, tools, options,
// think, format), the answer read back as message parts, a tool round
// trip through a ChatClient, the provider's structured output, a streamed
// answer of newline-delimited JSON cut anywhere, failures (a successful
// answer that carries an error or lacks its message), the properties,
// the pull of the model at startup and the build switches.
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

const _base = 'http://localhost:11434';
const _chat = '$_base/api/chat';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiOllamaAutoConfiguration)
    .withPropertyValues([
      'spring.ai.ollama.chat.model=qwen3:8b',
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

Map<String, Object?> _answer(
  Map<String, Object?> message, {
  String doneReason = 'stop',
}) => {
  'model': 'qwen3:8b',
  'created_at': '2026-11-28T10:00:00.123456789Z',
  'message': {'role': 'assistant', ...message},
  'done': true,
  'done_reason': doneReason,
  'total_duration': 4935886791,
  'load_duration': 534986708,
  'prompt_eval_count': 26,
  'prompt_eval_cached_count': 10,
  'prompt_eval_duration': 107345000,
  'eval_count': 7,
  'eval_duration': 4289432000,
  'logprobs': null,
  'remote_model': 'qwen3:8b',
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

// The test application's scan has every provider's chat model: Ollama's is
// the main one here.
final _ollamaMain = BeanModule('ollamaMain', [
  BeanDefinition<ChatModel>(
    name: 'mainChatModel',
    types: const [ChatModel],
    primary: true,
    source: 'ollama_chat_model_test',
    create: (r) => r.dependency<OllamaChatModel>(),
  ),
]);

// [lines] as newline-delimited JSON, cut in chunks of [size] bytes, so a
// line can end in the next chunk.
Stream<List<int>> _ndjson(List<Map<String, Object?>> lines, {int size = 7}) {
  final bytes = utf8.encode(
    [for (final line in lines) '${jsonEncode(line)}\n'].join(),
  );
  return Stream.fromIterable([
    for (var at = 0; at < bytes.length; at += size)
      bytes.sublist(at, at + size > bytes.length ? bytes.length : at + size),
  ]);
}

Map<String, Object?> _line(Map<String, Object?> message) => {
  'model': 'qwen3:8b',
  'created_at': '2026-11-28T10:00:00Z',
  'message': {'role': 'assistant', 'content': '', ...message},
  'done': false,
};

void main() {
  test('the request: system, images, thinking sent back, tool calls and '
      'results, tools, options; the answer read back', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(
        200,
        json: _answer({
          'content': 'Dune.',
          'thinking': 'Dune fits.',
          'tool_calls': [
            {
              'id': 'call_2',
              'function': {
                'index': 0,
                'name': 'findBooks',
                'arguments': {'q': 'dune'},
              },
            },
          ],
        }),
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
            const OllamaChatOptions(
              maxTokens: 512,
              temperature: 0.2,
              topK: 40,
              stopSequences: ['END'],
              numCtx: 8192,
              think: OllamaThinkOption.high,
              keepAlive: '10m',
              truncate: false,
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
      expect(request.headers['authorization'], isNull);
      expect(request.headers['accept'], 'application/json');
      expect(_json(request), {
        'model': 'qwen3:8b',
        'messages': [
          {'role': 'system', 'content': 'You recommend books.'},
          {'role': 'user', 'content': 'Something?'},
          {
            'role': 'assistant',
            'content': 'Looking.',
            'thinking': 'Let me look.',
            'tool_calls': [
              {
                'id': 'call_1',
                'function': {
                  'name': 'findBooks',
                  'arguments': {'q': 'space'},
                },
              },
            ],
          },
          {
            'role': 'tool',
            'content': '[]',
            'tool_name': 'findBooks',
            'tool_call_id': 'call_1',
          },
          {
            'role': 'user',
            'content': 'And this cover?',
            'images': [
              base64Encode([1, 2, 3]),
            ],
          },
        ],
        'stream': false,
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
        'options': {
          'num_ctx': 8192,
          'num_predict': 512,
          'top_k': 40,
          'temperature': 0.2,
          'stop': ['END'],
        },
        'think': 'high',
        'keep_alive': '10m',
        'truncate': false,
      });

      final output = response!.result!.output;
      expect(output.reasoning, 'Dune fits.');
      expect(output.text, 'Dune.');
      final call = output.toolCalls.single;
      expect(call.id, 'call_2');
      expect(call.arguments, '{"q":"dune"}');
      expect(response.result!.metadata.finishReason, 'stop');
      expect(response.result!.metadata.category, FinishReasonCategory.toolCall);
      expect(response.metadata.id, isNull);
      expect(response.metadata.model, 'qwen3:8b');
      expect(response.metadata.usage.promptTokens, 26);
      expect(response.metadata.usage.cacheReadInputTokens, 10);
      expect(response.metadata.usage.completionTokens, 7);
      expect(response.metadata.values['eval-duration'], isA<Duration>());
      expect(
        response.metadata.values['created-at'],
        '2026-11-28T10:00:00.123456789Z',
      );
    });
  });

  test('an image by address is refused: Ollama takes the bytes', () async {
    final server = MockHttpTransport();
    await _runner(server).runAsync((context) async {
      expect(
        () => context.getBean<OllamaChatModel>().call(
          Prompt([
            UserMessage(
              'x',
              media: [
                Media.uri('image/png', Uri.parse('https://img.example/a.png')),
              ],
            ),
          ]),
        ),
        throwsArgumentError,
      );
      expect(server.requests, isEmpty);
    });
  });

  test('a tool round trip through a ChatClient: the call goes back with '
      "its id, the result with the tool's name and the call's id", () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(
        200,
        json: _answer({
          'content': '',
          'tool_calls': [
            {
              'id': 'call_1',
              'function': {
                'index': 0,
                'name': 'findBooks',
                'arguments': {'q': 'dune'},
              },
            },
          ],
        }),
      )
      ..when(
        HttpMethod.post,
        _chat,
      ).respond(200, json: _answer({'content': 'Dune is in.'}));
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
      expect(response.metadata.usage.promptTokens, 52);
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
              'function': {
                'name': 'findBooks',
                'arguments': {'q': 'dune'},
              },
            },
          ],
        },
        {
          'role': 'tool',
          'content': '[]',
          'tool_name': 'findBooks',
          'tool_call_id': 'call_1',
        },
      ]);
      expect(_json(posts.last)['tools'], hasLength(1));
    });
  });

  test("the provider's structured output: entity<T>() sends the schema as "
      'format, the JSON read back; json mode from the properties', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(
        200,
        json: _answer({'content': '{"isbn":"978-0","title":"Dune"}'}),
      );
    await _runner(server)
        .withUserConfiguration($application)
        .withUserConfiguration(_ollamaMain)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final chat = context.getBean<ChatClientBuilder>().build();
          final book = await chat
              .prompt('A book')
              .call()
              .entity<Book>(useProviderStructuredOutput: true);
          expect(book.title, 'Dune');
          final json = _json(server.lastRequest);
          final format = json['format']! as Map<String, Object?>;
          expect(format['type'], 'object');
          expect((format['properties']! as Map).keys, ['isbn', 'title']);
          expect(json['messages'], [
            {'role': 'user', 'content': 'A book'},
          ]);
        });

    await _runner(server, ['spring.ai.ollama.chat.format=json']).runAsync((
      context,
    ) async {
      await context.getBean<ChatModel>().call(Prompt.text('x'));
      expect(_json(server.lastRequest)['format'], 'json');
    });
  });

  test('a streamed answer: thinking and text as they come, a tool call '
      'whole, the usage at the end, lines cut anywhere, one request', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respondStream(
        200,
        () => _ndjson([
          _line({'thinking': 'Dune '}),
          _line({'thinking': 'fits.'}),
          _line({'content': 'Du'}),
          _line({'content': 'ne'}),
          _line({
            'tool_calls': [
              {
                'id': 'call_s',
                'function': {
                  'index': 0,
                  'name': 'findBooks',
                  'arguments': {'q': 'dune'},
                },
              },
            ],
          }),
          {
            ..._answer({'content': ''}),
            'created_at': '2026-11-28T10:00:01Z',
          },
        ]),
        headers: {'content-type': 'application/x-ndjson'},
      );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<OllamaChatModel>();
      final responses = await model.stream(Prompt.text('A book?')).toList();
      expect(_json(server.lastRequest)['stream'], isTrue);
      expect(server.lastRequest.headers['accept'], 'application/x-ndjson');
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
      expect(whole.metadata.model, 'qwen3:8b');
      expect(whole.metadata.usage.promptTokens, 26);
      expect(whole.metadata.usage.completionTokens, 7);
    });
  });

  test('an error line fails the stream, worth a retry; an error status '
      "fails the call and the stream with Spring AI's exception", () async {
    final streamed = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respondStream(
        200,
        () => _ndjson([
          _line({'content': 'Du'}),
          {'error': 'an error was encountered while running the model'},
        ]),
      );
    await _runner(streamed).runAsync((context) async {
      await expectLater(
        context.getBean<OllamaChatModel>().stream(Prompt.text('x')).toList(),
        throwsA(
          isA<TransientAiException>().having(
            (e) => e.message,
            'message',
            contains('an error was encountered while running the model'),
          ),
        ),
      );
    });

    final missing = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(
        404,
        json: {'error': "model 'qwen3:8b' not found"},
      );
    await _runner(missing).runAsync((context) async {
      final model = context.getBean<OllamaChatModel>();
      await expectLater(
        model.call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => (e.cause! as RestClientResponseException).statusCode.value,
            'status',
            404,
          ),
        ),
      );
      await expectLater(
        model.stream(Prompt.text('x')).toList(),
        throwsA(isA<NonTransientAiException>()),
      );
    });
  });

  test("a successful answer that carries Ollama's error fails the call as "
      'an error line does, worth a retry; one without a message names the '
      'status, the content type and the size, never the body', () async {
    final failing = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(
        200,
        json: {'error': 'an error was encountered while running the model'},
      );
    await _runner(failing, [
      'spring.ai.retry.max-attempts=1',
      'spring.ai.retry.backoff.initial-interval=1ms',
    ]).runAsync((context) async {
      await expectLater(
        context.getBean<OllamaChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<TransientAiException>().having(
            (e) => e.message,
            'message',
            'Ollama: an error was encountered while running the model',
          ),
        ),
      );
      expect(_posts(failing), hasLength(2));
    });

    final empty = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(
        200,
        json: const <String, Object?>{},
        headers: {'Content-Type': 'application/json', 'Content-Length': '2'},
      );
    await _runner(empty).runAsync((context) async {
      await expectLater(
        context.getBean<OllamaChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            'The Ollama chat answered 200 without message '
                '(content type [application/json], 2 bytes)',
          ),
        ),
      );
      expect(_posts(empty), hasLength(1));
    });
    final marked = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(
        200,
        json: {'model': 'marker-7f3a', 'done': true},
      );
    await _runner(marked).runAsync((context) async {
      await expectLater(
        context.getBean<OllamaChatModel>().call(Prompt.text('x')),
        throwsA(
          isA<NonTransientAiException>().having(
            (e) => e.message,
            'message',
            allOf(contains('without message'), isNot(contains('marker'))),
          ),
        ),
      );
    });
  });

  test("the properties: Ollama's cloud with a key, the chat options, think "
      'as a level or on or off; nothing pulled by default', () async {
    const cloud = 'https://ollama.com';
    const chat = 'spring.ai.ollama.chat';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, '$cloud/api/chat').respond(
        200,
        json: _answer({'content': 'Ok'}),
      );
    await _runner(server, [
      'spring.ai.ollama.base-url=$cloud',
      'spring.ai.ollama.api-key=ok-test',
      '$chat.model=gpt-oss:120b',
      '$chat.num-predict=256',
      '$chat.num-ctx=4096',
      '$chat.num-gpu=1',
      '$chat.main-gpu=0',
      '$chat.use-mmap=true',
      '$chat.num-thread=8',
      '$chat.num-keep=5',
      '$chat.num-batch=2',
      '$chat.seed=42',
      '$chat.top-k=20',
      '$chat.top-p=0.9',
      '$chat.min-p=0.05',
      '$chat.repeat-last-n=33',
      '$chat.temperature=0.8',
      '$chat.repeat-penalty=1.2',
      '$chat.presence-penalty=1.5',
      '$chat.frequency-penalty=1.0',
      '$chat.stop=END,STOP',
      '$chat.keep-alive=0',
      '$chat.truncate=true',
      '$chat.think=false',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final response = await context.getBean<ChatModel>().call(
        Prompt.text('x'),
      );
      expect(response.text, 'Ok');
      expect(server.requests, hasLength(1));
      expect(server.lastRequest.headers['authorization'], 'Bearer ok-test');
      expect(_json(server.lastRequest), {
        'model': 'gpt-oss:120b',
        'messages': [
          {'role': 'user', 'content': 'x'},
        ],
        'stream': false,
        'options': {
          'num_ctx': 4096,
          'num_batch': 2,
          'num_gpu': 1,
          'main_gpu': 0,
          'use_mmap': true,
          'num_thread': 8,
          'num_keep': 5,
          'seed': 42,
          'num_predict': 256,
          'top_k': 20,
          'top_p': 0.9,
          'min_p': 0.05,
          'repeat_last_n': 33,
          'temperature': 0.8,
          'repeat_penalty': 1.2,
          'presence_penalty': 1.5,
          'frequency_penalty': 1.0,
          'stop': ['END', 'STOP'],
        },
        'think': false,
        'keep_alive': '0',
        'truncate': true,
      });

      await context.getBean<ChatModel>().call(
        Prompt.text(
          'x',
          options: OllamaChatOptions(think: OllamaThinkOption.parse('Max')),
        ),
      );
      expect(_json(server.lastRequest)['think'], 'max');
    });
  });

  test("the properties: Spring AI 2.1's other runtime options, a JSON "
      'Schema as the format, the init of the decision model; a '
      "prompt's own over them", () async {
    const chat = 'spring.ai.ollama.chat';
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        _chat,
      ).respond(200, json: _answer({'content': 'Ok'}));
    await _runner(server, [
      '$chat.use-numa=true',
      '$chat.low-vram=true',
      '$chat.f16-kv=false',
      '$chat.logits-all=true',
      '$chat.vocab-only=false',
      '$chat.use-mlock=true',
      '$chat.tfs-z=1.5',
      '$chat.typical-p=0.7',
      '$chat.mirostat=2',
      '$chat.mirostat-tau=4.5',
      '$chat.mirostat-eta=0.2',
      '$chat.penalize-newline=false',
      '$chat.format={"type":"object","required":["title"]}',
      'spring.ai.ollama.init.decision.include=false',
      'spring.ai.ollama.init.decision.additional-models=nimble',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      await context.getBean<ChatModel>().call(Prompt.text('x'));
      expect(_json(server.lastRequest), {
        'model': 'qwen3:8b',
        'messages': [
          {'role': 'user', 'content': 'x'},
        ],
        'stream': false,
        'format': {
          'type': 'object',
          'required': ['title'],
        },
        'options': {
          'numa': true,
          'low_vram': true,
          'f16_kv': false,
          'logits_all': true,
          'vocab_only': false,
          'use_mlock': true,
          'tfs_z': 1.5,
          'typical_p': 0.7,
          'mirostat': 2,
          'mirostat_tau': 4.5,
          'mirostat_eta': 0.2,
          'penalize_newline': false,
        },
      });
      final init = context.getBean<OllamaProperties>().init.decision;
      expect(init.include, isFalse);
      expect(init.additionalModels, ['nimble']);

      await context.getBean<ChatModel>().call(
        Prompt.text(
          'x',
          options: const OllamaChatOptions(
            format: 'json',
            mirostat: 0,
            tfsZ: 1,
          ),
        ),
      );
      final json = _json(server.lastRequest);
      expect(json['format'], 'json');
      expect(json['options'], containsPair('mirostat', 0));
      expect(json['options'], containsPair('tfs_z', 1));
      expect(json['options'], containsPair('use_mlock', true));
    });
  });

  test('when-missing pulls the model at startup: listed, pulled with its '
      'progress, listed again; an included model only', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, '$_base/api/tags').respond(
        200,
        json: {
          'models': [
            {
              'name': 'llama3.2:latest',
              'model': 'llama3.2:latest',
              'modified_at': '2025-05-04T17:37:44.706015396-07:00',
              'size': 2019393189,
              'digest': 'a80c',
              'details': {'format': 'gguf', 'family': 'llama'},
            },
          ],
        },
      )
      ..when(HttpMethod.post, '$_base/api/pull').respondStream(
        200,
        () => _ndjson([
          {'status': 'pulling manifest'},
          {
            'status': 'pulling a80c',
            'digest': 'a80c',
            'total': 2142590208,
            'completed': 241970,
          },
          {'status': 'verifying sha256 digest'},
          {'status': 'writing manifest'},
          {'status': 'success'},
        ]),
      )
      ..when(HttpMethod.get, '$_base/api/tags').respond(
        200,
        json: {
          'models': [
            {'name': 'llama3.2:latest'},
            {'name': 'qwen3:8b'},
          ],
        },
      );
    await _runner(server, [
      'spring.ai.ollama.init.pull-model-strategy=when-missing',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      expect(
        [for (final r in server.requests) '${r.method.name} ${r.url.path}'],
        ['get /api/tags', 'post /api/pull', 'get /api/tags'],
      );
      expect(_json(_posts(server).single), {
        'model': 'qwen3:8b',
        'stream': true,
      });
    });

    final untouched = MockHttpTransport();
    await _runner(untouched, [
      'spring.ai.ollama.init.pull-model-strategy=always',
      'spring.ai.ollama.init.chat.include=false',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      expect(untouched.requests, isEmpty);
    });
  });

  test(
    "the allow list gets the base URL's host on its port: Ollama opens "
    'localhost:11434, no other local port; Anthropic its host on 443',
    () async {
      await _runner(MockHttpTransport()).runAsync((context) async {
        final allowed = context.getBean<AllowedAddresses>()
          ..checkUrl(Uri.parse('$_base/api/chat'));
        for (final url in [
          'http://localhost:8080/actuator',
          'http://localhost:6379/',
          'https://localhost/',
        ]) {
          expect(
            () => allowed.checkUrl(Uri.parse(url)),
            throwsA(isA<FilteredHostException>()),
            reason: url,
          );
        }
      });
      await const ApplicationContextRunner()
          .withAutoConfiguration(springBootAutoConfiguration)
          .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
          .withAutoConfiguration(springBootStarterAiAutoConfiguration)
          .withAutoConfiguration(springBootStarterAiAnthropicAutoConfiguration)
          .withPropertyValues([
            'spring.ai.anthropic.api-key=sk-test',
            'spring.ai.anthropic.chat.model=claude-sonnet-5-5',
          ])
          .withBean<HttpTransport>(MockHttpTransport.new)
          .runAsync((context) async {
            final allowed = context.getBean<AllowedAddresses>()
              ..checkUrl(Uri.parse('https://api.anthropic.com/v1/messages'));
            expect(
              () => allowed.checkUrl(
                Uri.parse('https://api.anthropic.com:8443/v1/messages'),
              ),
              throwsA(isA<FilteredHostException>()),
            );
          });
    },
  );

  test('a model list without models fails the startup naming the status, '
      'the content type and the size, never the body: no list is not a '
      'missing model to pull', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, '$_base/api/tags').respond(
        200,
        json: {'error': 'marker-7f3a'},
        headers: {'Content-Type': 'application/json', 'Content-Length': '23'},
      );
    await _runner(server, [
      'spring.ai.ollama.init.pull-model-strategy=when-missing',
    ]).runAsync((context) async {
      expect(
        '${context.startupFailure}',
        allOf(
          contains(
            'The Ollama model list answered 200 without models '
            '(content type [application/json], 23 bytes)',
          ),
          isNot(contains('marker')),
        ),
      );
      expect(_posts(server), isEmpty);
    });
  });

  test('a pull that fails fails the startup', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, '$_base/api/pull').respondStream(
        200,
        () => _ndjson([
          {'status': 'pulling manifest'},
          {'error': 'pull model manifest: file does not exist'},
        ]),
      );
    await _runner(server, [
      'spring.ai.ollama.init.pull-model-strategy=always',
    ]).runAsync((context) async {
      expect(
        '${context.startupFailure}',
        contains('pull model manifest: file does not exist'),
      );
    });
  });

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiOllamaAutoConfiguration)
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<OllamaChatModel>().call(Prompt.text('x')),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.ollama.chat.model'),
              ),
            ),
          );
        });
  });

  test('the build switches: chat by spring.ai.model.chat, embeddings by '
      'spring.ai.model.embedding, both ollama, never when missing', () {
    expect(
      _buildSwitch('springBootStarterAiOllamaAutoConfiguration'),
      allOf(
        contains("'spring.ai.model.chat'"),
        contains("'ollama'"),
        contains('whenMissing: BuildInclusion.never'),
      ),
    );
    expect(
      _buildSwitch('springBootStarterAiOllamaEmbeddingAutoConfiguration'),
      allOf(
        contains("'spring.ai.model.embedding'"),
        contains("'ollama'"),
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
