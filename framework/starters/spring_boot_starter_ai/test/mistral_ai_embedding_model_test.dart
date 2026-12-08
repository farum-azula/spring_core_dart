// Mistral AI's embedding model on the wire: the texts of a request as one
// /v1/embeddings (a vector each, put back in order), the length of the
// vectors, a document's metadata, the connection of the chat model shared
// or its own, a missing model.
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const _url = 'https://api.mistral.ai/v1/embeddings';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(
      springBootStarterAiMistralAiEmbeddingAutoConfiguration,
    )
    .withPropertyValues([
      'spring.ai.mistralai.api-key=mk-test',
      'spring.ai.mistralai.embedding.model=mistral-embed',
      'spring.json.deserialization.fail-on-unknown-properties=true',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

Map<String, Object?> _json(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

Map<String, Object?> _list(List<Map<String, Object?>> data) => {
  'id': 'emb-1',
  'object': 'list',
  'data': data,
  'model': 'mistral-embed',
  'usage': {
    'prompt_tokens': 9,
    'completion_tokens': 0,
    'total_tokens': 9,
    'prompt_audio_seconds': null,
  },
};

void main() {
  test('several texts: one /v1/embeddings, the key of spring.ai.mistralai, '
      'the vectors put back in the order of the texts', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _list([
          {
            'object': 'embedding',
            'embedding': [0.0, 1.0],
            'index': 1,
          },
          {
            'object': 'embedding',
            'embedding': [0.5, -0.25],
            'index': 0,
          },
        ]),
      );
    await _runner(server).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final model = context.getBean<EmbeddingModel>();
      expect(model, isA<MistralAiEmbeddingModel>());
      final response = await model.embedForResponse(['Dune', 'Solaris']);

      final request = server.lastRequest;
      expect(request.headers['authorization'], 'Bearer mk-test');
      expect(_json(request), {
        'model': 'mistral-embed',
        'input': ['Dune', 'Solaris'],
      });
      expect(response.results.first.output, isA<Float32List>());
      expect(response.results.first.output, [0.5, -0.25]);
      expect(response.results.last.output, [0.0, 1.0]);
      expect(response.usage.promptTokens, 9);
      expect(response.model, 'mistral-embed');
      expect(await model.dimensions(), 1024);
    });
  });

  test("a request's model and length; a document with the metadata of "
      "metadata-mode; the embedding's own base URL and key", () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://api.eu.mistral.ai/v1/embeddings',
      ).respond(
        200,
        json: _list([
          {
            'embedding': [1.0, 0.0],
            'index': 0,
          },
        ]),
      );
    await _runner(server, [
      'spring.ai.mistralai.base-url=https://api.us.mistral.ai',
      'spring.ai.mistralai.embedding.base-url=https://api.eu.mistral.ai',
      'spring.ai.mistralai.embedding.api-key=mk-embedding',
      'spring.ai.mistralai.embedding.metadata-mode=ALL',
    ]).runAsync((context) async {
      final model = context.getBean<EmbeddingModel>();
      await model.call(
        EmbeddingRequest(
          ['Dune'],
          options: const MistralAiEmbeddingOptions(
            model: 'codestral-embed',
            dimensions: 256,
          ),
        ),
      );
      expect(
        server.lastRequest.headers['authorization'],
        'Bearer mk-embedding',
      );
      expect(_json(server.lastRequest), {
        'model': 'codestral-embed',
        'input': ['Dune'],
        'output_dimension': 256,
      });

      await model.embedDocument(Document('Dune', metadata: {'year': 1965}));
      expect(
        _json(server.lastRequest)['input'],
        [
          Document('Dune', metadata: {'year': 1965}).formattedContent(),
        ],
      );
    });
  });

  test('the encoding format of the properties sent, a vector in base64 '
      "read back; a request's own format over it", () async {
    final bytes = ByteData(8)
      ..setFloat32(0, 0.5, Endian.little)
      ..setFloat32(4, -2, Endian.little);
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(
        200,
        json: _list([
          {
            'embedding': base64Encode(bytes.buffer.asUint8List()),
            'index': 0,
          },
        ]),
      );
    await _runner(server, [
      'spring.ai.mistralai.embedding.encoding-format=base64',
      'spring.ai.mistralai.embedding.dimensions=256',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final model = context.getBean<EmbeddingModel>();
      expect(await model.dimensions(), 256);
      final response = await model.embedForResponse(['Dune']);
      expect(_json(server.lastRequest), {
        'model': 'mistral-embed',
        'input': ['Dune'],
        'encoding_format': 'base64',
        'output_dimension': 256,
      });
      expect(response.results.single.output, [0.5, -2.0]);

      server
          .when(HttpMethod.post, _url)
          .respond(
            200,
            json: _list([
              {
                'embedding': [1.0],
                'index': 0,
              },
            ]),
          );
      await model.call(
        EmbeddingRequest(
          ['Dune'],
          options: const MistralAiEmbeddingOptions(
            encodingFormat: MistralAiEmbeddingEncodingFormat.float,
          ),
        ),
      );
      expect(_json(server.lastRequest)['encoding_format'], 'float');
    });
  });

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiMistralAiEmbeddingAutoConfiguration,
        )
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<EmbeddingModel>().embed('x'),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.mistralai.embedding.model'),
              ),
            ),
          );
        });
  });
}
