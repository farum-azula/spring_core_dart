// Google GenAI's embedding model on the wire: one text as embedContent,
// several as one batchEmbedContents (a vector each, in order), the
// settings of the properties and of a request, the connection of the chat
// model shared or its own, a missing model.
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _models = 'https://generativelanguage.googleapis.com/v1beta/models';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(
      springBootStarterAiGoogleGenAiEmbeddingAutoConfiguration,
    )
    .withPropertyValues([
      'spring.ai.google.genai.api-key=gk-test',
      'spring.ai.google.genai.embedding.text.model=gemini-embedding-001',
      'spring.json.deserialization.fail-on-unknown-properties=true',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

Map<String, Object?> _json(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

void main() {
  test('one text: embedContent, the key of spring.ai.google.genai, no task '
      'nor truncation sent by default (as Spring AI)', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        '$_models/gemini-embedding-001:embedContent',
      ).respond(
        200,
        json: {
          'embedding': {
            'values': [0.5, -0.25, 1],
          },
          'usageMetadata': {
            'promptTokenCount': 6,
            'promptTokenDetails': [
              {'modality': 'TEXT', 'tokenCount': 6},
            ],
          },
        },
      );
    await _runner(server).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final model = context.getBean<EmbeddingModel>();
      expect(model, isA<GoogleGenAiTextEmbeddingModel>());
      final response = await model.embedForResponse(['What is Dune?']);

      final request = server.lastRequest;
      expect(request.headers['x-goog-api-key'], 'gk-test');
      expect(_json(request), {
        'model': 'models/gemini-embedding-001',
        'content': {
          'parts': [
            {'text': 'What is Dune?'},
          ],
        },
      });
      final vector = response.results.single.output;
      expect(vector, isA<Float32List>());
      expect(vector, [0.5, -0.25, 1.0]);
      expect(response.usage.promptTokens, 6);
      expect(response.model, 'gemini-embedding-001');
    });
  });

  test('several texts: one batchEmbedContents, a vector each in order; the '
      "properties' settings under a request's own", () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        '$_models/gemini-embedding-2:batchEmbedContents',
      ).respond(
        200,
        json: {
          'embeddings': [
            {
              'values': [0.1, 0.2],
            },
            {
              'values': [0.3, 0.4],
            },
          ],
          'usageMetadata': {'promptTokenCount': 9},
        },
      );
    await _runner(server, [
      'spring.ai.google.genai.embedding.text.model=models/gemini-embedding-2',
      'spring.ai.google.genai.embedding.text.task-type=semantic-similarity',
      'spring.ai.google.genai.embedding.text.dimensions=768',
      'spring.ai.google.genai.embedding.text.auto-truncate=false',
    ]).runAsync((context) async {
      final model = context.getBean<GoogleGenAiTextEmbeddingModel>();
      expect(await model.dimensions(), 768);
      expect(server.requests, isEmpty);

      final response = await model.call(
        EmbeddingRequest(
          ['Dune', 'Emma'],
          options: const GoogleGenAiTextEmbeddingOptions(
            taskType: GoogleGenAiTaskType.retrievalDocument,
            title: 'Catalog',
          ),
        ),
      );
      const config = {
        'taskType': 'RETRIEVAL_DOCUMENT',
        'title': 'Catalog',
        'outputDimensionality': 768,
        'autoTruncate': false,
      };
      expect(_json(server.lastRequest), {
        'requests': [
          {
            'model': 'models/gemini-embedding-2',
            'content': {
              'parts': [
                {'text': 'Dune'},
              ],
            },
            'embedContentConfig': config,
          },
          {
            'model': 'models/gemini-embedding-2',
            'content': {
              'parts': [
                {'text': 'Emma'},
              ],
            },
            'embedContentConfig': config,
          },
        ],
      });
      expect([for (final r in response.results) r.index], [0, 1]);
      expect(response.results.last.output, [
        closeTo(0.3, 1e-6),
        closeTo(0.4, 1e-6),
      ]);
      expect(response.usage.promptTokens, 9);
    });
  });

  test(
    "the embedding's own base URL and key win over the chat model's",
    () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          'https://gemini.example/v1/models/gemini-embedding-001:embedContent',
        ).respond(
          200,
          json: {
            'embedding': {
              'values': [1.0],
            },
          },
        );
      await _runner(server, [
        'spring.ai.google.genai.base-url=https://chat.example/v1beta',
        'spring.ai.google.genai.embedding.base-url=https://gemini.example/v1',
        'spring.ai.google.genai.embedding.api-key=gk-embedding',
      ]).runAsync((context) async {
        expect(
          await context.getBean<EmbeddingModel>().embed('x'),
          [1.0],
        );
        expect(server.lastRequest.headers['x-goog-api-key'], 'gk-embedding');
      });
    },
  );

  test('a title brings RETRIEVAL_DOCUMENT; with another task it is '
      'refused', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        '$_models/gemini-embedding-001:embedContent',
      ).respond(
        200,
        json: {
          'embedding': {
            'values': [0.5],
          },
        },
      );
    await _runner(server).runAsync((context) async {
      final model = context.getBean<GoogleGenAiTextEmbeddingModel>();
      await model.call(
        EmbeddingRequest(
          ['Dune'],
          options: const GoogleGenAiTextEmbeddingOptions(title: 'Catalog'),
        ),
      );
      expect(_json(server.lastRequest)['embedContentConfig'], {
        'taskType': 'RETRIEVAL_DOCUMENT',
        'title': 'Catalog',
      });
      await expectLater(
        model.call(
          EmbeddingRequest(
            ['Dune'],
            options: const GoogleGenAiTextEmbeddingOptions(
              taskType: GoogleGenAiTaskType.retrievalQuery,
              title: 'Catalog',
            ),
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiGoogleGenAiEmbeddingAutoConfiguration,
        )
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<EmbeddingModel>().embed('x'),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.google.genai.embedding.text.model'),
              ),
            ),
          );
        });
  });
}
