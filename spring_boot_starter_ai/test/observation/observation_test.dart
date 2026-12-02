// The observations of Spring AI 2.1: a provider's chat model call and
// stream (`gen_ai.client.operation` with the `gen_ai.*` keys), an
// embedding call, a `ChatClient` call and stream with an observation per
// advisor and the model's inside, each tool call (its content only with
// `include-content`), the vector store's operations, the token usage
// metric, the logging handlers switched on by their properties with a
// warning, and nothing made without a handler.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _chat = 'http://localhost:11434/api/chat';
const _embeddings = 'https://api.mistral.ai/v1/embeddings';

/// Every observation that stopped, in the order it stopped.
final class _Recorder extends ObservationHandler {
  final List<ObservationContext> stopped = [];

  @override
  void onStop(ObservationContext context) => stopped.add(context);

  ObservationContext named(String name) =>
      stopped.singleWhere((context) => context.contextualName == name);

  List<String?> get names => [
    for (final context in stopped) context.contextualName,
  ];
}

ApplicationContextRunner _runner(
  MockHttpTransport server,
  _Recorder recorder, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiOllamaAutoConfiguration)
    .withAutoConfiguration(
      springBootStarterAiMistralAiEmbeddingAutoConfiguration,
    )
    .withAutoConfiguration(
      springBootStarterAiChatPromptLoggingAutoConfiguration,
    )
    .withAutoConfiguration(
      springBootStarterAiChatCompletionLoggingAutoConfiguration,
    )
    .withAutoConfiguration(
      springBootStarterAiChatClientPromptLoggingAutoConfiguration,
    )
    .withAutoConfiguration(
      springBootStarterAiChatClientCompletionLoggingAutoConfiguration,
    )
    .withAutoConfiguration(
      springBootStarterAiVectorStoreResponseLoggingAutoConfiguration,
    )
    .withAutoConfiguration(springBootStarterAiErrorLoggingAutoConfiguration)
    .withPropertyValues([
      'spring.ai.ollama.chat.model=qwen3:8b',
      'spring.ai.mistralai.api-key=mk-test',
      'spring.ai.mistralai.embedding.model=mistral-embed',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server)
    .withBean<ObservationHandler>(() => recorder);

Map<String, Object?> _answer(String text) => {
  'model': 'qwen3:8b',
  'created_at': '2026-11-28T10:00:00Z',
  'message': {'role': 'assistant', 'content': text},
  'done': true,
  'done_reason': 'stop',
  'prompt_eval_count': 26,
  'eval_count': 7,
};

Stream<List<int>> _ndjson(List<Map<String, Object?>> lines) => Stream.value(
  utf8.encode([for (final line in lines) '${jsonEncode(line)}\n'].join()),
);

Map<String, String> _high(ObservationContext context) =>
    AiObservationContext.of(context)!.highCardinalityKeyValues;

final class _WordEmbeddings extends BatchingEmbeddingModel {
  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async => [
    for (final text in texts) Float32List.fromList([text.length.toDouble(), 1]),
  ];
}

final class _Tagged extends BaseAdvisor {
  const _Tagged();

  @override
  ChatClientRequest before(ChatClientRequest request, AdvisorChain chain) =>
      request;

  @override
  ChatClientResponse after(ChatClientResponse response, AdvisorChain chain) =>
      response;

  @override
  String get name => 'SimpleLoggerAdvisor';

  @override
  int get order => 0;
}

void main() {
  final logs = captureLogs();

  test("a provider's chat model call: gen_ai.client.operation with the "
      "low- and high-cardinality keys of Spring AI's convention", () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(200, json: _answer('Dune.'));
    final recorder = _Recorder();
    await _runner(server, recorder).runAsync((context) async {
      final model = context.getBean<OllamaChatModel>();
      await model.call(
        Prompt.text(
          'A book?',
          options: const OllamaChatOptions(
            temperature: 0.7,
            topK: 40,
            stopSequences: ['END'],
          ),
        ),
      );
      final observation = recorder.stopped.single;
      expect(observation.name, 'gen_ai.client.operation');
      expect(observation.contextualName, 'chat qwen3:8b');
      expect(observation.lowCardinalityKeyValues, {
        'gen_ai.operation.name': 'chat',
        'gen_ai.system': 'ollama',
        'gen_ai.request.model': 'qwen3:8b',
        'gen_ai.response.model': 'qwen3:8b',
      });
      expect(_high(observation), {
        'gen_ai.request.stop_sequences': '["END"]',
        'gen_ai.request.temperature': '0.7',
        'gen_ai.request.top_k': '40',
        'gen_ai.response.finish_reasons': '["stop"]',
        'gen_ai.usage.input_tokens': '26',
        'gen_ai.usage.output_tokens': '7',
        'gen_ai.usage.total_tokens': '33',
      });
      final chat = ChatModelObservationContext.of(observation)!;
      expect(chat.streaming, isFalse);
      expect(chat.response!.text, 'Dune.');
      expect(observation.error, isNull);
    });
  });

  test("a provider's stream: one observation per listen, the whole answer "
      'its response, gen_ai.request.stream', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respondStream(
        200,
        () => _ndjson([
          {
            'model': 'qwen3:8b',
            'message': {'role': 'assistant', 'content': 'Du'},
            'done': false,
          },
          {..._answer('ne.')},
        ]),
      );
    final recorder = _Recorder();
    await _runner(server, recorder).runAsync((context) async {
      final stream = context.getBean<OllamaChatModel>().stream(
        Prompt.text('A book?'),
      );
      expect(recorder.stopped, isEmpty);
      final chunks = await stream.toList();
      expect(chunks, hasLength(2));
      final observation = recorder.stopped.single;
      expect(_high(observation)['gen_ai.request.stream'], 'true');
      expect(_high(observation)['gen_ai.usage.total_tokens'], '33');
      expect(
        ChatModelObservationContext.of(observation)!.response!.text,
        'Dune.',
      );
    });
  });

  test("a failed call is recorded as the observation's error, and logged "
      'with include-error-logging', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(400, json: {'error': 'bad'});
    final recorder = _Recorder();
    await _runner(server, recorder, [
      'spring.ai.chat.observations.include-error-logging=true',
    ]).runAsync((context) async {
      await expectLater(
        context.getBean<OllamaChatModel>().call(Prompt.text('x')),
        throwsA(isA<NonTransientAiException>()),
      );
      expect(recorder.stopped.single.error, isA<NonTransientAiException>());
      expect(
        recorder
            .stopped
            .single
            .lowCardinalityKeyValues['gen_ai.response.model'],
        'none',
      );
      final errors = logs.atLevel(SpringLogLevel.error);
      expect(errors.single.message, 'Traced Error: ');
      expect(errors.single.error, isA<NonTransientAiException>());
    });
  });

  test('an embedding call: gen_ai.client.operation of the embedding '
      'operation', () async {
    final server = MockHttpTransport()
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
    final recorder = _Recorder();
    await _runner(server, recorder).runAsync((context) async {
      await context.getBean<EmbeddingModel>().call(
        EmbeddingRequest(
          ['Dune'],
          options: const MistralAiEmbeddingOptions(dimensions: 2),
        ),
      );
      final observation = recorder.named('embedding mistral-embed');
      expect(observation.name, 'gen_ai.client.operation');
      expect(observation.lowCardinalityKeyValues, {
        'gen_ai.operation.name': 'embedding',
        'gen_ai.system': 'mistral_ai',
        'gen_ai.request.model': 'mistral-embed',
        'gen_ai.response.model': 'mistral-embed',
      });
      expect(_high(observation), {
        'gen_ai.request.embedding.dimensions': '2',
        'gen_ai.usage.input_tokens': '2',
        'gen_ai.usage.total_tokens': '2',
      });
      expect(EmbeddingModelObservationContext.of(observation), isNotNull);
    });
  });

  test('a ChatClient call: its observation, one per advisor inside it, the '
      "model's inside the last; each tool call inside the tool loop, "
      'without its content', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(
        200,
        json: {
          ..._answer(''),
          'message': {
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
        },
      )
      ..when(HttpMethod.post, _chat).respond(200, json: _answer('Dune.'));
    final recorder = _Recorder();
    final findBooks = FunctionToolCallback<Map<String, Object?>, Object?>(
      name: 'findBooks',
      description: 'Finds books',
      inputSchema: const {'type': 'object'},
      function: (input, _) => ['Dune'],
    );
    await _runner(server, recorder).runAsync((context) async {
      final chat = context.getBean<ChatClientBuilder>().build();
      final text = await chat
          .prompt('A book?')
          .advisors(
            [const _Tagged()],
            params: {
              DefaultChatClientObservationConvention.conversationIdKey: 'c-7',
            },
          )
          .tools([findBooks])
          .call()
          .content();
      expect(text, 'Dune.');
      // Spring AI's contextual name of `Tool Calling Advisor`.
      const toolLoop = 'tool _calling ';
      expect(recorder.names, [
        'chat qwen3:8b',
        'call',
        'simple_logger',
        'execute_tool findBooks',
        'chat qwen3:8b',
        'call',
        'simple_logger',
        toolLoop,
        'spring_ai chat_client',
      ]);
      final client = recorder.named('spring_ai chat_client');
      expect(client.name, 'spring.ai.chat.client');
      expect(client.parent, isNull);
      expect(client.lowCardinalityKeyValues, {
        'gen_ai.operation.name': 'framework',
        'gen_ai.system': 'spring_ai',
        'spring.ai.kind': 'chat_client',
        'spring.ai.chat.client.stream': 'false',
      });
      expect(_high(client), {
        'spring.ai.chat.client.advisors':
            '["Tool Calling Advisor", "SimpleLoggerAdvisor", "call"]',
        'spring.ai.chat.client.conversation.id': 'c-7',
        'spring.ai.chat.client.tool.names': '["findBooks"]',
      });
      final loop = recorder.named(toolLoop);
      expect(loop.name, 'spring.ai.advisor');
      expect(loop.parent, same(client));
      final loggers = recorder.stopped.where(
        (observation) => observation.contextualName == 'simple_logger',
      );
      for (final logger in loggers) {
        expect(logger.parent, same(loop));
        expect(logger.lowCardinalityKeyValues, {
          'gen_ai.operation.name': 'framework',
          'gen_ai.system': 'spring_ai',
          'spring.ai.kind': 'advisor',
          'spring.ai.advisor.name': 'SimpleLoggerAdvisor',
        });
        expect(_high(logger), {'spring.ai.advisor.order': '0'});
      }
      final tool = recorder.named('execute_tool findBooks');
      expect(tool.name, 'spring.ai.tool');
      expect(tool.parent, same(loop));
      expect(tool.lowCardinalityKeyValues, {
        'gen_ai.operation.name': 'execute_tool',
        'gen_ai.system': 'spring_ai',
        'spring.ai.kind': 'tool_call',
        'spring.ai.tool.type': 'function',
        'spring.ai.tool.definition.name': 'findBooks',
      });
      expect(_high(tool), {
        'spring.ai.tool.definition.description': 'Finds books',
        'spring.ai.tool.definition.schema': '{"type":"object"}',
        'spring.ai.tool.call.id': 'call_1',
      });
      expect(
        ToolCallingObservationContext.of(tool)!.toolCallResult,
        '["Dune"]',
      );
      final models = [
        for (final observation in recorder.stopped)
          if (observation.name == 'gen_ai.client.operation') observation,
      ];
      expect(models, hasLength(2));
      for (final model in models) {
        expect(model.parent!.contextualName, 'call');
        expect(model.parent!.parent!.contextualName, 'simple_logger');
      }
      expect(
        AdvisorObservationContext.of(
          recorder.stopped[1],
        )!.chatClientResponse!.chatResponse!.hasToolCalls,
        isTrue,
      );
    });
  });

  test('spring.ai.tools.observations.include-content puts the arguments '
      'and the result into the keys, with a warning', () async {
    final recorder = _Recorder();
    final manager = DefaultToolCallingManager(
      observationRegistry: ObservationRegistry(handlers: [recorder]),
      observationFilter: const ToolCallingContentObservationFilter(),
    );
    final model = MockChatModel()
      ..respondToolCalls([
        const ToolCallPart(id: 'c1', name: 'echo', arguments: '{"q":"x"}'),
      ])
      ..respond('ok');
    await ChatClient.builder(model)
        .toolCallingAdvisor(ToolCallingAdvisor(manager: manager))
        .build()
        .prompt('x')
        .tools([
          FunctionToolCallback<Map<String, Object?>, Object?>(
            name: 'echo',
            description: 'Echoes',
            inputSchema: const {'type': 'object'},
            function: (input, _) => input,
          ),
        ])
        .call()
        .content();
    expect(_high(recorder.stopped.single), {
      'spring.ai.tool.definition.description': 'Echoes',
      'spring.ai.tool.definition.schema': '{"type":"object"}',
      'spring.ai.tool.call.id': 'c1',
      'spring.ai.tool.call.arguments': '{"q":"x"}',
      'spring.ai.tool.call.result': '{"q":"x"}',
    });

    await _runner(MockHttpTransport(), _Recorder(), [
      'spring.ai.tools.observations.include-content=true',
    ]).runAsync((context) async {
      expect(
        (context.getBean<ToolCallingManager>() as DefaultToolCallingManager)
            .observationFilter,
        isA<ToolCallingContentObservationFilter>(),
      );
      expect(
        logs.messages,
        contains(startsWith('You have enabled the inclusion of the tool call')),
      );
    });
    await _runner(MockHttpTransport(), _Recorder()).runAsync((context) async {
      expect(
        (context.getBean<ToolCallingManager>() as DefaultToolCallingManager)
            .observationFilter,
        isNull,
      );
    });
  });

  test('a ChatClient stream: one observation per listen, its advisors and '
      "the model's inside", () async {
    final recorder = _Recorder();
    final model = MockChatModel()..respondStream(['Du', 'ne.']);
    final chat = ChatClient.builder(
      model,
      observationRegistry: ObservationRegistry(handlers: [recorder]),
    ).build();
    final stream = chat.prompt('x').advisors([const _Tagged()]).stream();
    expect(recorder.stopped, isEmpty);
    expect(await stream.content().join(), 'Dune.');
    expect(recorder.names, [
      'stream',
      'simple_logger',
      'tool _calling ',
      'spring_ai chat_client',
    ]);
    final client = recorder.named('spring_ai chat_client');
    expect(
      client.lowCardinalityKeyValues['spring.ai.chat.client.stream'],
      'true',
    );
    expect(recorder.named('tool _calling ').parent, same(client));
    expect(
      recorder.named('stream').parent,
      same(recorder.named('simple_logger')),
    );
    expect(
      ChatClientObservationContext.of(client)!.response!.chatResponse!.text,
      'ne.',
    );
  });

  test("the vector store's operations: db.vector.client.operation, the "
      'query text only when asked for', () async {
    final recorder = _Recorder();
    final registry = ObservationRegistry(handlers: [recorder]);
    final store = SimpleVectorStore(
      _WordEmbeddings(),
      observationRegistry: registry,
    );
    await store.add([Document('Dune', id: 'd1'), Document('Emma', id: 'd2')]);
    await store.similaritySearch(
      const SearchRequest(query: 'secret question', topK: 1),
    );
    await store.delete(['d2']);
    expect(recorder.names, ['simple add', 'simple query', 'simple delete']);
    final query = recorder.named('simple query');
    expect(query.name, 'db.vector.client.operation');
    expect(query.lowCardinalityKeyValues, {
      'spring.ai.kind': 'vector_store',
      'db.system': 'simple',
      'db.operation.name': 'query',
    });
    expect(_high(query), {
      'db.collection.name': 'in-memory-map',
      'db.search.similarity_metric': 'cosine',
      'db.vector.query.similarity_threshold': '0.0',
      'db.vector.query.top_k': '1',
    });
    expect(
      VectorStoreObservationContext.of(query)!.queryResponse,
      hasLength(1),
    );

    final open = _Recorder();
    await SimpleVectorStore(
      _WordEmbeddings(),
      observationRegistry: ObservationRegistry(handlers: [open]),
      observationConvention: const DefaultVectorStoreObservationConvention(
        includeQueryContent: true,
      ),
    ).similaritySearch(const SearchRequest(query: 'secret question'));
    expect(
      _high(open.stopped.single)['db.vector.query.content'],
      'secret question',
    );
  });

  test('the token usage metric: with an AiMeterRegistry bean the tokens of '
      'every call are counted, by type and the tags', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(200, json: _answer('Dune.'));
    final meters = SimpleAiMeterRegistry();
    await _runner(
      server,
      _Recorder(),
    ).withBean<AiMeterRegistry>(() => meters).runAsync((context) async {
      final model = context.getBean<OllamaChatModel>();
      await model.call(Prompt.text('A book?'));
      await model.call(Prompt.text('Another?'));
      const name = 'gen_ai.client.token.usage';
      expect(meters.count(name, {'gen_ai.token.type': 'input'}), 52);
      expect(meters.count(name, {'gen_ai.token.type': 'output'}), 14);
      expect(
        meters.count(name, {
          'gen_ai.token.type': 'total',
          'gen_ai.system': 'ollama',
          'gen_ai.request.model': 'qwen3:8b',
        }),
        66,
      );
      expect(meters.counters, hasLength(3));
    });
    await _runner(server, _Recorder()).runAsync((context) async {
      expect(context, isNot(hasBean<ChatModelMeterObservationHandler>()));
    });
  });

  test('the logging handlers: none by default; each property makes its '
      'own, with a warning, and it logs the content', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _chat).respond(200, json: _answer('Dune.'));
    await _runner(server, _Recorder()).runAsync((context) async {
      expect(
        context,
        isNot(hasBean<ChatModelPromptContentObservationHandler>()),
      );
      expect(context, isNot(hasBean<ChatClientCompletionObservationHandler>()));
      expect(context, isNot(hasBean<ErrorLoggingObservationHandler>()));
      await context
          .getBean<ChatClientBuilder>()
          .build()
          .prompt('A?')
          .call()
          .content();
      expect(logs.messages.where((m) => m.contains('Content')), isEmpty);
    });
    await _runner(server, _Recorder(), [
      'spring.ai.chat.observations.log-prompt=true',
      'spring.ai.chat.observations.log-completion=true',
      'spring.ai.chat.client.observations.log-prompt=true',
      'spring.ai.chat.client.observations.log-completion=true',
      'spring.ai.vectorstore.observations.log-query-response=true',
      'spring.ai.chat.observations.include-error-logging=true',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final warnings = [
        for (final record in logs.atLevel(SpringLogLevel.warning))
          record.message,
      ];
      expect(
        warnings.where((m) => m.startsWith('You have enabled logging out')),
        hasLength(5),
      );
      await context
          .getBean<ChatClientBuilder>()
          .build()
          .prompt('A?')
          .call()
          .content();
      expect(logs.messages, contains('Chat Model Prompt Content:\n["A?"]'));
      expect(logs.messages, contains('Chat Model Completion:\n["Dune."]'));
      expect(
        logs.messages,
        contains('Chat Client Prompt Content:\n["user":"A?"]'),
      );
      expect(logs.messages, contains('Chat Client Completion:\n["Dune."]'));
      expect(context, hasBean<VectorStoreQueryResponseObservationHandler>());
      expect(context, hasBean<ErrorLoggingObservationHandler>());
    });
  });

  test('without a handler nothing is made: the noop registry and a registry '
      'without handlers give the work as it is', () async {
    final model = MockChatModel()..respond('ok');
    for (final registry in [
      ObservationRegistry.noop,
      ObservationRegistry(),
    ]) {
      final observations = ChatModelObservations('ollama', registry: registry);
      final work = Future.syncValue(ChatResponse(const []));
      expect(
        observations.call(Prompt.text('x'), const ChatOptions(), () => work),
        same(work),
      );
      const stream = Stream<ChatResponse>.empty();
      expect(
        observations.stream(
          Prompt.text('x'),
          const ChatOptions(),
          () => stream,
        ),
        same(stream),
      );
      expect(
        await ChatClient.builder(
          model,
          observationRegistry: registry,
        ).build().prompt('x').call().content(),
        'ok',
      );
    }
  });
}
