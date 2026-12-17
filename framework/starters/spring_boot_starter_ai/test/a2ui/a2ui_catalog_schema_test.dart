// The A2UI catalog without Flutter: the components the model may use, by
// their data classes, their schemas in A2UI's types, the checks that fail
// a catalog at start, the catalog document, the module's build switch and
// the catalog's id.
import 'package:a2ui_core/a2ui_core.dart' show Catalog;
import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:test/test.dart';

import '../support/build_switch.dart';
import 'app/a2ui_app.dart';
import 'support.dart';

A2uiCatalogSchema _weather({
  List<A2uiComponentSchema<Object>>? components,
  List<A2uiFunction<Object, Object?>> functions = const [],
  List<A2uiActionHandler<Object>> handlers = const [],
  Iterable<String> allowedMediaOrigins = const [],
}) => A2uiCatalogSchema(
  components ??
      const [
        A2uiComponentSchema<WeatherCard>(),
        A2uiComponentSchema<ForecastDay>(),
      ],
  weatherMapper(),
  id: 'weather:a2ui/v1',
  functions: functions,
  handlers: handlers,
  allowedMediaOrigins: allowedMediaOrigins,
);

Matcher _failsWith(String message) =>
    throwsA(isA<StateError>().having((e) => e.message, 'message', message));

