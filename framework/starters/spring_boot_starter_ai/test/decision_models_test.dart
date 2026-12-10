// The decision models on the wire: OpenAI's /decisions and Ollama's
// /v1/systemone (the System One protocol), each question kind asked and
// answered, the inputs (text, fields, a conversation), the response's id
// and usage, a prompt's model, the checks of the answers, a missing
// model, the build switches; two decision models side by side.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/build_switch.dart';

const _toolIndexType =
    'spring.ai.chat.client.tool-search-advisor.tool-index-type';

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

DecisionPrompt _ticket(DecisionInput input, {DecisionOptions? options}) =>
    DecisionPrompt(
      input,
      {
        'refund': YesNoQuestion(
          'Is a refund being requested?',
          whenYes: 'The customer wants money back',
        ),
        'team': ChoiceQuestion('Which team should handle this?', {
          'billing': 'Payments and refunds',
          'technical': null,
        }),
        'urgency': ScoreQuestion('How urgent is this?', [
          ScoreLevel('Routine'),
          ScoreLevel('Soon', description: 'Within a day'),
          ScoreLevel('Immediate'),
        ]),
      },
      options: options,
    );

void main() {
  group('OpenAI', () {
    const url = 'https://api.openai.com/v1/decisions';
    Map<String, Object?> answer() => {
      'model': 'gpt-6-luna',
      'answers': [
        {'type': 'predicate', 'name': 'refund', 'probability': 0.97},
        {
          'type': 'choice',
          'name': 'team',
          'choice': 'billing',
          'confidence': 0.8,
          'probabilities': [
            {'value': 'billing', 'probability': 0.9},
            {'value': 'technical', 'probability': 0.1},
          ],
        },
        {
          'type': 'score',
          'score': 1.2,
          'confidence': 0.6,
          'probabilities': [
            {'value': 0, 'label': 'Routine', 'probability': 0.1},
            {'value': 1, 'label': 'Soon', 'probability': 0.6},
            {'value': 2, 'label': 'Immediate', 'probability': 0.3},
          ],
        },
      ],
      'usage': {
        'input_tokens': 120,
        'output_tokens': 3,
        'total_tokens': 123,
        'input_tokens_details': {'cached_tokens': 100, 'cache_write_tokens': 0},
      },
    };

    test('a text: the questions in order, each kind answered, an answer '
        'without a name at its position, the x-request-id as the id', () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          url,
        ).respond(200, json: answer(), headers: {'x-request-id': 'req_42'});
      await _runner(
        springBootStarterAiOpenAiDecisionAutoConfiguration,
        server,
        [
          'spring.ai.openai.api-key=sk-test',
          'spring.ai.openai.decision.model=gpt-6-luna',
          'spring.ai.openai.decision.safety-identifier=user-hash',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<DecisionModel>();
        expect(model, isA<OpenAiDecisionModel>());
        final response = await model.call(
          _ticket(DecisionInput.text('My card was charged twice.')),
        );
        final request = server.lastRequest;
        expect(request.headers['authorization'], 'Bearer sk-test');
        expect(jsonBody(request), {
          'model': 'gpt-6-luna',
          'input': 'My card was charged twice.',
          'questions': [
            {
              'type': 'predicate',
              'name': 'refund',
              'instructions':
                  'Is a refund being requested?\n'
                  'Answer "yes" if: The customer wants money back',
            },
            {
              'type': 'choice',
              'name': 'team',
              'instructions': 'Which team should handle this?',
              'choices': [
                {'value': 'billing', 'description': 'Payments and refunds'},
                {'value': 'technical'},
              ],
            },
            {
              'type': 'score',
              'name': 'urgency',
              'instructions': 'How urgent is this?',
              'levels': [
                {'label': 'Routine'},
                {'label': 'Soon', 'description': 'Within a day'},
                {'label': 'Immediate'},
              ],
            },
          ],
          'safety_identifier': 'user-hash',
        });
        expect(response.yesNo('refund').probability, 0.97);
        expect(response.choice('team').value, 'billing');
        expect(response.choice('team').probabilityOf('technical'), 0.1);
        expect(response.choice('team').confidence, 0.8);
        expect(response.score('urgency').value, 1.2);
        expect(response.score('urgency').probabilities, [0.1, 0.6, 0.3]);
        expect(response.score('urgency').nearestLevel, 1);
        expect(response.metadata.id, 'req_42');
        expect(response.metadata.model, 'gpt-6-luna');
        expect(response.metadata.usage.promptTokens, 120);
        expect(response.metadata.usage.cacheReadInputTokens, 100);
      });
    });

    test('fields: a user message of text parts; a refusal; a choice not '
        'offered fails', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          200,
          json: {
            'model': 'gpt-6-luna',
            'answers': [
              {'type': 'refusal', 'name': 'refund'},
              {
                'type': 'choice',
                'name': 'team',
                'choice': 'sales',
                'confidence': 0.5,
                'probabilities': <Object?>[],
              },
              {
                'type': 'score',
                'name': 'urgency',
                'score': 0,
                'confidence': 1,
                'probabilities': <Object?>[],
              },
            ],
          },
        );
      await _runner(
        springBootStarterAiOpenAiDecisionAutoConfiguration,
        server,
        ['spring.ai.openai.api-key=sk-test'],
      ).runAsync((context) async {
        final model = context.getBean<DecisionModel>();
        await expectLater(
          model.call(
            _ticket(
              DecisionInput.fields({
                'subject': 'Refund',
                'order': {'id': 7},
              }),
              options: const DecisionOptions(model: 'gpt-6-luna'),
            ),
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains("'sales', which is not one of the offered options"),
            ),
          ),
        );
        expect(jsonBody(server.lastRequest)['input'], [
          {
            'type': 'message',
            'role': 'user',
            'content': [
              {'type': 'input_text', 'text': 'subject: Refund'},
              {'type': 'input_text', 'text': 'order: {"id":7}'},
            ],
          },
        ]);
      });
    });

    test('without a model the call fails naming the property', () async {
      await _runner(
        springBootStarterAiOpenAiDecisionAutoConfiguration,
        MockHttpTransport(),
        ['spring.ai.openai.api-key=sk-test'],
      ).runAsync((context) async {
        await expectLater(
          context.getBean<DecisionModel>().call(
            _ticket(DecisionInput.text('x')),
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('spring.ai.openai.decision.model'),
            ),
          ),
        );
      });
    });

    test('the build switch: spring.ai.model.decision names openai', () {
      expectBuildSwitch(
        'springBootStarterAiOpenAiDecisionAutoConfiguration',
        'spring.ai.model.decision',
        'openai',
      );
    });
  });

  group('Ollama', () {
    const url = 'http://localhost:11434/v1/systemone';
    Map<String, Object?> answer() => {
      'model': 'nimble',
      'answers': {
        'refund': {'type': 'noul', 'noul': 0.97},
        'team': {
          'type': 'choice',
          'choice': 'billing',
          'probabilities': {'billing': 0.91, 'technical': 0.09},
          'confidence': 0.85,
        },
        'urgency': {
          'type': 'score',
          'score': 1.2,
          'legend': {'0': 'Routine', '1': 'Soon', '2': 'Immediate'},
          'probabilities': {'0': 0.1, '1': 0.6, '2': 0.3},
          'confidence': 0.64,
        },
      },
      'usage': {'input_tokens': 174, 'output_tokens': 3},
    };

    test('a text: the state a string, the questions by name (a noul with '
        'its criteria, a choice with null descriptions, a score with a '
        'level object), each kind answered, the usage', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(200, json: answer());
      await _runner(
        springBootStarterAiOllamaDecisionAutoConfiguration,
        server,
        [
          'spring.ai.ollama.decision.model=nimble',
          'spring.ai.ollama.decision.keep-alive=10m',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final model = context.getBean<DecisionModel>();
        expect(model, isA<OllamaDecisionModel>());
        final response = await model.call(
          _ticket(DecisionInput.text('My card was charged twice.')),
        );
        final request = server.lastRequest;
        expect(request.headers['authorization'], isNull);
        expect(jsonBody(request), {
          'model': 'nimble',
          'state': 'My card was charged twice.',
          'questions': {
            'refund': {
              'type': 'noul',
              'instructions': 'Is a refund being requested?',
              'criteria': {'true': 'The customer wants money back'},
            },
            'team': {
              'type': 'choice',
              'instructions': 'Which team should handle this?',
              'criteria': {
                'billing': 'Payments and refunds',
                'technical': null,
              },
            },
            'urgency': {
              'type': 'score',
              'instructions': 'How urgent is this?',
              'criteria': [
                'Routine',
                {'label': 'Soon', 'description': 'Within a day'},
                'Immediate',
              ],
            },
          },
          'keep_alive': '10m',
        });
        expect(response.yesNo('refund').probability, 0.97);
        expect(response.yesNo('refund').isYes(), isTrue);
        expect(response.choice('team').value, 'billing');
        expect(response.choice('team').probabilityOf('technical'), 0.09);
        expect(response.choice('team').confidence, 0.85);
        expect(response.score('urgency').value, 1.2);
        expect(response.score('urgency').probabilities, [0.1, 0.6, 0.3]);
        expect(response.score('urgency').confidence, 0.64);
        expect(response.metadata.id, isNull);
        expect(response.metadata.model, 'nimble');
        expect(response.metadata.usage.promptTokens, 174);
        expect(response.metadata.usage.completionTokens, 3);
        expect(response.metadata.usage.totalTokens, 177);
      });
    });

    test('fields as a JSON object in order; a conversation as messages with '
        'tool calls and results, reasoning left out; media fails before the '
        "call; a prompt's model", () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(200, json: answer());
      await _runner(
        springBootStarterAiOllamaDecisionAutoConfiguration,
        server,
        ['spring.ai.ollama.decision.model=nimble'],
      ).runAsync((context) async {
        final model = context.getBean<DecisionModel>();
        await model.call(
          _ticket(
            DecisionInput.fields({
              'subject': 'Refund',
              'body': [const TextPart('Charged '), const TextPart('twice')],
              'order': {'id': 7},
            }),
            options: const DecisionOptions(model: 'clef'),
          ),
        );
        final fields = jsonBody(server.lastRequest);
        expect(fields['model'], 'clef');
        expect(fields['state'], {
          'subject': 'Refund',
          'body': 'Charged twice',
          'order': {'id': 7},
        });
        expect((fields['state']! as Map).keys, ['subject', 'body', 'order']);

        await model.call(
          _ticket(
            DecisionInput.conversation([
              SystemMessage('You are support.'),
              UserMessage('Refund my order 7'),
              AssistantMessage([
                const ReasoningPart('think'),
                const ToolCallPart(
                  id: 'c1',
                  name: 'order',
                  arguments: '{"id":7}',
                ),
              ]),
              ToolResponseMessage([
                const ToolResultPart(
                  id: 'c1',
                  name: 'order',
                  result: '{"paid":true}',
                ),
              ]),
              AssistantMessage([const ReasoningPart('only thinking')]),
            ]),
          ),
        );
        expect(jsonBody(server.lastRequest)['state'], {
          'messages': [
            {'role': 'system', 'content': 'You are support.'},
            {'role': 'user', 'content': 'Refund my order 7'},
            {
              'role': 'assistant',
              'tool_calls': [
                {
                  'id': 'c1',
                  'name': 'order',
                  'arguments': {'id': 7},
                },
              ],
            },
            {
              'role': 'tool',
              'tool_results': [
                {'id': 'c1', 'name': 'order', 'result': '{"paid":true}'},
              ],
            },
          ],
        });

        final requests = server.requests.length;
        await expectLater(
          model.call(
            _ticket(
              DecisionInput.content([
                const TextPart('A receipt'),
                MediaPart(Media.png(const [1, 2, 3])),
              ]),
            ),
          ),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('System One decides about text'),
            ),
          ),
        );
        expect(server.requests, hasLength(requests));
      });
    });

    test('an answer of an unknown type, or a level out of the scale, fails; '
        'an error is a NonTransientAiException', () async {
      final unknown = answer();
      (unknown['answers']! as Map)['refund'] = {'type': 'rank', 'rank': 1};
      final outOfScale = answer();
      ((outOfScale['answers']! as Map)['urgency'] as Map)['probabilities'] = {
        '0': 0.1,
        '5': 0.9,
      };
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(200, json: unknown)
        ..when(HttpMethod.post, url).respond(200, json: outOfScale)
        ..when(HttpMethod.post, url).respond(
          404,
          json: {'error': 'model "nimble" not found, try pulling it first'},
        );
      await _runner(
        springBootStarterAiOllamaDecisionAutoConfiguration,
        server,
        ['spring.ai.ollama.decision.model=nimble'],
      ).runAsync((context) async {
        final model = context.getBean<DecisionModel>();
        final prompt = _ticket(DecisionInput.text('x'));
        await expectLater(
          model.call(prompt),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains("Unsupported answer type for question 'refund': rank"),
            ),
          ),
        );
        await expectLater(
          model.call(prompt),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('level 5 of 3'),
            ),
          ),
        );
        await expectLater(
          model.call(prompt),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              contains('try pulling it first'),
            ),
          ),
        );
      });
    });

    test('the key of spring.ai.ollama when set; without a model the call '
        'fails naming the property', () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          'https://ollama.com/v1/systemone',
        ).respond(200, json: answer());
      await _runner(
        springBootStarterAiOllamaDecisionAutoConfiguration,
        server,
        [
          'spring.ai.ollama.base-url=https://ollama.com',
          'spring.ai.ollama.api-key=ok-test',
        ],
      ).runAsync((context) async {
        final model = context.getBean<DecisionModel>();
        await expectLater(
          model.call(_ticket(DecisionInput.text('x'))),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('spring.ai.ollama.decision.model'),
            ),
          ),
        );
        await model.call(
          _ticket(
            DecisionInput.text('x'),
            options: const OllamaDecisionOptions(model: 'clef:cloud'),
          ),
        );
        expect(server.lastRequest.headers['authorization'], 'Bearer ok-test');
      });
    });

    test('the build switch: spring.ai.model.decision names ollama', () {
      expectBuildSwitch(
        'springBootStarterAiOllamaDecisionAutoConfiguration',
        'spring.ai.model.decision',
        'ollama',
      );
    });
  });

  group('System One', () {
    const url = 'https://api.typesafe.ai/v1/systemone';
    Map<String, Object?> answer() => {
      'model': 'jev-latest',
      'answers': {
        'refund': {'type': 'noul', 'noul': 0.91},
        'team': {
          'type': 'choice',
          'choice': 'technical',
          'probabilities': {'billing': 0.2, 'technical': 0.8},
          'confidence': 0.7,
        },
        'urgency': {
          'type': 'score',
          'score': 2,
          'legend': {'0': 'Routine', '1': 'Soon', '2': 'Immediate'},
          'probabilities': {'0': 0.0, '1': 0.1, '2': 0.9},
          'confidence': 0.8,
        },
      },
      'usage': {'input_tokens': 90, 'output_tokens': 3},
    };

    test(
      "TypeSafe by default: its key, the questions by name, TypeSafe's "
      "request id as the id; a prompt's model; the server's models",
      () async {
        final server = MockHttpTransport()
          ..when(HttpMethod.post, url).respond(
            200,
            json: answer(),
            headers: {'x-typesafe-request-id': 'ts-42'},
          )
          ..when(HttpMethod.get, 'https://api.typesafe.ai/v1/models').respond(
            200,
            json: {
              'models': [
                {
                  'name': 'jev-latest',
                  'description': 'The latest Jev',
                  'release_date': '2026-09-01',
                },
              ],
            },
          );
        await _runner(
          springBootStarterAiSystemOneDecisionAutoConfiguration,
          server,
          [
            'spring.ai.model.decision=systemone',
            'spring.ai.systemone.api-key=ts-key',
            'spring.ai.systemone.decision.model=jev-latest',
          ],
        ).runAsync((context) async {
          expect(context.startupFailure, isNull);
          final model = context.getBean<DecisionModel>();
          expect(model, isA<SystemOneDecisionModel>());
          final response = await model.call(
            _ticket(DecisionInput.text('My app crashes on start.')),
          );
          final request = server.lastRequest;
          expect(request.headers['authorization'], 'Bearer ts-key');
          final body = jsonBody(request);
          expect(body['model'], 'jev-latest');
          expect(body['state'], 'My app crashes on start.');
          expect((body['questions']! as Map).keys, [
            'refund',
            'team',
            'urgency',
          ]);
          expect(body.containsKey('keep_alive'), isFalse);
          expect(response.metadata.id, 'ts-42');
          expect(response.choice('team').value, 'technical');
          expect(response.score('urgency').probabilities, [0.0, 0.1, 0.9]);
          expect(response.metadata.usage.totalTokens, 93);

          await model.call(
            _ticket(
              DecisionInput.text('x'),
              options: const DecisionOptions(model: 'jev-preview'),
            ),
          );
          expect(jsonBody(server.lastRequest)['model'], 'jev-preview');

          final models = await (model as SystemOneDecisionModel).listModels();
          expect(models.single.name, 'jev-latest');
          expect(models.single.releaseDate, '2026-09-01');
        });
      },
    );

    test('a model list without models fails naming the status, the content '
        'type and the size, never the body', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.get, 'https://api.typesafe.ai/v1/models').respond(
          200,
          json: {
            'error': {'message': 'marker-7f3a'},
          },
          headers: {'Content-Type': 'application/json', 'Content-Length': '35'},
        );
      await _runner(
        springBootStarterAiSystemOneDecisionAutoConfiguration,
        server,
        [
          'spring.ai.model.decision=systemone',
          'spring.ai.systemone.api-key=ts-key',
          'spring.ai.systemone.decision.model=jev-latest',
        ],
      ).runAsync((context) async {
        await expectLater(
          (context.getBean<DecisionModel>() as SystemOneDecisionModel)
              .listModels(),
          throwsA(
            isA<NonTransientAiException>().having(
              (e) => e.message,
              'message',
              'The System One model list answered 200 without models '
                  '(content type [application/json], 35 bytes)',
            ),
          ),
        );
        expect(server.requests, hasLength(1));
      });
    });

    test("without a key for TypeSafe's server the application fails at "
        'startup naming the property', () async {
      await _runner(
        springBootStarterAiSystemOneDecisionAutoConfiguration,
        MockHttpTransport(),
        [
          'spring.ai.model.decision=systemone',
          'spring.ai.systemone.decision.model=english',
        ],
      ).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains('Set spring.ai.systemone.api-key'),
        );
      });
    });

    test('another server of the protocol: its base URL, the provider of '
        'the observations; a rate limit tried again, as '
        'spring.ai.systemone.retry says', () async {
      const laya = 'http://localhost:8002/v1/systemone';
      final server = MockHttpTransport()
        ..when(HttpMethod.post, laya).respond(
          429,
          json: {'error': 'slow down'},
        )
        ..when(HttpMethod.post, laya).respond(200, json: answer());
      await _runner(
        springBootStarterAiSystemOneDecisionAutoConfiguration,
        server,
        [
          'spring.ai.model.decision=systemone',
          'spring.ai.systemone.base-url=http://localhost:8002',
          'spring.ai.systemone.decision.model=english',
          'spring.ai.systemone.decision.provider=laya',
          'spring.ai.systemone.retry.max-retries=1',
          'spring.ai.systemone.retry.initial-backoff=1ms',
        ],
      ).runAsync((context) async {
        final model =
            context.getBean<DecisionModel>() as SystemOneDecisionModel;
        expect(model.provider, 'laya');
        final response = await model.call(_ticket(DecisionInput.text('x')));
        expect(server.requests, hasLength(2));
        // A server of the application's takes no key.
        expect(server.lastRequest.headers['authorization'], isNull);
        expect(response.metadata.id, isNull);
      });
    });

    test('a 4xx other than 429 is not tried again; without a model the '
        'call fails naming the property', () async {
      final server = MockHttpTransport()
        ..when(HttpMethod.post, url).respond(
          401,
          json: {'error': 'invalid key'},
        );
      await _runner(
        springBootStarterAiSystemOneDecisionAutoConfiguration,
        server,
        [
          'spring.ai.model.decision=systemone',
          'spring.ai.systemone.api-key=wrong',
        ],
      ).runAsync((context) async {
        final model = context.getBean<DecisionModel>();
        await expectLater(
          model.call(_ticket(DecisionInput.text('x'))),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('spring.ai.systemone.decision.model'),
            ),
          ),
        );
        await expectLater(
          model.call(
            _ticket(
              DecisionInput.text('x'),
              options: const DecisionOptions(model: 'jev-latest'),
            ),
          ),
          throwsA(isA<NonTransientAiException>()),
        );
        expect(server.requests, hasLength(1));
      });
    });

    test('the build switch: spring.ai.model.decision names systemone', () {
      expectBuildSwitch(
        'springBootStarterAiSystemOneDecisionAutoConfiguration',
        'spring.ai.model.decision',
        'systemone',
      );
    });
  });

  group('Two decision models', () {
    const openAiUrl = 'https://api.openai.com/v1/decisions';
    const systemOneUrl = 'https://api.typesafe.ai/v1/systemone';
    const ollamaUrl = 'http://localhost:11434/v1/systemone';
    final refund = DecisionPrompt(DecisionInput.text('Money back, please.'), {
      'refund': YesNoQuestion('Is a refund being requested?'),
    });
    Map<String, Object?> openAiAnswer() => {
      'model': 'gpt-6-luna',
      'answers': [
        {'type': 'predicate', 'name': 'refund', 'probability': 0.97},
      ],
    };
    Map<String, Object?> systemOneAnswer(String model) => {
      'model': model,
      'answers': {
        'refund': {'type': 'noul', 'noul': 0.91},
      },
    };
    const systemOne = [
      'spring.ai.systemone.api-key=ts-test',
      'spring.ai.systemone.decision.model=jev-latest',
    ];
    ApplicationContextRunner runner(MockHttpTransport server) =>
        _runner(springBootStarterAiOpenAiDecisionAutoConfiguration, server, [
              'spring.ai.openai.api-key=sk-test',
              'spring.ai.openai.decision.model=gpt-6-luna',
              'spring.ai.ollama.decision.model=nimble',
              ...systemOne,
            ])
            .withAutoConfiguration(
              springBootStarterAiOllamaDecisionAutoConfiguration,
            )
            .withAutoConfiguration(
              springBootStarterAiSystemOneDecisionAutoConfiguration,
            );

    for (final (form, properties) in [
      (
        'a comma-separated value',
        ['spring.ai.model.decision=systemone,openai'],
      ),
      (
        'a list',
        [
          'spring.ai.model.decision[0]=systemone',
          'spring.ai.model.decision[1]=openai',
        ],
      ),
    ]) {
      test('System One next to OpenAI, named as $form: a bean each, each '
          'with its own server, key and model', () async {
        final server = MockHttpTransport()
          ..when(
            HttpMethod.post,
            openAiUrl,
          ).respond(200, json: openAiAnswer())
          ..when(
            HttpMethod.post,
            systemOneUrl,
          ).respond(200, json: systemOneAnswer('jev-latest'));
        await runner(
          server,
        ).withPropertyValues(properties).runAsync((context) async {
          expect(context.startupFailure, isNull);
          expect(
            context.getBeanNamesForType<DecisionModel>(),
            containsAll(['openAiDecisionModel', 'systemOneDecisionModel']),
          );
          final jev = context.getBean<DecisionModel>(
            qualifier: 'systemOneDecisionModel',
          );
          final luna = context.getBean<DecisionModel>(
            qualifier: 'openAiDecisionModel',
          );
          expect(jev, isA<SystemOneDecisionModel>());
          expect(luna, isA<OpenAiDecisionModel>());

          final classified = await jev.call(refund);
          expect('${server.lastRequest.url}', systemOneUrl);
          expect(jsonBody(server.lastRequest)['model'], 'jev-latest');
          expect(classified.yesNo('refund').probability, 0.91);

          final checked = await luna.call(refund);
          expect('${server.lastRequest.url}', openAiUrl);
          expect(server.lastRequest.headers['authorization'], 'Bearer sk-test');
          expect(jsonBody(server.lastRequest)['model'], 'gpt-6-luna');
          expect(checked.yesNo('refund').probability, 0.97);
        });
      });
    }

    test('System One next to Ollama: a bean each, each with its own '
        'server', () async {
      final server = MockHttpTransport()
        ..when(
          HttpMethod.post,
          systemOneUrl,
        ).respond(200, json: systemOneAnswer('jev-latest'))
        ..when(
          HttpMethod.post,
          ollamaUrl,
        ).respond(200, json: systemOneAnswer('nimble'));
      await runner(server)
          .withPropertyValues(['spring.ai.model.decision=systemone,ollama'])
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final jev = context.getBean<DecisionModel>(
              qualifier: 'systemOneDecisionModel',
            );
            final local = context.getBean<DecisionModel>(
              qualifier: 'ollamaDecisionModel',
            );
            await jev.call(refund);
            expect('${server.lastRequest.url}', systemOneUrl);
            expect(jsonBody(server.lastRequest)['model'], 'jev-latest');
            await local.call(refund);
            expect('${server.lastRequest.url}', ollamaUrl);
            expect(jsonBody(server.lastRequest)['model'], 'nimble');
          });
    });

    test('a build with System One in it leaves it out when the list does '
        'not name it, so its key is not asked for', () async {
      await _runner(
        springBootStarterAiSystemOneDecisionAutoConfiguration,
        MockHttpTransport(),
        ['spring.ai.model.decision=openai,ollama'],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBeanNamesForType<DecisionModel>(), isEmpty);
      });
    });

    test('tool search on the decision model with two of them and no '
        '@Primary fails at startup naming both', () async {
      await runner(MockHttpTransport())
          .withAutoConfiguration(springBootStarterAiToolSearchAutoConfiguration)
          .withAutoConfiguration(
            springBootStarterAiToolSearchDecisionAutoConfiguration,
          )
          .withPropertyValues([
            'spring.ai.model.decision=systemone,openai',
            '$_toolIndexType=decision',
          ])
          .runAsync((context) async {
            expect(
              '${context.startupFailure}',
              allOf(
                contains('openAiDecisionModel'),
                contains('systemOneDecisionModel'),
              ),
            );
          });
    });

    test('a @Primary decision model of the application, one of the two, is '
        'the one tool search picks the tools with', () async {
      final server = MockHttpTransport();
      await runner(server)
          .withUserConfiguration(
            BeanModule('primaryDecision', [
              BeanDefinition<DecisionModel>(
                name: 'decisionModel',
                types: const [DecisionModel],
                primary: true,
                create: (r) => r.dependency<DecisionModel>(
                  qualifier: 'systemOneDecisionModel',
                ),
              ),
            ]),
          )
          .withAutoConfiguration(springBootStarterAiToolSearchAutoConfiguration)
          .withAutoConfiguration(
            springBootStarterAiToolSearchDecisionAutoConfiguration,
          )
          .withPropertyValues([
            'spring.ai.model.decision=systemone,openai',
            '$_toolIndexType=decision',
          ])
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(context.getBean<ToolIndex>(), isA<DecisionToolIndex>());
            expect(
              context.getBean<DecisionModel>(),
              same(
                context.getBean<DecisionModel>(
                  qualifier: 'systemOneDecisionModel',
                ),
              ),
            );
          });
    });
  });
}
