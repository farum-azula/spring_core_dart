// The catalogs of spring.ai.a2ui.catalogs: read once at start from the
// application's resources or from a URL of an allowed origin, each at most
// spring.ai.a2ui.remote-catalogs.max-size, and told to the model beside
// the application's own.
import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show MockHttpTransport;
import 'package:test/test.dart';

import 'support.dart';

const _origin = 'https://catalogs.example.org';
const _url = '$_origin/notes.json';

/// A catalog document of one component, a note.
Map<String, Object?> _notes() => {
  'catalogId': 'notes:a2ui/v1',
  'protocolVersion': '1.0',
  'components': {
    'StickyNote': {
      'type': 'object',
      'description': 'A sticky note',
      'properties': {
        'text': {'type': 'string'},
      },
      'required': ['text'],
    },
  },
};

void main() {
  test('a catalog of an allowed origin is read once at start and told to '
      "the model beside the application's", () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, _url).respond(200, json: _notes());
    final model = MockChatModel()
      ..respondStream(['One.'])
      ..respondStream(['Two.']);
    await weatherRunner([
          'spring.ai.a2ui.catalogs=$_url',
          'spring.ai.a2ui.remote-catalogs.allowed-origins=$_origin',
          'spring.http.clients.allowed-addresses=catalogs.example.org',
        ])
        .withBeanOverride<HttpTransport>(server)
        .withBean<ChatModel>(() => model)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final documents = context.getBean<A2uiCatalogDocuments>();
          expect([for (final c in documents.catalogs) c.id], ['notes:a2ui/v1']);
          final agent = context.getBean<A2uiAgent>();
          await describe(agent.reply(const A2uiClientMessage(text: 'x')));
          await describe(agent.reply(const A2uiClientMessage(text: 'y')));
          expect(
            model.prompts.first.systemMessage!.text,
            contains('StickyNote'),
          );
          expect(
            model.prompts.first.systemMessage!.text,
            contains('WeatherCard'),
          );
        });
    expect(server.requests, hasLength(1));
  });

  test('a catalog of an origin not allowed fails the start, naming '
      'spring.ai.a2ui.remote-catalogs.allowed-origins, and is not '
      'requested', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, _url).respond(200, json: _notes());
    await weatherRunner(['spring.ai.a2ui.catalogs=$_url'])
        .withBeanOverride<HttpTransport>(server)
        .runAsync((context) async {
          expect(
            '${context.startupFailure}',
            allOf(
              contains(_url),
              contains('spring.ai.a2ui.remote-catalogs.allowed-origins'),
            ),
          );
        });
    expect(server.requests, isEmpty);
  });

  test('a catalog larger than spring.ai.a2ui.remote-catalogs.max-size fails '
      'the start, naming the property', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, _url).respond(200, json: _notes());
    await weatherRunner([
      'spring.ai.a2ui.catalogs=$_url',
      'spring.ai.a2ui.remote-catalogs.allowed-origins=$_origin',
      'spring.ai.a2ui.remote-catalogs.max-size=64B',
      'spring.http.clients.allowed-addresses=catalogs.example.org',
    ]).withBeanOverride<HttpTransport>(server).runAsync((context) async {
      expect(
        '${context.startupFailure}',
        contains('spring.ai.a2ui.remote-catalogs.max-size'),
      );
    });
  });

  test('a catalog of the resources is read without the network', () async {
    final server = MockHttpTransport();
    await weatherRunner(['spring.ai.a2ui.catalogs=resources:a2ui/notes.json'])
        .withUserConfiguration(
          BeanModule(
            'notesResources',
            const [],
            resources: {
              'a2ui/notes.json': const EmbeddedResource.text(
                '{"catalogId":"notes:a2ui/v1","protocolVersion":"1.0",'
                '"components":{"StickyNote":{"type":"object",'
                '"properties":{"text":{"type":"string"}}}}}',
              ),
            },
          ),
        )
        .withBeanOverride<HttpTransport>(server)
        .runAsync((context) async {
          expect(context.startupFailure, isNull);
          final documents = context.getBean<A2uiCatalogDocuments>();
          expect([for (final c in documents.catalogs) c.id], ['notes:a2ui/v1']);
        });
    expect(server.requests, isEmpty);
  });
}
