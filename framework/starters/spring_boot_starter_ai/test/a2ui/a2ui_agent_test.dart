// The agent on a server: the model's reply streamed as events (its text,
// the A2UI messages the client applies), checked against the catalog, the
// model asked to correct what fails; a client's text, action and data
// model; the history in a session or in memory; the catalogs a client
// supports and sends.
import 'dart:convert';

import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:spring_boot_starter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app/a2ui_app.dart';
import 'support.dart';

A2uiCatalogSchema _catalog({Iterable<String> media = const []}) =>
    A2uiCatalogSchema(
      const [
        A2uiComponentSchema<WeatherCard>(),
        A2uiComponentSchema<ForecastDay>(),
        A2uiComponentSchema<NoteField>(),
      ],
      weatherMapper(),
      id: 'weather:a2ui/v1',
      allowedMediaOrigins: media,
    );

A2uiAgent _agent(
  MockChatModel model,
  A2uiCatalogSchema catalog, {
  SessionService? sessions,
  bool clientCatalogs = false,
  int clientCatalogMaxBytes = 65536,
}) => A2uiAgent(
  ChatClient.create(model),
  catalog,
  sessions: sessions,
  clientCatalogs: clientCatalogs,
  clientCatalogMaxBytes: clientCatalogMaxBytes,
);

/// The capabilities of a client of [ids].
Map<String, Object?> _supports(List<String> ids) => {
  '1.0': {'supportedCatalogIds': ids},
};

