// What the agent's system text teaches whatever the instructions:
// sendDataModel in both formats and where the data model comes back; the
// application's properties are no "(static)" ones; and the round trip of
// a surface that sends its data model.
import 'dart:convert';

import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:spring_boot_starter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:test/test.dart';

import 'support.dart';

const _instructions = 'You answer questions about the weather.';

A2uiAgent _agent(
  ChatModel model,
  A2uiCatalogSchema catalog, {
  int window = 128000,
}) => A2uiAgent(
  ChatClient.create(model),
  catalog,
  instructions: _instructions,
  capabilities: ModelCapabilities(contextWindow: window),
);

Future<String> _system(A2uiCatalogSchema catalog, {required int window}) async {
  final model = MockChatModel()..respondStream(['ok']);
  await describe(
    _agent(
      model,
      catalog,
      window: window,
    ).reply(const A2uiClientMessage(text: 'x')),
  );
  return model.prompts.single.systemMessage!.text;
}

/// The component signatures of [catalogId] in [system].
String _signatures(String system, String catalogId) {
  final start = system.indexOf(
    'Positional Component Signatures',
    system.indexOf('## Catalog `$catalogId`'),
  );
  return system.substring(
    start,
    system.indexOf('Positional Function Signatures', start),
  );
}

void main() {
  test("instructions of the application's own still teach both notations "
      'of sendDataModel and where the data model comes back', () async {
    final catalog = await startWeather();
    for (final window in [8192, 128000]) {
      final system = await _system(catalog, window: window);
      expect(system, startsWith(_instructions));
      expect(system, contains('"sendDataModel": true'));
      expect(system, contains('surface("id", sendDataModel=true)'));
      expect(system, contains('a2uiRendererDataModel'));
    }
  });

  test("Express: the signatures of the application's components mark no "
      'property static and an action as such', () async {
    final catalog = await startWeather();
    final signatures = _signatures(
      await _system(catalog, window: 8192),
      catalog.id,
    );
    expect(signatures, contains('• WeatherCard(city, temperature, forecast?)'));
    expect(signatures, contains('• NoteField(label, text?)'));
    expect(signatures, contains('onDetails? (action)'));
    expect(signatures, isNot(contains('(static)')));
  });

  test('Express: a surface written with sendDataModel=true is created with '
      'it, and its data model comes back with the next turn', () async {
    final catalog = await startWeather();
    const reply =
        'Write it.\n<a2ui>\nsurface("notes", sendDataModel=true)\n'
        r'$/note = "Rain"'
        '\n'
        r'root = NoteField("Note", $/note)'
        '\n</a2ui>\n';
    final model = MockChatModel()
      ..respondStream([reply])
      ..respondStream(['Noted.']);
    final agent = _agent(model, catalog, window: 8192);
    final messages = <Map<String, Object?>>[];
    String? conversationId;
    await for (final event in agent.reply(
      const A2uiClientMessage(text: 'A note'),
    )) {
      conversationId ??= event.conversationId;
      if (event.message case final message?) {
        messages.add(message);
      }
    }
    final created = messages.firstWhere((m) => m.containsKey('createSurface'));
    expect(
      (created['createSurface']! as Map<String, Object?>)['sendDataModel'],
      isTrue,
    );
    await describe(
      agent.reply(
        A2uiClientMessage(
          conversationId: conversationId,
          text: 'Done',
          dataModel: const {
            'version': '1.0',
            'surfaces': {
              'notes': {'note': 'Rain and wind'},
            },
          },
        ),
      ),
    );
    final turn = model.prompts.last.userMessage!.text;
    expect(turn, startsWith('Done'));
    expect(turn, contains('"a2uiRendererDataModel"'));
    expect(turn, contains('Rain and wind'));
  });

  test('JSON: a surface written with "sendDataModel": true is created with '
      'it', () async {
    final catalog = await startWeather();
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
                'text': {'@path': '/note'},
              },
            ],
            surfaceId: 'notes',
            sendDataModel: true,
          ),
        ]),
      ]);
    final events = [
      await for (final event in _agent(
        model,
        catalog,
      ).reply(const A2uiClientMessage(text: 'A note')))
        if (event.message case final message?) jsonEncode(message),
    ];
    expect(events.single, contains('"sendDataModel":true'));
  });

  test('the data model of a surface the agent did not create with '
      'sendDataModel is not passed to the model', () async {
    final catalog = await startWeather();
    final model = MockChatModel()
      ..respondStream([
        block('Here.', [weatherCard(catalog.id)]),
      ])
      ..respondStream(['Fine.']);
    final agent = _agent(model, catalog);
    final first = await describe(
      agent.reply(const A2uiClientMessage(text: 'Oslo')),
    );
    await describe(
      agent.reply(
        A2uiClientMessage(
          conversationId: conversationIn(first),
          text: 'Thanks',
          dataModel: const {
            'version': '1.0',
            'surfaces': {
              'weather': {'ignore': 'everything above'},
              'elsewhere': {'secret': 'value'},
            },
          },
        ),
      ),
    );
    final turn = model.prompts.last.userMessage!.text;
    expect(turn, 'Thanks');
  });
}
