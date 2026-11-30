// Ollama's embedding model on the wire: the texts of a request as one
// /api/embed (a vector each, in order), the settings of the properties
// and of a request, the connection shared with the chat model, the pull
// of the model at startup, a missing model.
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _base = 'http://localhost:11434';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiOllamaEmbeddingAutoConfiguration)
    .withPropertyValues([
      'spring.ai.ollama.embedding.model=embeddinggemma',
      'spring.json.deserialization.fail-on-unknown-properties=true',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

Map<String, Object?> _json(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

void main() {
  test('several texts: one /api/embed, a vector each in order, the usage; '
      'one text the same', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, '$_base/api/embed').respond(
        200,
        json: {
          'model': 'embeddinggemma',
          'embeddings': [
            [0.5, -0.25, 1],
            [0.0, 1.0, 0.0],
          ],
          'total_duration': 14143917,
          'load_duration': 1019500,
          'prompt_eval_count': 9,
        },
      );
    await _runner(server).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final model = context.getBean<EmbeddingModel>();
      expect(model, isA<OllamaEmbeddingModel>());
      final response = await model.embedForResponse(['Dune', 'Solaris']);

      final request = server.lastRequest;
      expect(request.headers['authorization'], isNull);
      expect(_json(request), {
        'model': 'embeddinggemma',
        'input': ['Dune', 'Solaris'],
      });
      expect(response.results, hasLength(2));
      expect(response.results.first.output, isA<Float32List>());
      expect(response.results.first.output, [0.5, -0.25, 1.0]);
      expect(response.results.last.index, 1);
      expect(response.usage.promptTokens, 9);
      expect(response.model, 'embeddinggemma');

      expect(await model.embedAll(const []), isEmpty);
      expect(server.requests, hasLength(1));
    });
  });

  test("the properties' settings under a request's own; the chat model's "
      'base URL and key', () async {
    const cloud = 'https://ollama.com';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, '$cloud/api/embed').respond(
        200,
        json: {
          'model': 'qwen3-embedding',
          'embeddings': [
            [1.0, 0.0],
          ],
        },
      );
    await _runner(server, [
      'spring.ai.ollama.base-url=$cloud',
      'spring.ai.ollama.api-key=ok-test',
      'spring.ai.ollama.embedding.truncate=false',
      'spring.ai.ollama.embedding.keep-alive=1m',
    ]).runAsync((context) async {
      final response = await context.getBean<EmbeddingModel>().call(
        EmbeddingRequest(
          ['Dune'],
          options: const OllamaEmbeddingOptions(
            model: 'qwen3-embedding',
            dimensions: 2,
            numCtx: 2048,
          ),
        ),
      );
      expect(response.results.single.output, [1.0, 0.0]);
      expect(server.lastRequest.headers['authorization'], 'Bearer ok-test');
      expect(_json(server.lastRequest), {
        'model': 'qwen3-embedding',
        'input': ['Dune'],
        'keep_alive': '1m',
        'options': {'num_ctx': 2048},
        'truncate': false,
        'dimensions': 2,
      });
    });
  });

  test("a request's runtime options of Spring AI 2.1, each sent only when "
      'set', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, '$_base/api/embed').respond(
        200,
        json: {
          'embeddings': [
            [1.0],
          ],
        },
      );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<EmbeddingModel>();
      await model.call(
        EmbeddingRequest(
          ['Dune'],
          options: const OllamaEmbeddingOptions(
            useNuma: true,
            numBatch: 8,
            numGpu: 0,
            mainGpu: 1,
            lowVram: true,
            f16Kv: false,
            logitsAll: false,
            vocabOnly: true,
            useMmap: false,
            useMlock: true,
            numThread: 4,
          ),
        ),
      );
      expect(_json(server.lastRequest)['options'], {
        'numa': true,
        'num_batch': 8,
        'num_gpu': 0,
        'main_gpu': 1,
        'low_vram': true,
        'f16_kv': false,
        'logits_all': false,
        'vocab_only': true,
        'use_mmap': false,
        'use_mlock': true,
        'num_thread': 4,
      });
      await model.call(
        EmbeddingRequest(
          ['Dune'],
          options: const OllamaEmbeddingOptions(lowVram: false),
        ),
      );
      expect(_json(server.lastRequest), {
        'model': 'embeddinggemma',
        'input': ['Dune'],
        'options': {'low_vram': false},
      });
    });
  });

  test('always pulls the model and the additional ones at startup, as '
      'spring.ai.ollama.init.embedding says', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, '$_base/api/pull').respondStream(
        200,
        () => Stream.value(
          utf8.encode('{"status":"pulling manifest"}\n{"status":"success"}\n'),
        ),
      )
      ..when(HttpMethod.get, '$_base/api/tags').respond(
        200,
        json: {
          'models': [
            {'name': 'embeddinggemma:latest'},
            {'name': 'all-minilm:latest'},
          ],
        },
      );
    await _runner(server, [
      'spring.ai.ollama.init.pull-model-strategy=always',
      'spring.ai.ollama.init.embedding.additional-models=all-minilm',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      expect(
        [
          for (final r in server.requests)
            if (r.method == HttpMethod.post) _json(r)['model'],
        ],
        ['all-minilm', 'embeddinggemma'],
      );
    });
  });

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOllamaEmbeddingAutoConfiguration,
        )
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<EmbeddingModel>().embed('x'),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.ollama.embedding.model'),
              ),
            ),
          );
        });
  });
}
