// The catalogs of spring.ai.a2ui.catalogs: locations read once at start
// through the ResourceLocations bean, pinned by their sha256, each from
// outside the build at most spring.ai.a2ui.remote-catalogs.max-size, and
// told to the model beside the application's own.
import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:spring_boot_starter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show MockHttpTransport;
import 'package:test/test.dart';

import 'support.dart';

const _url = 'https://catalogs.example.org/notes.json';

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

// An address whose first answer a cache keeps until it is told to forget it.
final class _Kept extends UrlResource {
  _Kept(super.url, this._server);

  final String Function() _server;
  Uint8List? _copy;

  @override
  Future<Uint8List> readAsBytes() async => _copy ??= utf8.encode(_server());

  @override
  Future<void> evict() async => _copy = null;

  @override
  UrlResource asConfigured({
    bool allowInsecure = false,
    int? maxBytes,
    String? sha256,
  }) => this;
}

void main() {
  test('a catalog at an address of the configuration is read once at start '
      "and told to the model beside the application's", () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, _url).respond(200, json: _notes());
    final model = MockChatModel()
      ..respondStream(['One.'])
      ..respondStream(['Two.']);
    await weatherRunner([
          'spring.ai.a2ui.catalogs[0]=$_url',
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

  test('a catalog whose content is not its pinned sha256 fails the start, '
      'naming the property', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, _url).respond(200, json: _notes());
    await weatherRunner([
      'spring.ai.a2ui.catalogs[0].location=$_url',
      'spring.ai.a2ui.catalogs[0].sha256=${'f' * 64}',
    ]).withBeanOverride<HttpTransport>(server).runAsync((context) async {
      expect(
        '${context.startupFailure}',
        allOf(contains(_url), contains('spring.ai.a2ui.catalogs[0].sha256')),
      );
    });
  });

  test('a catalog at a prefix nothing reads fails the start before any '
      'catalog is requested', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, _url).respond(200, json: _notes());
    await weatherRunner([
      'spring.ai.a2ui.catalogs[0]=$_url',
      'spring.ai.a2ui.catalogs[1]=vault:notes.json',
    ]).withBeanOverride<HttpTransport>(server).runAsync((context) async {
      expect(
        '${context.startupFailure}',
        contains('nothing reads spring.ai.a2ui.catalogs[1]'),
      );
    });
    expect(server.requests, isEmpty);
  });

  test('a catalog larger than spring.ai.a2ui.remote-catalogs.max-size fails '
      'the start, naming the property', () async {
    final server = MockHttpTransport()
      ..when(HttpMethod.get, _url).respond(200, json: _notes());
    await weatherRunner([
      'spring.ai.a2ui.catalogs[0]=$_url',
      'spring.ai.a2ui.remote-catalogs.max-size=64B',
    ]).withBeanOverride<HttpTransport>(server).runAsync((context) async {
      expect(
        '${context.startupFailure}',
        contains('spring.ai.a2ui.remote-catalogs.max-size'),
      );
    });
  });

  test('an answer that is no catalog is asked for again at the next start, '
      'not read from the copy a cache kept', () async {
    var answer = '{"error": "the bucket is being moved"}';
    final address = _Kept(Uri.parse(_url), () => answer);
    A2uiCatalogDocuments start() => A2uiCatalogDocuments(
      const [ResourceLocation(location: _url)],
      resources: ResourceLocations(
        DefaultResourceLoader(
          protocolResolvers: [
            FunctionProtocolResolver((location, loader) => address),
          ],
        ),
      ),
    );
    await expectLater(
      start().afterPropertiesSet(),
      throwsA(
        isStateError.having(
          (error) => error.message,
          'message',
          allOf(contains(_url), contains('no A2UI catalog document')),
        ),
      ),
    );
    answer = jsonEncode(_notes());
    final documents = start();
    await documents.afterPropertiesSet();
    expect([for (final c in documents.catalogs) c.id], ['notes:a2ui/v1']);
  });

  test('a catalog of the resources is read without the network', () async {
    final server = MockHttpTransport();
    await weatherRunner([
          'spring.ai.a2ui.catalogs[0]=resources:a2ui/notes.json',
        ])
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
