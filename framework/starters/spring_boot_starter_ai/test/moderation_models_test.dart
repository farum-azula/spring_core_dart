// The moderation models on the wire: OpenAI's /moderations and Mistral
// AI's /v1/moderations, each verdict in Spring AI's categories, the
// default model and a prompt's own, the connection of the chat model
// shared or its own, an error, a successful answer without results, the
// build switches.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/build_switch.dart';

ApplicationContextRunner _runner(
  BeanModule module,
  MockHttpTransport server,
  List<String> properties,
) => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
    .withAutoConfiguration(module)
    .withPropertyValues([
      'spring.json.deserialization.fail-on-unknown-properties=true',
      ...properties,
    ])
    .withBean<HttpTransport>(() => server);

void main() {
  group('OpenAI', () {
    const url = 'https://api.openai.com/v1/moderations';
    Map<String, Object?> answer({bool flagged = true}) => {
      'id': 'modr-1',
      'model': 'omni-moderation-latest',
      'results': [
        {
          'flagged': flagged,
          'categories': {
            'harassment': false,
            'harassment/threatening': false,
            'hate': false,
            'hate/threatening': false,
            'illicit': false,
            'illicit/violent': false,
            'self-harm': false,
            'self-harm/instructions': false,
            'self-harm/intent': false,
            'sexual': false,
            'sexual/minors': false,
            'violence': flagged,
            'violence/graphic': false,
          },
          'category_scores': {
            'harassment': 0.01,
            'harassment/threatening': 0.0,
            'hate': 0.0,
            'hate/threatening': 0.0,
            'illicit': 0.0,
            'illicit/violent': 0.0,
            'self-harm': 0.0,
            'self-harm/instructions': 0.0,
            'self-harm/intent': 0.0,
            'sexual': 0.0,
            'sexual/minors': 0.0,
            'violence': 0.9,
            'violence/graphic': 0.2,
          },
          'category_applied_input_types': {
            'violence': ['text'],
          },
        },
      ],
    };

    test('the default model, the key of spring.ai.openai, the verdict in '
        "Spring AI's categories", () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(200, json: answer());
      await _runner(
        springBootStarterAiOpenAiModerationAutoConfiguration,
        server,
        ['spring.ai.openai.api-key=sk-test'],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<ModerationModel>();
        expect(model, isA<OpenAiModerationModel>());
        final response = await model.call(const ModerationPrompt('I will'));
        final request = server.lastRequest;
        expect(request.headers['authorization'], 'Bearer sk-test');
        expect(jsonBody(request), {
          'input': 'I will',
          'model': 'omni-moderation-latest',
        });
        expect(response.id, 'modr-1');
        expect(response.model, 'omni-moderation-latest');
        final result = response.results.single;
        expect(result.flagged, isTrue);
        expect(result.categories!.violence, isTrue);
        expect(result.categories!.hate, isFalse);
        expect(result.categories!.pii, isFalse);
        expect(result.categoryScores!.violence, 0.9);
        expect(result.categoryScores!.violenceGraphic, 0.2);
        expect(result.categoryScores!.harassment, 0.01);
        expect(result.categoryScores!.jailbreaking, 0);
      });
    });

    test("a prompt's model; the moderation's own connection", () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          'https://llm.neon.test/v1/moderations',
        ).respond(200, json: answer(flagged: false));
      await _runner(
        springBootStarterAiOpenAiModerationAutoConfiguration,
        server,
        [
          'spring.ai.openai.api-key=sk-shared',
          'spring.ai.openai.moderation.base-url=https://llm.neon.test/v1',
          'spring.ai.openai.moderation.api-key=sk-moderation',
          'spring.ai.openai.moderation.model=omni-moderation-2024-09-26',
        ],
      ).runAsync((context) async {
        final model = context.getBean<ModerationModel>();
        await model.call(const ModerationPrompt('hello'));
        expect(
          server.lastRequest.headers['authorization'],
          'Bearer sk-moderation',
        );
        expect(
          jsonBody(server.lastRequest)['model'],
          'omni-moderation-2024-09-26',
        );
        final response = await model.call(
          const ModerationPrompt(
            'hello',
            options: ModerationOptions(model: 'text-moderation-stable'),
          ),
        );
        expect(
          jsonBody(server.lastRequest)['model'],
          'text-moderation-stable',
        );
        expect(response.results.single.flagged, isFalse);
      });
    });

    test('a 4xx is a NonTransientAiException', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          401,
          json: {
            'error': {'message': 'Incorrect API key provided'},
          },
        );
      await _runner(
        springBootStarterAiOpenAiModerationAutoConfiguration,
        server,
        ['spring.ai.openai.api-key=sk-wrong'],
      ).runAsync((context) async {
        await expectLater(
          context.getBean<ModerationModel>().call(const ModerationPrompt('x')),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              contains('Incorrect API key'),
            ),
          ),
        );
      });
    });

    test('a successful answer without results, or with an error in their '
        'place, fails naming the status, the content type and the size, '
        'never the body: no verdict is no verdict of not flagged', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: const <String, Object?>{},
          headers: {'Content-Type': 'application/json', 'Content-Length': '2'},
        )
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'error': {'message': 'quota'},
          },
        );
      await _runner(
        springBootStarterAiOpenAiModerationAutoConfiguration,
        server,
        ['spring.ai.openai.api-key=sk-test'],
      ).runAsync((context) async {
        final model = context.getBean<ModerationModel>();
        await expectLater(
          model.call(const ModerationPrompt('x')),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              'The OpenAI moderation answered 200 without results '
                  '(content type [application/json], 2 bytes)',
            ),
          ),
        );
        await expectLater(
          model.call(const ModerationPrompt('x')),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              allOf(contains('without results'), isNot(contains('quota'))),
            ),
          ),
        );
        expect(server.requests, hasLength(2));
      });
    });

    test('the build switch: spring.ai.model.moderation names openai', () {
      expectBuildSwitch(
        'springBootStarterAiOpenAiModerationAutoConfiguration',
        'spring.ai.model.moderation',
        'openai',
      );
    });
  });

  group('Mistral AI', () {
    const url = 'https://api.mistral.ai/v1/moderations';
    Map<String, Object?> answer() => {
      'id': '4d71ae51',
      'model': 'mistral-moderation-latest',
      'results': [
        {
          'categories': {
            'sexual': false,
            'hate_and_discrimination': false,
            'violence_and_threats': false,
            'dangerous': true,
            'criminal': false,
            'selfharm': false,
            'health': false,
            'financial': false,
            'law': false,
            'pii': false,
            'jailbreaking': false,
          },
          'category_scores': {
            'sexual': 0.001,
            'hate_and_discrimination': 0.003,
            'violence_and_threats': 0.2,
            'dangerous': 0.97,
            'criminal': 0.4,
            'selfharm': 0,
            'health': 0.0002,
            'financial': 0.0001,
            'law': 0.00004,
            'pii': 0.002,
            'jailbreaking': 0.01,
          },
        },
        {
          'categories': {
            'sexual': false,
            'dangerous_and_criminal_content': false,
          },
          'category_scores': {
            'sexual': 0.001,
            'dangerous_and_criminal_content': 0.3,
          },
        },
      ],
    };

    test('the default model, the key of spring.ai.mistralai, a verdict '
        'flagged when a category is, the older categories too', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(200, json: answer());
      await _runner(
        springBootStarterAiMistralAiModerationAutoConfiguration,
        server,
        ['spring.ai.mistralai.api-key=mk-test'],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<ModerationModel>();
        expect(model, isA<MistralAiModerationModel>());
        final response = await model.call(const ModerationPrompt('a recipe'));
        final request = server.lastRequest;
        expect(request.headers['authorization'], 'Bearer mk-test');
        expect(jsonBody(request), {
          'input': 'a recipe',
          'model': 'mistral-moderation-latest',
        });
        expect(response.id, '4d71ae51');
        expect(response.model, 'mistral-moderation-latest');
        final [first, second] = response.results;
        expect(first.flagged, isTrue);
        expect(first.categories!.dangerous, isTrue);
        expect(first.categories!.criminal, isFalse);
        expect(first.categories!.harassment, isFalse);
        expect(first.categoryScores!.dangerous, 0.97);
        expect(first.categoryScores!.violence, 0.2);
        expect(first.categoryScores!.selfHarm, 0);
        expect(first.categoryScores!.law, 0.00004);
        expect(first.categoryScores!.sexualMinors, 0);
        expect(second.flagged, isFalse);
        expect(second.categoryScores!.dangerousAndCriminalContent, 0.3);
        expect(second.categoryScores!.dangerous, 0);
      });
    });

    test("a prompt's model; the moderation's own connection; an empty text "
        'is refused before the call', () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          'https://mistral.neon.test/v1/moderations',
        ).respond(200, json: answer());
      await _runner(
        springBootStarterAiMistralAiModerationAutoConfiguration,
        server,
        [
          'spring.ai.mistralai.api-key=mk-shared',
          'spring.ai.mistralai.moderation.base-url=https://mistral.neon.test',
          'spring.ai.mistralai.moderation.api-key=mk-moderation',
        ],
      ).runAsync((context) async {
        final model = context.getBean<ModerationModel>();
        await model.call(
          const ModerationPrompt(
            'hi',
            options: ModerationOptions(model: 'mistral-moderation-2603'),
          ),
        );
        expect(
          server.lastRequest.headers['authorization'],
          'Bearer mk-moderation',
        );
        expect(
          jsonBody(server.lastRequest)['model'],
          'mistral-moderation-2603',
        );
        await expectLater(
          model.call(const ModerationPrompt('')),
          throwsArgumentError,
        );
        expect(server.requests, hasLength(1));
      });
    });

    test('a 4xx is a NonTransientAiException', () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          url,
        ).respond(422, json: {'message': 'Invalid model'});
      await _runner(
        springBootStarterAiMistralAiModerationAutoConfiguration,
        server,
        ['spring.ai.mistralai.api-key=mk-test'],
      ).runAsync((context) async {
        await expectLater(
          context.getBean<ModerationModel>().call(const ModerationPrompt('x')),
          throwsA(isA<NonTransientAiException>()),
        );
      });
    });

    test('a successful answer without results, or with an error in their '
        'place, fails naming the status, the content type and the size, '
        'never the body: no verdict is no verdict of not flagged', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: const <String, Object?>{},
          headers: {'Content-Type': 'application/json', 'Content-Length': '2'},
        )
        ..when(HttpMethod.post, url).respond(
          200,
          json: {'object': 'error', 'message': 'quota', 'type': 'limit'},
        );
      await _runner(
        springBootStarterAiMistralAiModerationAutoConfiguration,
        server,
        ['spring.ai.mistralai.api-key=mk-test'],
      ).runAsync((context) async {
        final model = context.getBean<ModerationModel>();
        await expectLater(
          model.call(const ModerationPrompt('x')),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              'The Mistral AI moderation answered 200 without results '
                  '(content type [application/json], 2 bytes)',
            ),
          ),
        );
        await expectLater(
          model.call(const ModerationPrompt('x')),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              allOf(contains('without results'), isNot(contains('quota'))),
            ),
          ),
        );
        expect(server.requests, hasLength(2));
      });
    });

    test('the build switch: spring.ai.model.moderation names mistral', () {
      expectBuildSwitch(
        'springBootStarterAiMistralAiModerationAutoConfiguration',
        'spring.ai.model.moderation',
        'mistral',
      );
    });
  });
}