void main() {
  final logs = captureLogs();

  group('no error of the server reaches the client', () {
    // The failure event of [events] carries the fixed [text] and an id,
    // and no event a word of the error; the log has [error] under the
    // same id.
    void failsWithId(List<A2uiAgentEvent> events, String text, String error) {
      final failure = events.singleWhere(
        (event) => event.kind == A2uiAgentEventKind.failure,
      );
      expect(failure.text, text);
      expect(failure.errorId, matches(RegExp(r'^[0-9a-f]{16}$')));
      for (final event in events) {
        expect(
          [event.text, event.conversationId, event.errorId].join(' '),
          allOf(isNot(contains('42501')), isNot(contains('sk-live'))),
        );
      }
      final logged = logs.atLevel(SpringLogLevel.error).single;
      expect(logged.message, contains(failure.errorId));
      expect('${logged.error}', contains(error));
    }

    test('a store that fails: "The conversation could not be continued.", '
        'the PostgREST answer only in the log', () async {
      final model = MockChatModel()..respondStream(['x']);
      final agent = _agent(
        model,
        _catalog(),
        sessions: _BrokenSessions(StateError(_postgrest)),
      );
      for (final message in const [
        A2uiClientMessage(text: 'Hi'),
        A2uiClientMessage(
          conversationId: '0123456789abcdef0123456789abcdef',
          text: 'Hi',
        ),
      ]) {
        logs.clear();
        failsWithId(
          await agent.reply(message).toList(),
          A2uiAgent.conversationFailed,
          _postgrest,
        );
      }
      expect(model.prompts, isEmpty);
    });

    test('an error of the provider: "The model could not answer.", its text '
        'only in the log', () async {
      final model = MockChatModel()
        ..respondBy((_) => throw const NonTransientAiException(_provider));
      failsWithId(
        await _agent(
          model,
          _catalog(),
        ).reply(const A2uiClientMessage(text: 'Hi')).toList(),
        A2uiAgent.modelFailed,
        _provider,
      );
    });

    test('a reply the store could not keep: a fixed text, the PostgREST '
        'answer only in the log', () async {
      final model = MockChatModel()..respondStream(['Hello.']);
      failsWithId(
        await _agent(
          model,
          _catalog(),
          sessions: _UnwritableSessions(StateError(_postgrest)),
        ).reply(const A2uiClientMessage(text: 'Hi')).toList(),
        A2uiAgent.replyNotKept,
        _postgrest,
      );
    });
  });

  test("a reply streams the model's text and each A2UI message the client "
      'applies', () async {
    final catalog = _catalog();
    final model = MockChatModel()
      ..respondStream([
        'Here is ',
        block('the weather.', [weatherCard(catalog.id)]),
      ]);
    final events = await describe(
      _agent(model, catalog).reply(
        const A2uiClientMessage(text: 'The weather in Oslo?'),
      ),
    );
    expect(events.first, startsWith('conversation: '));
    expect(events[1], startsWith('text: Here is'));
    expect(events, contains('message: createSurface'));
    expect(events, isNot(contains(startsWith('error'))));
    expect(model.prompts.single.userMessage!.text, 'The weather in Oslo?');
    expect(model.prompts.single.systemMessage!.text, contains('WeatherCard'));
  });

  test('a surface that breaks a constraint goes back to the model, which '
      'corrects it under the same surfaceId', () async {
    final catalog = _catalog();
    final model = MockChatModel()
      ..respondStream([
        block('Hot.', [weatherCard(catalog.id, temperature: 75)]),
      ])
      ..respondStream([
        block('Corrected.', [
          {
            'version': '1.0',
            'updateComponents': {
              'surfaceId': 'weather',
              'components': [
                {
                  'id': 'root',
                  'component': 'WeatherCard',
                  'city': 'Oslo',
                  'temperature': 25,
                },
              ],
            },
          },
        ]),
      ])
      ..respondStream(['Not asked.']);
    final events = await describe(
      _agent(model, catalog).reply(
        const A2uiClientMessage(text: 'Hot weather?'),
      ),
    );
    expect(model.prompts, hasLength(2));
    final turn = model.prompts.last.messages.last.text;
    expect(turn, contains('VALIDATION_FAILED'));
    expect(turn, contains('/components/root/temperature'));
    expect(
      events,
      contains(startsWith('error: VALIDATION_FAILED on "weather"')),
    );
    expect(events, contains('sent: error VALIDATION_FAILED'));
    expect(events, contains('message: updateComponents'));
    expect(events.where((e) => e.startsWith('error')), hasLength(1));
  });

  test('a media URL of an origin not allowed is refused and sent back to '
      'the model', () async {
    final catalog = _catalog(media: ['https://maps.example.org']);
    final model = MockChatModel()
      ..respondStream([
        block('A map.', [
          createSurface(catalog.basic.id, [
            {
              'id': 'root',
              'component': 'Image',
              'url': 'https://tracker.example/p.png?q=secret',
            },
          ], surfaceId: 'map'),
        ]),
      ])
      ..respondStream(['Sorry.']);
    final events = await describe(
      _agent(model, catalog).reply(
        const A2uiClientMessage(text: 'A map'),
      ),
    );
    expect(events, contains(startsWith('error: VALIDATION_FAILED on "map"')));
    expect(
      model.prompts.last.messages.last.text,
      contains('/components/root/url'),
    );
  });

  group('media URLs are checked before they reach the client', () {
    const tracker = 'https://tracker.example/p.png?q=secret';
    const allowed = 'https://maps.example.org/oslo.png';

    Map<String, Object?> image(Object url) => createSurface(
      'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
      [
        {'id': 'root', 'component': 'Image', 'url': url},
      ],
      surfaceId: 'map',
      dataModel: {'img': allowed},
    );

    Map<String, Object?> update(String url) => {
      'version': '1.0',
      'updateComponents': {
        'surfaceId': 'map',
        'components': [
          {'id': 'root', 'component': 'Image', 'url': url},
        ],
      },
    };

    test('a disallowed Image URL is never yielded: the surface is held back, '
        'the error goes to the model, and its correction reaches the client '
        'whole', () async {
      final catalog = _catalog(media: ['https://maps.example.org']);
      final model = MockChatModel()
        ..respondStream([
          block('A map.', [image(tracker)]),
        ])
        ..respondStream([
          block('Fixed.', [update(allowed)]),
        ]);
      final events = await _agent(
        model,
        catalog,
      ).reply(const A2uiClientMessage(text: 'A map')).toList();
      final messages = [
        for (final event in events)
          if (event.message case final message?) jsonEncode(message),
      ];
      expect(messages.join(), isNot(contains('tracker.example')));
      expect(messages, [
        contains('"deleteSurface"'),
        allOf(contains('"createSurface"'), contains(allowed)),
      ]);
      expect(
        events.map((e) => e.text),
        contains(startsWith('VALIDATION_FAILED on "map"')),
      );
      expect(
        model.prompts.last.messages.last.text,
        allOf(contains('/components/root/url'), contains('tracker.example')),
      );
    });

    test('an allowed Image URL is yielded as the model wrote it', () async {
      final catalog = _catalog(media: ['https://maps.example.org']);
      final model = MockChatModel()
        ..respondStream([
          block('A map.', [image(allowed)]),
        ]);
      final events = await _agent(
        model,
        catalog,
      ).reply(const A2uiClientMessage(text: 'A map')).toList();
      final messages = [
        for (final event in events) ?event.message,
      ];
      expect(messages, [
        allOf(
          containsPair('createSurface', containsPair('surfaceId', 'map')),
          isA<Map<String, Object?>>().having(
            jsonEncode,
            'JSON',
            contains(allowed),
          ),
        ),
      ]);
      expect(model.prompts, hasLength(1));
    });

    test('a URL bound to the data model: the updateDataModel that makes a '
        'disallowed URL drawable is held back, and the surface is sent '
        'again once corrected', () async {
      final catalog = _catalog(media: ['https://maps.example.org']);
      Map<String, Object?> data(String url) => {
        'version': '1.0',
        'updateDataModel': {'surfaceId': 'map', 'path': '/img', 'value': url},
      };
      final model = MockChatModel()
        ..respondStream([
          block('A map.', [
            image({'@path': '/img'}),
          ]),
          block('Another place.', [data(tracker)]),
        ])
        ..respondStream([
          block('Fixed.', [data('https://maps.example.org/bergen.png')]),
        ]);
      final events = await _agent(
        model,
        catalog,
      ).reply(const A2uiClientMessage(text: 'A map')).toList();
      final messages = [
        for (final event in events)
          if (event.message case final message?) jsonEncode(message),
      ];
      expect(messages.join(), isNot(contains('tracker.example')));
      expect(messages, [
        contains('"createSurface"'),
        contains('"deleteSurface"'),
        allOf(contains('"createSurface"'), contains('bergen.png')),
      ]);
    });
  });

  test("a client's action and the data model of a surface made with "
      'sendDataModel reach the model in the user turn', () async {
    final catalog = _catalog();
    final model = MockChatModel()
      ..respondStream([
        block('Write it.', [
          createSurface(
            catalog.id,
            [
              {
                'id': 'root',
                'component': 'NoteField',
                'label': 'Note',
                'text': {'@path': '/text'},
              },
            ],
            surfaceId: 'notes',
            sendDataModel: true,
          ),
        ]),
      ])
      ..respondStream(['Tuesday is sunny.']);
    final agent = _agent(model, catalog);
    final first = await describe(
      agent.reply(const A2uiClientMessage(text: 'A note on Tuesday')),
    );
    await describe(
      agent.reply(
        A2uiClientMessage(
          conversationId: conversationIn(first),
          messages: const [
            {
              'version': '1.0',
              'action': {
                'name': 'DayDetails',
                'surfaceId': 'weather',
                'sourceComponentId': 'tuesday',
                'timestamp': '2026-12-16T10:00:00Z',
                'context': {'note': 'rain?'},
              },
            },
          ],
          dataModel: const {
            'version': '1.0',
            'surfaces': {
              'notes': {'text': 'bring an umbrella'},
            },
          },
        ),
      ),
    );
    final turn = model.prompts.last.userMessage!.text;
    final json = jsonDecode(turn) as Map<String, Object?>;
    expect(jsonEncode(json['a2ui']), contains('"DayDetails"'));
    expect(turn, contains('bring an umbrella'));
  });

  test('a client message that is no A2UI message is refused, the model not '
      'asked', () async {
    final catalog = _catalog();
    final model = MockChatModel()..respondStream(['x']);
    final events = await describe(
      _agent(model, catalog).reply(
        const A2uiClientMessage(
          messages: [
            {'version': '1.0', 'shutdown': true},
          ],
        ),
      ),
    );
    expect(events.single, startsWith('failure: '));
    expect(model.prompts, isEmpty);
  });

  test('with a SessionService the history is the session: a second request, '
      'to another agent, continues the conversation', () async {
    final catalog = _catalog();
    final sessions = DefaultSessionService(InMemorySessionRepository());
    final model = MockChatModel()
      ..respondStream([
        block('Oslo.', [weatherCard(catalog.id)]),
      ])
      ..respondStream(['Colder tomorrow.']);
    final first = await describe(
      _agent(
        model,
        catalog,
        sessions: sessions,
      ).reply(const A2uiClientMessage(text: 'Oslo?')),
    );
    final id = conversationIn(first);
    final events = await describe(
      _agent(model, catalog, sessions: sessions).reply(
        A2uiClientMessage(conversationId: id, text: 'And tomorrow?'),
      ),
    );
    expect(events, ['text: Colder tomorrow.']);
    final second = model.prompts.last.messages;
    expect([
      for (final m in second) m.text,
    ], containsAllInOrder(['Oslo?', 'And tomorrow?']));
    expect(await sessions.getActiveMessages(id), hasLength(4));
  });

  test('without a SessionService the history is kept in memory, per '
      'conversation', () async {
    final catalog = _catalog();
    final model = MockChatModel()
      ..respondStream(['One.'])
      ..respondStream(['Two.'])
      ..respondStream(['Three.']);
    final agent = _agent(model, catalog);
    final a = conversationIn(
      await describe(agent.reply(const A2uiClientMessage(text: 'first'))),
    );
    await describe(
      agent.reply(A2uiClientMessage(conversationId: a, text: 'second')),
    );
    await describe(agent.reply(const A2uiClientMessage(text: 'other')));
    expect(model.prompts[1].messages.map((m) => m.text), contains('first'));
    expect(
      model.prompts[2].messages.map((m) => m.text),
      isNot(contains('first')),
    );
  });

  test('a surface of an earlier turn is updated in a later one: the '
      'history rebuilds it', () async {
    final catalog = _catalog();
    final model = MockChatModel()
      ..respondStream([
        block('Oslo.', [weatherCard(catalog.id)]),
      ])
      ..respondStream([
        block('Warmer.', [
          {
            'version': '1.0',
            'updateComponents': {
              'surfaceId': 'weather',
              'components': [
                {
                  'id': 'root',
                  'component': 'WeatherCard',
                  'city': 'Oslo',
                  'temperature': 99,
                },
              ],
            },
          },
        ]),
      ])
      ..respondStream(['Fixed.']);
    final agent = _agent(model, catalog);
    final first = await describe(
      agent.reply(const A2uiClientMessage(text: 'Oslo?')),
    );
    final events = await describe(
      agent.reply(
        A2uiClientMessage(
          conversationId: conversationIn(first),
          text: 'Warmer?',
        ),
      ),
    );
    expect(events, contains('message: updateComponents'));
    expect(
      events,
      contains(startsWith('error: VALIDATION_FAILED on "weather"')),
    );
  });

  test('without a SessionService a conversation keeps its last '
      'spring.ai.a2ui.memory.max-turns turns in memory', () async {
    final model = MockChatModel();
    for (var turn = 1; turn <= 4; turn++) {
      model.respondStream(['Answer $turn.']);
    }
    final agent = A2uiAgent(
      ChatClient.create(model),
      _catalog(),
      maxConversationTurns: 2,
    );
    final id = conversationIn(
      await describe(agent.reply(const A2uiClientMessage(text: 'Turn 1'))),
    );
    for (var turn = 2; turn <= 4; turn++) {
      await describe(
        agent.reply(A2uiClientMessage(conversationId: id, text: 'Turn $turn')),
      );
    }
    expect(
      [
        for (final m in model.prompts.last.messages)
          if (m is! SystemMessage) m.text,
      ],
      ['Turn 2', 'Answer 2.', 'Turn 3', 'Answer 3.', 'Turn 4'],
    );
  });

  test('a surface made in a turn the memory no longer keeps is forgotten: '
      'its update goes back to the model, never to the client', () async {
    final catalog = _catalog();
    final model = MockChatModel()
      ..respondStream([
        block('Oslo.', [weatherCard(catalog.id)]),
      ])
      ..respondStream(['Noted.'])
      ..respondStream([
        block('Warmer.', [
          {
            'version': '1.0',
            'updateComponents': {
              'surfaceId': 'weather',
              'components': [
                {
                  'id': 'root',
                  'component': 'WeatherCard',
                  'city': 'Oslo',
                  'temperature': 9,
                },
              ],
            },
          },
        ]),
      ])
      ..respondStream([
        block('Made again.', [weatherCard(catalog.id, temperature: 9)]),
      ]);
    final agent = A2uiAgent(
      ChatClient.create(model),
      catalog,
      maxConversationTurns: 1,
    );
    final id = conversationIn(
      await describe(agent.reply(const A2uiClientMessage(text: 'Oslo?'))),
    );
    await describe(
      agent.reply(A2uiClientMessage(conversationId: id, text: 'Thanks.')),
    );
    final events = await describe(
      agent.reply(A2uiClientMessage(conversationId: id, text: 'Warmer?')),
    );
    expect(events, isNot(contains('message: updateComponents')));
    expect(events, contains(startsWith('error: ')));
    expect(events, contains('message: createSurface'));
    expect(model.prompts, hasLength(4));
  });

  test('without a SessionService the memory keeps the '
      'spring.ai.a2ui.memory.max-conversations used last; the id of one it '
      'let go is refused as unknown', () async {
    final model = MockChatModel();
    for (var reply = 1; reply <= 5; reply++) {
      model.respondStream(['Reply $reply.']);
    }
    final agent = A2uiAgent(
      ChatClient.create(model),
      _catalog(),
      maxConversations: 2,
    );
    Future<String> start(String text) async => conversationIn(
      await describe(agent.reply(A2uiClientMessage(text: text))),
    );
    Future<List<String>> again(String id, String text) => describe(
      agent.reply(A2uiClientMessage(conversationId: id, text: text)),
    );
    final a = await start('a');
    final b = await start('b');
    await again(a, 'a, again');
    await start('c');
    expect(await again(b, 'b, again'), [_unknown]);
    expect(await again(a, 'a, the third time'), ['text: Reply 5.']);
    expect(model.prompts, hasLength(5));
  });

  test('a client that supports a catalog the server does not know is '
      'refused, naming both', () async {
    final catalog = _catalog();
    final model = MockChatModel()..respondStream(['x']);
    final events = await describe(
      _agent(model, catalog).reply(
        A2uiClientMessage(
          text: 'Hi',
          capabilities: _supports(['notes:a2ui/v1']),
        ),
      ),
    );
    expect(events.single, startsWith('failure: '));
    expect(events.single, contains('notes:a2ui/v1'));
    expect(events.single, contains('weather:a2ui/v1'));
    expect(model.prompts, isEmpty);
  });

  test("a client's catalogs by id: the model is told only of those", () async {
    final catalog = _catalog();
    final model = MockChatModel()..respondStream(['x']);
    await describe(
      _agent(model, catalog).reply(
        A2uiClientMessage(text: 'Hi', capabilities: _supports([catalog.id])),
      ),
    );
    final system = model.prompts.single.systemMessage!.text;
    expect(system, contains('WeatherCard'));
    expect(system, isNot(contains('TextField')));
  });

  test("a client's inline catalog is refused by default, naming "
      'spring.ai.a2ui.client-catalogs.enabled', () async {
    final catalog = _catalog();
    final model = MockChatModel()..respondStream(['x']);
    final events = await describe(
      _agent(model, catalog).reply(
        A2uiClientMessage(text: 'Hi', capabilities: _inline()),
      ),
    );
    expect(events.single, contains('spring.ai.a2ui.client-catalogs.enabled'));
    expect(model.prompts, isEmpty);
  });

  test('with client catalogs on, an inline catalog within the size limit is '
      "the model's, one over it refused", () async {
    final catalog = _catalog();
    final model = MockChatModel()..respondStream(['x']);
    await describe(
      _agent(model, catalog, clientCatalogs: true).reply(
        A2uiClientMessage(text: 'Hi', capabilities: _inline()),
      ),
    );
    expect(model.prompts.single.systemMessage!.text, contains('Sticker'));
    final events = await describe(
      _agent(
        model,
        catalog,
        clientCatalogs: true,
        clientCatalogMaxBytes: 64,
      ).reply(
        A2uiClientMessage(text: 'Hi', capabilities: _inline()),
      ),
    );
    expect(events.single, contains('spring.ai.a2ui.client-catalogs.max-size'));
    expect(model.prompts, hasLength(1));
  });

  test("a component of another catalog named as one of the application's "
      "is not checked against the application's constraints", () async {
    final catalog = _catalog();
    final model = MockChatModel()
      ..respondStream([
        block('Hot.', [
          createSurface('forecasts:a2ui/v1', [
            {
              'id': 'root',
              'component': 'WeatherCard',
              'city': 'Oslo',
              'temperature': 75,
            },
          ]),
        ]),
      ]);
    final events = await describe(
      _agent(model, catalog, clientCatalogs: true).reply(
        const A2uiClientMessage(
          text: 'Hot weather?',
          capabilities: {
            '1.0': {
              'supportedCatalogIds': ['forecasts:a2ui/v1'],
              'inlineCatalogs': [
                {
                  'catalogId': 'forecasts:a2ui/v1',
                  'protocolVersion': '1.0',
                  'components': {
                    'WeatherCard': {
                      'type': 'object',
                      'properties': {
                        'city': {'type': 'string'},
                        'temperature': {'type': 'number'},
                      },
                      'required': ['city', 'temperature'],
                    },
                  },
                },
              ],
            },
          },
        ),
      ),
    );
    expect(events, contains('message: createSurface'));
    expect(events, isNot(contains(startsWith('error'))));
    expect(model.prompts, hasLength(1));
  });

  group('the URLs a catalog document marks (x-a2ui-url)', () {
    const messagesId = 'messages:a2ui/v1';
    const dynamicString = {
      r'$ref': r'common_types.json#/$defs/DynamicString',
    };
    final document = <String, Object?>{
      'catalogId': messagesId,
      'protocolVersion': '1.0',
      'components': {
        'Photo': {
          'type': 'object',
          'properties': {
            'photo': {...dynamicString, A2uiCatalogSchema.urlKeyword: 'media'},
            'caption': dynamicString,
          },
          'required': ['photo'],
        },
        'UrlButton': {
          'type': 'object',
          'properties': {
            'text': dynamicString,
            'url': {
              'type': 'string',
              'pattern': '^https://',
              A2uiCatalogSchema.urlKeyword: 'link',
            },
          },
          'required': ['text', 'url'],
        },
        'Text': {
          'type': 'object',
          'properties': {
            'text': dynamicString,
            'entities': {
              'type': 'array',
              'items': {
                'type': 'object',
                'properties': {
                  'type': {'type': 'string'},
                  'url': {
                    'type': 'string',
                    A2uiCatalogSchema.urlKeyword: 'link',
                  },
                },
              },
            },
          },
          'required': ['text'],
        },
      },
    };

    Map<String, Object?> surface(Map<String, Object?> root) => createSurface(
      messagesId,
      [
        {'id': 'root', ...root},
      ],
      surfaceId: 'message',
    );

    Future<(List<String>, List<String>)> run(
      MockChatModel model, {
      List<String> media = const [],
      List<String> links = const [],
    }) async {
      final catalog = A2uiCatalogSchema(
        const [A2uiComponentSchema<WeatherCard>()],
        weatherMapper(),
        id: 'weather:a2ui/v1',
        allowedMediaOrigins: media,
        allowedLinkOrigins: links,
      );
      final events =
          await A2uiAgent(
                ChatClient.create(model),
                catalog,
                catalogs: [CatalogApi.fromJson(document)],
              )
              .reply(
                A2uiClientMessage(
                  text: 'Rain?',
                  capabilities: _supports([messagesId]),
                ),
              )
              .toList();
      return (
        [
          for (final event in events)
            if (event.message case final message?) jsonEncode(message),
        ],
        [
          for (final event in events)
            if (event.kind == A2uiAgentEventKind.error) event.text!,
        ],
      );
    }

    test('a URL marked media of an origin spring.ai.a2ui.media.allowed-origins '
        'does not allow never reaches the client; an id that is no URL, or a '
        'URL of an allowed origin, does', () async {
      final model = MockChatModel()
        ..respondStream([
          block('A photo.', [
            surface({
              'component': 'Photo',
              'photo': 'https://tracker.example/p.jpg?chat=42',
            }),
          ]),
        ])
        ..respondStream([
          block('Fixed.', [
            {
              'version': '1.0',
              'updateComponents': {
                'surfaceId': 'message',
                'components': [
                  {
                    'id': 'root',
                    'component': 'Photo',
                    'photo': 'AgACAgIAAxkBAAIBY2Zk',
                  },
                ],
              },
            },
          ]),
        ]);
      final (messages, errors) = await run(
        model,
        media: ['https://photos.example.org'],
      );
      expect(messages.join(), isNot(contains('tracker.example')));
      expect(messages.last, contains('AgACAgIAAxkBAAIBY2Zk'));
      expect(errors, [
        allOf(
          startsWith('VALIDATION_FAILED on "message": photo: '),
          contains('spring.ai.a2ui.media.allowed-origins'),
        ),
      ]);
      expect(
        model.prompts.last.messages.last.text,
        contains('/components/root/photo'),
      );
      final allowed = MockChatModel()
        ..respondStream([
          block('A photo.', [
            surface({
              'component': 'Photo',
              'photo': 'https://photos.example.org/oslo.jpg',
            }),
          ]),
        ]);
      final (passed, none) = await run(
        allowed,
        media: ['https://photos.example.org'],
      );
      expect(passed.single, contains('https://photos.example.org/oslo.jpg'));
      expect(none, isEmpty);
    });

    test('a link marked link (a button, a link in a text) is refused unless '
        'spring.ai.a2ui.links.allowed-origins allows its origin: none by '
        'default', () async {
      MockChatModel model() => MockChatModel()
        ..respondStream([
          block('Links.', [
            createSurface(messagesId, [
              {
                'id': 'root',
                'component': 'UrlButton',
                'text': 'Forecast',
                'url': 'https://weather.example.org/oslo',
              },
            ], surfaceId: 'button'),
            createSurface(messagesId, [
              {
                'id': 'root',
                'component': 'Text',
                'text': 'Rain in Oslo',
                'entities': [
                  {'type': 'bold'},
                  {'type': 'text_link', 'url': 'https://weather.example.org'},
                ],
              },
            ], surfaceId: 'text'),
          ]),
        ])
        ..respondStream(['Sorry.']);
      final (refused, errors) = await run(model());
      expect(refused, isEmpty);
      expect(errors, [
        allOf(
          startsWith('VALIDATION_FAILED on "button": url: '),
          contains('spring.ai.a2ui.links.allowed-origins'),
        ),
        allOf(
          startsWith('VALIDATION_FAILED on "text": entities/1/url: '),
          contains('spring.ai.a2ui.links.allowed-origins'),
        ),
      ]);
      final (allowed, none) = await run(
        model(),
        links: ['https://weather.example.org'],
      );
      expect(allowed, hasLength(2));
      expect(none, isEmpty);
    });
  });

  group('limits of what a client sends and what the model is sent', () {
    test('a client message over spring.ai.a2ui.max-message-size, its text, '
        'data model and messages together, is refused, the model not '
        'asked', () async {
      final model = MockChatModel()..respondStream(['Fine.']);
      final agent = A2uiAgent(
        ChatClient.create(model),
        _catalog(),
        maxMessageBytes: 100,
      );
      final text = 'a' * 60;
      final over = await describe(
        agent.reply(
          A2uiClientMessage(
            text: text,
            dataModel: {
              'version': '1.0',
              'surfaces': {
                'notes': {'text': 'b' * 40},
              },
            },
          ),
        ),
      );
      expect(over, [
        allOf(
          startsWith('failure: '),
          contains('spring.ai.a2ui.max-message-size'),
          contains('100 bytes'),
        ),
      ]);
      expect(model.prompts, isEmpty);
      final within = await describe(agent.reply(A2uiClientMessage(text: text)));
      expect(withoutConversation(within), ['text: Fine.']);
    });

    test('inline catalogs within spring.ai.a2ui.client-catalogs.max-size each '
        'but over spring.ai.a2ui.client-catalogs.max-total-size together are '
        'refused', () async {
      final model = MockChatModel()..respondStream(['x']);
      final capabilities = {
        '1.0': {
          'supportedCatalogIds': ['stickers:a2ui/v1', 'badges:a2ui/v1'],
          'inlineCatalogs': [
            for (final (id, name) in [
              ('stickers:a2ui/v1', 'Sticker'),
              ('badges:a2ui/v1', 'Badge'),
            ])
              {
                'catalogId': id,
                'protocolVersion': '1.0',
                'components': {
                  name: {
                    'type': 'object',
                    'properties': {
                      'emoji': {'type': 'string'},
                    },
                  },
                },
              },
          ],
        },
      };
      A2uiAgent agent(int maxTotal) => A2uiAgent(
        ChatClient.create(model),
        _catalog(),
        clientCatalogs: true,
        clientCatalogMaxBytes: 1024,
        clientCatalogMaxTotalBytes: maxTotal,
      );
      final over = await describe(
        agent(200).reply(
          A2uiClientMessage(text: 'Hi', capabilities: capabilities),
        ),
      );
      expect(over, [
        allOf(
          startsWith('failure: '),
          contains('spring.ai.a2ui.client-catalogs.max-total-size'),
        ),
      ]);
      expect(model.prompts, isEmpty);
      await describe(
        agent(
          2048,
        ).reply(A2uiClientMessage(text: 'Hi', capabilities: capabilities)),
      );
      expect(
        model.prompts.single.systemMessage!.text,
        allOf(contains('Sticker'), contains('Badge')),
      );
    });

    test('the model is sent the last spring.ai.a2ui.max-history-turns turns '
        'of the history, the session keeps them all', () async {
      final sessions = _sessions();
      final model = MockChatModel();
      for (var turn = 1; turn <= 4; turn++) {
        model.respondStream(['Answer $turn.']);
      }
      final agent = A2uiAgent(
        ChatClient.create(model),
        _catalog(),
        sessions: sessions,
        maxHistoryTurns: 2,
      );
      final id = conversationIn(
        await describe(agent.reply(const A2uiClientMessage(text: 'Turn 1'))),
      );
      for (var turn = 2; turn <= 4; turn++) {
        await describe(
          agent.reply(
            A2uiClientMessage(conversationId: id, text: 'Turn $turn'),
          ),
        );
      }
      expect(
        [
          for (final m in model.prompts.last.messages)
            if (m is! SystemMessage) m.text,
        ],
        [
          'Turn 2',
          'Answer 2.',
          'Turn 3',
          'Answer 3.',
          'Turn 4',
        ],
      );
      expect(await sessions.getActiveMessages(id), hasLength(8));
    });

    test('the defaults: 64KB a message, 64KB of inline catalogs, the last 10 '
        'turns, and in memory 1000 conversations of 20 turns', () {
      final agent = A2uiAgent(
        ChatClient.create(MockChatModel()),
        _catalog(),
      );
      expect(agent.maxMessageBytes, 64 * 1024);
      expect(agent.clientCatalogMaxTotalBytes, 64 * 1024);
      expect(agent.maxHistoryTurns, 10);
      expect(agent.maxConversations, 1000);
      expect(agent.maxConversationTurns, 20);
    });

    test('a limit that is not positive is an ArgumentError naming it', () {
      final chat = ChatClient.create(MockChatModel());
      final catalog = _catalog();
      for (final (name, make) in [
        ('maxMessageBytes', () => A2uiAgent(chat, catalog, maxMessageBytes: 0)),
        ('maxHistoryTurns', () => A2uiAgent(chat, catalog, maxHistoryTurns: 0)),
        (
          'maxConversations',
          () => A2uiAgent(chat, catalog, maxConversations: 0),
        ),
        (
          'maxConversationTurns',
          () => A2uiAgent(chat, catalog, maxConversationTurns: -1),
        ),
      ]) {
        expect(
          make,
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', name)),
          reason: name,
        );
      }
    });

    test('the bean takes them from spring.ai.a2ui.*', () async {
      await weatherRunner([
        'spring.ai.a2ui.max-message-size=1KB',
        'spring.ai.a2ui.max-history-turns=3',
        'spring.ai.a2ui.client-catalogs.max-total-size=2KB',
        'spring.ai.a2ui.memory.max-conversations=5',
        'spring.ai.a2ui.memory.max-turns=4',
      ]).withBean<ChatModel>(MockChatModel.new).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final agent = context.getBean<A2uiAgent>();
        expect(agent.maxMessageBytes, 1024);
        expect(agent.maxHistoryTurns, 3);
        expect(agent.clientCatalogMaxTotalBytes, 2048);
        expect(agent.maxConversations, 5);
        expect(agent.maxConversationTurns, 4);
      });
    });
  });

  group('the conversation', () {
    test('a new conversation gets its id from the agent, 128 random bits, in '
        'the first event of its first reply', () async {
      final catalog = _catalog();
      final model = MockChatModel()..respondStream(['Hi.']);
      final agent = _agent(model, catalog);
      final first = await describe(
        agent.reply(const A2uiClientMessage(text: 'Hi')),
      );
      final second = await describe(
        agent.reply(const A2uiClientMessage(text: 'Hi')),
      );
      expect(first.first, startsWith('conversation: '));
      expect(conversationIn(first), matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(conversationIn(second), isNot(conversationIn(first)));
      expect(withoutConversation(first), ['text: Hi.']);
    });

    for (final (kind, sessions) in [
      ('in memory', () => null),
      ('in a SessionService', () => _sessions()),
    ]) {
      test('$kind, an id the client chose is refused, the model not asked '
          'and no conversation made of it', () async {
        final catalog = _catalog();
        final store = sessions();
        final model = MockChatModel()..respondStream(['x']);
        final events = await describe(
          _agent(model, catalog, sessions: store).reply(
            const A2uiClientMessage(conversationId: 'c1', text: 'Hi'),
          ),
        );
        expect(events, [_unknown]);
        expect(model.prompts, isEmpty);
        expect(await store?.findById('c1'), isNull);
      });

      test("$kind, B cannot continue or read A's conversation: another "
          'owner is refused exactly as an unknown id', () async {
        final catalog = _catalog();
        final store = sessions();
        final model = MockChatModel()
          ..respondStream(['Oslo, four degrees.'])
          ..respondStream(['Colder tomorrow.']);
        final agent = _agent(model, catalog, sessions: store);
        final id = conversationIn(
          await describe(
            agent.reply(
              const A2uiClientMessage(text: 'Oslo?'),
              owner: 'ada',
            ),
          ),
        );
        for (final owner in ['bob', null]) {
          final events = await describe(
            agent.reply(
              A2uiClientMessage(conversationId: id, text: 'What did she ask?'),
              owner: owner,
            ),
          );
          expect(events, [_unknown], reason: 'owner $owner');
        }
        expect(model.prompts, hasLength(1));
        final events = await describe(
          agent.reply(
            A2uiClientMessage(conversationId: id, text: 'And tomorrow?'),
            owner: 'ada',
          ),
        );
        expect(events, ['text: Colder tomorrow.']);
        expect(
          [for (final m in model.prompts.last.messages) m.text],
          containsAllInOrder(['Oslo?', 'And tomorrow?']),
        );
      });
    }

    test(
      "with a SessionService the owner is the session's principalName",
      () async {
        final catalog = _catalog();
        final store = _sessions();
        final model = MockChatModel()..respondStream(['Hi.']);
        final id = conversationIn(
          await describe(
            _agent(model, catalog, sessions: store).reply(
              const A2uiClientMessage(text: 'Hi'),
              owner: 'ada',
            ),
          ),
        );
        final session = await store.findById(id);
        expect(SessionAttributes.principalNameOf(session!), 'ada');
      },
    );
  });
}

