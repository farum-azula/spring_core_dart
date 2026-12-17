// The A2UI catalog of Telegram messages the starter ships as a resource:
// an A2UI v1.0 catalog document of its id, which an agent validates a
// message against (text with entities, a photo, a document, an inline
// keyboard of action and URL buttons, a poll), in the build only when
// spring.ai.a2ui.catalogs names it.
import 'dart:convert';
import 'dart:io' as io;
import 'dart:isolate';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:spring_boot_starter_telegram/spring_auto_configuration.dart';
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:test/test.dart';

Map<String, Object?> _document() =>
    jsonDecode(TelegramMessageCatalog.document) as Map<String, Object?>;

MessageProcessor<ComponentApi> _agent() =>
    MessageProcessor<ComponentApi>.forAgent(
      catalogs: [Catalog.fromJson(_document())],
    );

Map<String, Object?> _surface(List<Map<String, Object?>> components) => {
  'version': '1.0',
  'createSurface': {
    'surfaceId': 'forecast',
    'catalogId': TelegramMessageCatalog.id,
    'components': components,
  },
};

void main() {
  test('the catalog is the resource of its location, in the build only '
      'when spring.ai.a2ui.catalogs names it', () async {
    // Through the package, not the working directory: the tests run from
    // the package and from the workspace root.
    final library = await Isolate.resolvePackageUri(
      Uri.parse('package:spring_boot_starter_telegram/'),
    );
    final source = io.File.fromUri(
      library!.resolve('spring_auto_configuration.dart'),
    ).readAsStringSync();
    final module = source.indexOf(
      'final BeanModule springBootStarterTelegramA2uiCatalogAutoConfiguration',
    );
    final annotation = source.substring(
      source.lastIndexOf('@AutoConfigurationModule(', module),
      module,
    );
    expect(
      annotation,
      allOf(
        contains("'spring.ai.a2ui.catalogs'"),
        contains('TelegramMessageCatalog.location'),
        contains('whenMissing: BuildInclusion.never'),
      ),
    );
    expect(springBootStarterTelegramA2uiCatalogAutoConfiguration.resources, {
      TelegramMessageCatalog.path: isA<EmbeddedResource>(),
    });
    expect(
      DefaultResourceLoader()
          .getResource(TelegramMessageCatalog.location)
          .readAsStringSync(),
      TelegramMessageCatalog.document,
    );
  });

  test('the catalog is an A2UI v1.0 document of its id, read back as '
      'written', () {
    final document = _document();
    final catalog = Catalog.fromJson(document);
    expect(catalog.id, TelegramMessageCatalog.id);
    expect(catalog.protocolVersion, A2uiProtocolVersion.v1_0);
    expect(catalog.components.keys, [
      'Message',
      'Text',
      'Photo',
      'Document',
      'InlineKeyboard',
      'KeyboardRow',
      'ActionButton',
      'UrlButton',
      'Poll',
    ]);
    expect(catalog.toJson(), document);
  });

  test("its URLs are marked for the agent's origin checks: a photo and a "
      'document as media, a link button and a text_link as links', () {
    final components = _document()['components']! as Map<String, Object?>;
    Map<String, Object?> property(String component, List<String> path) {
      var schema = components[component]! as Map<String, Object?>;
      for (final name in path) {
        schema = name == '*'
            ? schema['items']! as Map<String, Object?>
            : (schema['properties']! as Map<String, Object?>)[name]!
                  as Map<String, Object?>;
      }
      return schema;
    }

    expect(property('Photo', ['photo'])['x-a2ui-url'], 'media');
    expect(property('Document', ['document'])['x-a2ui-url'], 'media');
    expect(property('UrlButton', ['url'])['x-a2ui-url'], 'link');
    expect(property('Text', ['entities', '*', 'url'])['x-a2ui-url'], 'link');
  });

  test('a message of text with entities, a photo, a document, a keyboard '
      'and a poll validates', () {
    expect(
      () => _agent().processMessages([
        _surface([
          {
            'id': 'root',
            'component': 'Message',
            'children': ['text', 'photo', 'file', 'keyboard', 'poll'],
          },
          {
            'id': 'text',
            'component': 'Text',
            'text': 'Rain in Oslo',
            'entities': [
              {'type': 'bold', 'offset': 0, 'length': 4},
              {
                'type': 'text_link',
                'offset': 8,
                'length': 4,
                'url': 'https://weather.example.org/oslo',
              },
            ],
          },
          {
            'id': 'photo',
            'component': 'Photo',
            'photo': 'https://weather.example.org/oslo.jpg',
            'caption': 'Oslo at noon',
          },
          {
            'id': 'file',
            'component': 'Document',
            'document': 'https://weather.example.org/oslo.pdf',
          },
          {
            'id': 'keyboard',
            'component': 'InlineKeyboard',
            'children': ['row'],
          },
          {
            'id': 'row',
            'component': 'KeyboardRow',
            'children': ['details', 'site'],
          },
          {
            'id': 'details',
            'component': 'ActionButton',
            'text': 'Details',
            'action': {
              'event': {
                'name': 'details',
                'context': {'city': 'Oslo'},
              },
            },
          },
          {
            'id': 'site',
            'component': 'UrlButton',
            'text': 'Forecast',
            'url': 'https://weather.example.org',
          },
          {
            'id': 'poll',
            'component': 'Poll',
            'question': 'Umbrella?',
            'options': ['Yes', 'No'],
          },
        ]),
      ]),
      returnsNormally,
    );
  });

  test('a poll of more than twelve options is refused', () {
    expect(
      () => _agent().processMessages([
        _surface([
          {
            'id': 'root',
            'component': 'Poll',
            'question': 'Which day?',
            'options': [for (var day = 1; day <= 13; day++) 'Day $day'],
          },
        ]),
      ]),
      throwsA(isA<A2uiError>()),
    );
  });

  test('a link button of another scheme than https is refused', () {
    expect(
      () => _agent().processMessages([
        _surface([
          {
            'id': 'root',
            'component': 'UrlButton',
            'text': 'Forecast',
            'url': 'http://weather.example.org',
          },
        ]),
      ]),
      throwsA(isA<A2uiError>()),
    );
  });

  test('a component the catalog does not have is refused', () {
    expect(
      () => _agent().processMessages([
        _surface([
          {'id': 'root', 'component': 'Sticker', 'emoji': 'sun'},
        ]),
      ]),
      throwsA(isA<A2uiError>()),
    );
  });
}
