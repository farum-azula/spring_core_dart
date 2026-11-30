// Mistral AI's OCR API on the wire: the JSON of a /v1/ocr request (a
// document or an image, the options of the properties), the pages read
// back with their images and the usage, the bean of Spring AI's name, the
// connection of the chat model shared or its own, an error, the build
// switch.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/build_switch.dart';

const _url = 'https://api.mistral.ai/v1/ocr';

ApplicationContextRunner _runner(
  MockHttpTransport server, [
  List<String> properties = const [],
]) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(springBootStarterAiMistralAiOcrAutoConfiguration)
    .withPropertyValues([
      // Fields this version does not know are left, not a failure.
      'spring.json.deserialization.fail-on-unknown-properties=true',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

const Map<String, Object?> _answer = {
  'pages': [
    {
      'index': 0,
      'markdown': '# Dune\n\n![img-0.jpeg](img-0.jpeg)',
      'images': [
        {
          'id': 'img-0.jpeg',
          'top_left_x': 10,
          'top_left_y': 20,
          'bottom_right_x': 110,
          'bottom_right_y': 220,
          'image_base64': 'data:image/jpeg;base64,/9j/',
          'image_annotation': null,
        },
      ],
      'dimensions': {'dpi': 200, 'height': 2200, 'width': 1700},
      'tables': <Object?>[],
      'hyperlinks': <Object?>[],
    },
    {
      'index': 1,
      'markdown': 'Chapter one.',
      'images': <Object?>[],
      'dimensions': {'dpi': 200, 'height': 2200, 'width': 1700},
    },
  ],
  'model': 'mistral-ocr-2512',
  'document_annotation': null,
  'usage_info': {'pages_processed': 2, 'doc_size_bytes': 3002783},
};

void main() {
  test('a document read with the options of the properties, the key of '
      'spring.ai.mistralai; the pages, their images and the usage read '
      'back', () async {
    const ocr = 'spring.ai.mistralai.ocr';
    final server = MockHttpTransport()
      ..when(HttpMethod.post, _url).respond(200, json: _answer);
    await _runner(server, [
      'spring.ai.mistralai.api-key=mk-test',
      '$ocr.id=report-1',
      '$ocr.pages=0,1',
      '$ocr.include-image-base64=true',
      '$ocr.image-limit=5',
      '$ocr.image-min-size=50',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final api = context.getBeanByName('mistralOcrApi') as MistralOcrApi;
      final options = context.getBean<MistralAiOcrProperties>().toOptions();
      final entity = await api.ocr(
        MistralOcrRequest.of(
          const MistralOcrDocument.documentUrl(
            'https://files.example/dune.pdf',
            name: 'dune.pdf',
          ),
          options,
        ),
      );
      final request = server.lastRequest;
      expect(request.headers['authorization'], 'Bearer mk-test');
      expect(jsonBody(request), {
        'model': 'mistral-ocr-latest',
        'id': 'report-1',
        'document': {
          'type': 'document_url',
          'document_url': 'https://files.example/dune.pdf',
          'document_name': 'dune.pdf',
        },
        'pages': [0, 1],
        'include_image_base64': true,
        'image_limit': 5,
        'image_min_size': 50,
      });

      final response = entity.body!;
      expect(entity.statusCode.value, 200);
      expect(response.model, 'mistral-ocr-2512');
      final [first, second] = response.pages;
      expect(first.index, 0);
      expect(first.markdown, startsWith('# Dune'));
      final image = first.images.single;
      expect(image.id, 'img-0.jpeg');
      expect(
        [
          image.topLeftX,
          image.topLeftY,
          image.bottomRightX,
          image.bottomRightY,
        ],
        [10, 20, 110, 220],
      );
      expect(image.imageBase64, 'data:image/jpeg;base64,/9j/');
      expect(first.dimensions!.dpi, 200);
      expect(first.dimensions!.height, 2200);
      expect(first.dimensions!.width, 1700);
      expect(second.markdown, 'Chapter one.');
      expect(second.images, isEmpty);
      expect(response.usageInfo!.pagesProcessed, 2);
      expect(response.usageInfo!.docSizeBytes, 3002783);
    });
  });

  test("an image with the defaults: Mistral AI's latest OCR model, only "
      "what is set sent; the OCR's own connection", () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://api.eu.mistral.ai/v1/ocr',
      ).respond(200, json: _answer);
    await _runner(server, [
      'spring.ai.mistralai.api-key=mk-shared',
      'spring.ai.mistralai.base-url=https://api.us.mistral.ai',
      'spring.ai.mistralai.ocr.base-url=https://api.eu.mistral.ai',
      'spring.ai.mistralai.ocr.api-key=mk-ocr',
      'spring.ai.mistralai.ocr.model=mistral-ocr-2512',
    ]).runAsync((context) async {
      expect(context.startupFailure, isNull);
      final api = context.getBean<MistralOcrApi>();
      await api.ocr(
        MistralOcrRequest.of(
          const MistralOcrDocument.imageUrl('https://files.example/a.png'),
        ),
      );
      expect(server.lastRequest.headers['authorization'], 'Bearer mk-ocr');
      expect(jsonBody(server.lastRequest), {
        'model': 'mistral-ocr-latest',
        'document': {
          'type': 'image_url',
          'image_url': 'https://files.example/a.png',
        },
      });
      final options = context.getBean<MistralAiOcrProperties>().toOptions();
      expect(options.model, 'mistral-ocr-2512');
      expect(options.pages, isNull);
      expect(options.includeImageBase64, isNull);
    });
    expect(MistralAiOcrProperties().model, 'mistral-ocr-latest');
    expect(const MistralAiOcrOptions().model, MistralAiOcrOptions.defaultModel);
  });

  test("the chat model's base URL when the OCR has none; a 4xx is a "
      'NonTransientAiException', () async {
    final server = MockHttpTransport()
      ..when(
        HttpMethod.post,
        'https://api.us.mistral.ai/v1/ocr',
      ).respond(422, json: {'message': 'Invalid document'});
    await _runner(server, [
      'spring.ai.mistralai.api-key=mk-test',
      'spring.ai.mistralai.base-url=https://api.us.mistral.ai',
    ]).runAsync((context) async {
      await expectLater(
        context.getBean<MistralOcrApi>().ocr(
          MistralOcrRequest.of(
            const MistralOcrDocument.documentUrl('https://files.example/x'),
          ),
        ),
        throwsA(isA<NonTransientAiException>()),
      );
      expect(server.requests, hasLength(1));
    });
  });

  test('the build switch: spring.ai.model.ocr names mistral', () {
    expectBuildSwitch(
      'springBootStarterAiMistralAiOcrAutoConfiguration',
      'spring.ai.model.ocr',
      'mistral',
    );
  });
}