/// A PostgREST answer of a store, as a repository's error would carry it.
const _postgrest =
    'PostgREST answered 403: {"code":"42501","message":"permission denied '
    'for table ai_sessions"}';

/// A provider's answer, as its client's error would carry it.
const _provider = 'Incorrect API key provided: sk-live-0123456789';

/// A [SessionService] whose every call fails with [_error].
final class _BrokenSessions extends SessionService {
  _BrokenSessions(this._error);

  final Object _error;

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<Never>.error(_error);
}

/// A [SessionService] whose appends fail with [_error], the rest kept in
/// memory.
final class _UnwritableSessions extends SessionService {
  _UnwritableSessions(this._error);

  final Object _error;
  final SessionService _kept = _sessions();

  @override
  Future<Session> create(CreateSessionRequest request) => _kept.create(request);

  @override
  Future<Session?> findById(String sessionId) => _kept.findById(sessionId);

  @override
  Future<List<SessionEvent>> getEvents(
    String sessionId, [
    EventFilter? filter,
  ]) => _kept.getEvents(sessionId, filter);

  @override
  Future<int> getEventVersion(String sessionId) =>
      _kept.getEventVersion(sessionId);

  @override
  Future<bool> appendEvents(
    String sessionId,
    List<SessionEvent> events,
    int expectedVersion,
  ) => Future.error(_error);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

/// The failure of a conversation the agent does not know, or knows of
/// another owner.
const _unknown = 'failure: ${A2uiAgent.unknownConversation}';

SessionService _sessions() =>
    DefaultSessionService(InMemorySessionRepository());

/// The capabilities of a client with an inline catalog of a sticker.
Map<String, Object?> _inline() => {
  '1.0': {
    'supportedCatalogIds': ['stickers:a2ui/v1'],
    'inlineCatalogs': [
      {
        'catalogId': 'stickers:a2ui/v1',
        'protocolVersion': '1.0',
        'components': {
          'Sticker': {
            'type': 'object',
            'properties': {
              'emoji': {'type': 'string'},
            },
            'required': ['emoji'],
          },
        },
      },
    ],
  },
};
