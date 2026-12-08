// OpenAI's embedding model on the wire: the texts of a request as one
// /embeddings (a vector each, put back in order, one without an index at
// its position), base64 vectors, the length of the vectors, a document's
// metadata, the connection of the chat model shared or its own (Microsoft
// Foundry's and GitHub Models' too), an error, a missing model, the build
// switch.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/package_files.dart';

const _url = 'https://api.openai.com/v1/embeddings';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiOpenAiEmbeddingAutoConfiguration)
    .withPropertyValues([
      'spring.ai.openai.api-key=sk-test',
      'spring.ai.openai.embedding.model=text-embedding-3-small',
      'spring.json.deserialization.fail-on-unknown-properties=true',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

Map<String, Object?> _json(HttpRequest request) =>
    jsonDecode(utf8.decode(request.body!)) as Map<String, Object?>;

Map<String, Object?> _list(List<Map<String, Object?>> data) => {
  'object': 'list',
  'data': data,
  'model': 'text-embedding-3-small',
  'usage': {'prompt_tokens': 5, 'total_tokens': 5},
};

void main() {
  test('several texts: one /embeddings, the key of spring.ai.openai, the '
      'vectors put back in the order of the texts', () async {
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
      expect(model, isA<OpenAiEmbeddingModel>());
      final response = await model.embedForResponse(['Dune', 'Solaris']);

      final request = server.lastRequest;
      expect(request.headers['authorization'], 'Bearer sk-test');
      expect(request.headers['openai-organization'], isNull);
      expect(_json(request), {
        'model': 'text-embedding-3-small',
        'input': ['Dune', 'Solaris'],
      });
      expect(response.results.first.output, isA<Float32List>());
      expect(response.results.first.output, [0.5, -0.25]);
      expect(response.results.last.output, [0.0, 1.0]);
      expect(response.usage.promptTokens, 5);
      expect(response.usage.totalTokens, 5);
      expect(response.model, 'text-embedding-3-small');
      expect(await model.dimensions(), 1536);
    });
  });

  test("a request's options; base64 vectors and vectors without an index; "
      "a document with the metadata of metadata-mode; the embedding's own "
      'connection', () async {
    final bytes = ByteData(8)
      ..setFloat32(0, 0.5, Endian.little)
      ..setFloat32(4, -2, Endian.little);
    final server = MockHttpTransport()
      ..when(HttpMethod.post, 'https://llm.neon.test/v1/embeddings').respond(
        200,
        json: _list([
          {'embedding': base64Encode(bytes.buffer.asUint8List())},
          {
            'embedding': [1, 0],
          },
        ]),
      )
      ..when(HttpMethod.post, 'https://llm.neon.test/v1/embeddings').respond(
        200,
        json: _list([
          {
            'embedding': [1, 0],
          },
        ]),
      );
    await _runner(server, [
      'spring.ai.openai.base-url=https://api.other.test/v1',
      'spring.ai.openai.organization-id=org-shared',
      'spring.ai.openai.embedding.base-url=https://llm.neon.test/v1',
      'spring.ai.openai.embedding.api-key=sk-embedding',
      'spring.ai.openai.embedding.project-id=proj-1',
      'spring.ai.openai.embedding.dimensions=2',
      'spring.ai.openai.embedding.user=user-7',
      'spring.ai.openai.embedding.metadata-mode=ALL',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final model = context.getBean<EmbeddingModel>();
      expect(await model.dimensions(), 2);
      final response = await model.call(
        EmbeddingRequest(
          ['Dune', 'Solaris'],
          options: const OpenAiEmbeddingOptions(
            model: 'text-embedding-3-large',
            encodingFormat: OpenAiEmbeddingEncodingFormat.base64,
            extraBody: {'truncate': 'END'},
          ),
        ),
      );
      final request = server.lastRequest;
      expect(request.headers['authorization'], 'Bearer sk-embedding');
      expect(request.headers['openai-organization'], 'org-shared');
      expect(request.headers['openai-project'], 'proj-1');
      expect(_json(request), {
        'model': 'text-embedding-3-large',
        'input': ['Dune', 'Solaris'],
        'encoding_format': 'base64',
        'dimensions': 2,
        'user': 'user-7',
        'truncate': 'END',
      });
      expect(response.results.first.output, [0.5, -2]);
      expect(response.results.last.output, [1, 0]);

      await model.embedDocument(Document('Dune', metadata: {'year': 1965}));
      expect(_json(server.lastRequest)['input'], [
        Document('Dune', metadata: {'year': 1965}).formattedContent(),
      ]);
    });
  });

  test(
    'a 4xx is a NonTransientAiException with the body of the error',
    () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, _url).respond(
          400,
          json: {
            'error': {
              'message': 'Invalid model',
              'type': 'invalid_request_error',
            },
          },
        );
      await _runner(server).runAsync((context) async {
        await expectLater(
          context.getBean<EmbeddingModel>().embed('x'),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              contains('Invalid model'),
            ),
          ),
        );
      });
    },
  );

  test('without a model the call fails naming the property', () async {
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOpenAiEmbeddingAutoConfiguration,
        )
        .withBean<HttpTransport>(MockHttpTransport.new)
        .runAsync((context) async {
          await expectLater(
            context.getBean<EmbeddingModel>().embed('x'),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('spring.ai.openai.embedding.model'),
              ),
            ),
          );
        });
  });

  test('the build switch: spring.ai.model.embedding names openai, never '
      'when missing', () {
    expect(
      buildSwitch('springBootStarterAiOpenAiEmbeddingAutoConfiguration'),
      allOf(
        contains("'spring.ai.model.embedding'"),
        contains("'openai'"),
        contains('whenMissing: BuildInclusion.never'),
      ),
    );
  });

  test("Microsoft Foundry: its own deployment's path, api-version and "
      'api-key; GitHub Models of the shared flag, GITHUB_TOKEN', () async {
    const endpoint = 'https://neon-books.cognitiveservices.azure.com';
    final embedding = _list([
      {
        'object': 'embedding',
        'embedding': [0.5],
        'index': 0,
      },
    ]);
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        '$endpoint/openai/deployments/books-embeddings/embeddings'
        '?api-version=2024-10-21',
      ).respond(200, json: embedding)
      ..when(
        HttpMethod.post,
        'https://models.github.ai/inference/embeddings',
      ).respond(200, json: embedding);
    await _runner(server, [
      'spring.ai.openai.embedding.base-url=$endpoint',
      'spring.ai.openai.embedding.api-key=az-key',
      'spring.ai.openai.embedding.microsoft-deployment-name=books-embeddings',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      await context.getBean<EmbeddingModel>().embed('Dune');
      final request = server.lastRequest;
      expect(
        request.url.toString(),
        '$endpoint/openai/deployments/books-embeddings/embeddings'
        '?api-version=2024-10-21',
      );
      expect(request.headers['api-key'], 'az-key');
      expect(request.headers['authorization'], isNull);
      expect(_json(request)['model'], 'books-embeddings');
    });
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
        .withAutoConfiguration(
          springBootStarterAiOpenAiEmbeddingAutoConfiguration,
        )
        .withPropertyValues([
          'spring.ai.openai.git-hub-models=true',
          'spring.ai.openai.embedding.model=openai/text-embedding-3-small',
        ])
        .withSystemEnvironment({'GITHUB_TOKEN': 'ghp-env'})
        .withBean<HttpTransport>(() => server)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          await context.getBean<EmbeddingModel>().embed('Dune');
          final request = server.lastRequest;
          expect(
            request.url.toString(),
            'https://models.github.ai/inference/embeddings',
          );
          expect(request.headers['authorization'], 'Bearer ghp-env');
          expect(_json(request)['model'], 'openai/text-embedding-3-small');
        });
  });
}

/// The `@AutoConfigurationModule` annotation of [module], as the starter
/// writes it.
String buildSwitch(String module) {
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
