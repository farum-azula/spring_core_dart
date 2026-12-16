// The agent on a server: the model's reply streamed as events (its text,
// the A2UI messages the client applies), checked against the catalog, the
// model asked to correct what fails; a client's text, action and data
// model; the history in a session or in memory; the catalogs a client
// supports and sends.
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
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
        'c1',
        const A2uiClientMessage(text: 'The weather in Oslo?'),
      ),
    );
    expect(events.first, startsWith('text: Here is'));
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
        'c1',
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
        'c1',
        const A2uiClientMessage(text: 'A map'),
      ),
    );
    expect(events, contains(startsWith('error: VALIDATION_FAILED on "map"')));
    expect(
      model.prompts.last.messages.last.text,
      contains('/components/root/url'),
    );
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
    await describe(
      agent.reply('c1', const A2uiClientMessage(text: 'A note on Tuesday')),
    );
    await describe(
      agent.reply(
        'c1',
        const A2uiClientMessage(
          messages: [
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
          dataModel: {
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
        'c1',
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
    await describe(
      _agent(model, catalog, sessions: sessions).reply(
        'c1',
        const A2uiClientMessage(text: 'Oslo?'),
      ),
    );
    final events = await describe(
      _agent(model, catalog, sessions: sessions).reply(
        'c1',
        const A2uiClientMessage(text: 'And tomorrow?'),
      ),
    );
    expect(events, ['text: Colder tomorrow.']);
    final second = model.prompts.last.messages;
    expect([
      for (final m in second) m.text,
    ], containsAllInOrder(['Oslo?', 'And tomorrow?']));
    expect(await sessions.getActiveMessages('c1'), hasLength(4));
  });

  test('without a SessionService the history is kept in memory, per '
      'conversation', () async {
    final catalog = _catalog();
    final model = MockChatModel()
      ..respondStream(['One.'])
      ..respondStream(['Two.'])
      ..respondStream(['Three.']);
    final agent = _agent(model, catalog);
    await describe(agent.reply('a', const A2uiClientMessage(text: 'first')));
    await describe(agent.reply('a', const A2uiClientMessage(text: 'second')));
    await describe(agent.reply('b', const A2uiClientMessage(text: 'other')));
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
    await describe(agent.reply('c1', const A2uiClientMessage(text: 'Oslo?')));
    final events = await describe(
      agent.reply('c1', const A2uiClientMessage(text: 'Warmer?')),
    );
    expect(events, contains('message: updateComponents'));
    expect(
      events,
      contains(startsWith('error: VALIDATION_FAILED on "weather"')),
    );
  });

  test('a client that supports a catalog the server does not know is '
      'refused, naming both', () async {
    final catalog = _catalog();
    final model = MockChatModel()..respondStream(['x']);
    final events = await describe(
      _agent(model, catalog).reply(
        'c1',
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
        'c1',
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
        'c1',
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
        'c1',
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
        'c1',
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
        'c1',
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
}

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