void main() {
  test('the A2UI module is in the build only when spring.ai.a2ui.enabled '
      'is true', () {
    expect(
      buildSwitch('springBootStarterAiA2uiAutoConfiguration'),
      allOf(
        contains("'spring.ai.a2ui.enabled'"),
        contains('whenMissing: BuildInclusion.never'),
      ),
    );
  });

  test('the starter makes the catalog of every A2uiComponentSchema and '
      'A2uiFunction bean, its id <spring.application.name>:a2ui/v1', () async {
    final catalog = await startWeather();
    expect(catalog.id, 'weather:a2ui/v1');
    expect(
      [for (final component in catalog.components) catalog.nameOf(component)],
      unorderedEquals(['WeatherCard', 'ForecastDay', 'NoteField']),
    );
    expect([for (final f in catalog.functions) f.name], ['windChill']);
  });

  test('spring.ai.a2ui.catalog-id names the catalog; without it, '
      'spring.ai.a2ui.catalog-url does', () async {
    final named = await startWeather([
      'spring.ai.a2ui.catalog-id=weather:a2ui/v2',
      'spring.ai.a2ui.catalog-url=https://api.example.org/a2ui/catalog.json',
    ]);
    expect(named.id, 'weather:a2ui/v2');
    final served = await startWeather([
      'spring.ai.a2ui.catalog-url=https://api.example.org/a2ui/catalog.json',
    ]);
    expect(served.id, 'https://api.example.org/a2ui/catalog.json');
  });

  test("a component's schema is its class's in A2UI's types: its "
      'constraints in its descriptions, its children by reference', () {
    final catalog = _weather();
    final card = catalog.schemaOf(catalog.components.first);
    expect(card['description'], "A card with one city's weather");
    final properties = card['properties']! as Map<String, Object?>;
    final city = properties['city']! as Map<String, Object?>;
    expect(city['commonTypesRef'], r'common_types.json#/$defs/DynamicString');
    expect(city['description'], startsWith('The name of the city. '));
    final temperature = properties['temperature']! as Map<String, Object?>;
    expect(
      temperature['description'],
      'The temperature in degrees Celsius. It must satisfy '
      '{"minimum":-90,"maximum":60}.',
    );
    final forecast = properties['forecast']! as Map<String, Object?>;
    expect(forecast[r'$ref'], r'common_types.json#/$defs/ChildList');
    final day = catalog.schemaOf(catalog.components.last);
    final onDetails =
        (day['properties']! as Map<String, Object?>)['onDetails']!
            as Map<String, Object?>;
    expect(onDetails['description'], contains('The action DayDetails'));
  });

  test('each check of the catalog fails its start with the error it gave in '
      'the Flutter starter', () {
    expect(
      () => _weather(
        components: const [
          A2uiComponentSchema<WeatherCard>(name: 'Weather-Card'),
        ],
      ),
      _failsWith(
        'The A2uiComponent name "Weather-Card" is no A2UI identifier '
        '(UAX #31: a letter or "_" first, then letters, digits or "_")',
      ),
    );
    expect(
      () => _weather(
        components: const [
          A2uiComponentSchema<WeatherCard>(name: 'Card'),
          A2uiComponentSchema<ForecastDay>(name: 'Card'),
        ],
      ),
      _failsWith('Two A2uiComponent beans are named Card'),
    );
    expect(
      () => _weather(components: const [A2uiComponentSchema<String>()]),
      _failsWith(
        'The data of the A2uiComponent<String> is no @Introspected class '
        'with a constructor',
      ),
    );
    expect(
      () => _weather(components: const [A2uiComponentSchema<FixedNote>()]),
      _failsWith(
        '@A2uiBinding FixedNote.text: the field is final, so the widget '
        'cannot change it',
      ),
    );
    expect(
      () => _weather(components: const [A2uiComponentSchema<BrokenDay>()]),
      _failsWith(
        '@A2uiAction BrokenDay.onTap: its type String is no @Introspected '
        'class with a constructor',
      ),
    );
    expect(
      () => _weather(components: const [A2uiComponentSchema<PriceTag>()]),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains(r'The property "amount$" of the A2uiComponent PriceTag'),
        ),
      ),
    );
    expect(
      () => _weather(components: const [A2uiComponentSchema<DashedLabel>()]),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('(its field text)'),
        ),
      ),
    );
    expect(
      () => _weather(
        handlers: [A2uiActionHandler<WindChill>((chill, event) {})],
      ),
      _failsWith(
        'The A2uiActionHandler of WindChill handles no action: no component '
        'of the catalog has an @A2uiAction field of class WindChill',
      ),
    );
    expect(
      () => _weather(
        functions: [A2uiFunction<WindChill, int>('formatString', (c) => 0)],
      ),
      _failsWith(
        "The A2uiFunction formatString has the name of a function of A2UI's "
        'basic catalog: give it another name',
      ),
    );
    expect(
      () => _weather(
        functions: [
          A2uiFunction<WindChill, int>('chill', (c) => 0),
          A2uiFunction<WindChill, int>('chill', (c) => 1),
        ],
      ),
      _failsWith('Two A2uiFunction functions are named chill'),
    );
    expect(
      () => _weather(allowedMediaOrigins: ['http://maps.example.org']),
      throwsArgumentError,
    );
  });

  test('the catalog document reads back with A2UI as the same catalog: its '
      "id, its components' and functions' schemas", () {
    final catalog = _weather(
      functions: [
        A2uiFunction<WindChill, int>(
          'windChill',
          (chill) => chill.temperature - chill.wind ~/ 5,
        ),
      ],
    );
    final document = catalog.document();
    final read = Catalog.fromJson(document);
    expect(read.id, 'weather:a2ui/v1');
    expect(
      read.components.keys,
      unorderedEquals(['WeatherCard', 'ForecastDay']),
    );
    expect(read.functions.keys, ['windChill']);
    expect(read.toJson(), document);
  });

  test('a surface whose data breaks a constraint is a VALIDATION_FAILED at '
      'the property, in the names the model writes', () {
    final catalog = _weather();
    final processor = catalog.processorOf(catalog.catalogs);
    addTearDown(processor.dispose);
    processor.processMessages([
      weatherCard(catalog.id, temperature: 75),
    ]);
    final surface = processor.model.getSurface('weather')!;
    const failure =
        'VALIDATION_FAILED /components/root/temperature temperature must be '
        'less than or equal to 60';
    expect(
      [
        for (final error in catalog.validate(surface))
          '${error.code} ${error.path} ${error.message}',
      ],
      [failure],
    );
  });

  test('a media URL of an origin not allowed is refused while the answer '
      'is validated; one of an allowed origin passes', () {
    final catalog = _weather(allowedMediaOrigins: ['https://maps.example.org']);
    final processor = catalog.processorOf(catalog.catalogs);
    addTearDown(processor.dispose);
    for (final (surfaceId, url) in [
      ('allowed', 'https://maps.example.org/oslo.png'),
      ('refused', 'https://tracker.example/p.png?q=secret'),
    ]) {
      processor.processMessages([
        createSurface(catalog.basic.id, [
          {'id': 'root', 'component': 'Image', 'url': url},
        ], surfaceId: surfaceId),
      ]);
    }
    expect(catalog.validate(processor.model.getSurface('allowed')!), isEmpty);
    final refused = catalog.validate(processor.model.getSurface('refused')!);
    expect(
      [for (final e in refused) '${e.code} ${e.path}'],
      [
        'VALIDATION_FAILED /components/root/url',
      ],
    );
    expect(
      refused.single.message,
      contains('spring.ai.a2ui.media.allowed-origins'),
    );
  });

  test(
    'the bean takes the link origins of spring.ai.a2ui.links.allowed-origins '
    '(none by default), and an origin that is no https origin fails the '
    'start naming the property',
    () async {
      expect((await startWeather()).allowedLinkOrigins, isEmpty);
      expect(
        (await startWeather([
          'spring.ai.a2ui.links.allowed-origins=https://weather.example.org/',
        ])).allowedLinkOrigins,
        {'https://weather.example.org'},
      );
      await weatherRunner([
        'spring.ai.a2ui.links.allowed-origins=http://weather.example.org',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          contains('spring.ai.a2ui.links.allowed-origins'),
        );
      });
    },
  );
}
