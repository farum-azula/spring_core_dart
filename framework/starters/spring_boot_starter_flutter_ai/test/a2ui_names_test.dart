// The names the model writes come from the generated introspection (the
// class name kept as a string), never from `Type.toString()`, which a
// release web build minifies (`minified:cb`, dart2wasm `ClassNNN`). Here
// the introspections name the classes otherwise than their Dart types, so
// a name taken from the type would not match. A name must be an A2UI
// identifier (UAX #31), or the catalog fails at its constructor.
import 'package:a2ui_core/a2ui_core.dart' show Catalog;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'app/library_app.dart';
import 'spring_gen/app/library_app.spring.dart';
import 'support/library.dart';

/// [original] under the class name [name].
Introspection<T> _renamed<T extends Object>(
  Introspection<Object> original,
  String name,
) {
  final typed = original as Introspection<T>;
  return Introspection<T>(
    className: name,
    properties: typed.properties.toList(),
    methods: typed.methods.toList(),
    annotations: typed.annotations,
    parts: typed.parts,
    constructor: typed.constructor,
    library: typed.library,
  );
}

void main() {
  late List<String> log;
  late A2uiCatalog catalog;
  late A2uiComponent<Object> rating;

  setUp(() {
    final introspections = [
      for (final introspection in $application.introspections)
        switch (introspection.type) {
          const (Rating) => _renamed<Rating>(introspection, 'Score'),
          const (BookEdition) => _renamed<BookEdition>(
            introspection,
            'Edition',
          ),
          const (ReserveEdition) => _renamed<ReserveEdition>(
            introspection,
            'Reserve',
          ),
          _ => introspection,
        },
    ];
    log = [];
    rating = A2uiComponent<Rating>((rating, ui) => Text('${rating.stars}'));
    catalog = A2uiCatalog(
      [
        rating,
        A2uiComponent<BookEdition>(
          (edition, ui) => GestureDetector(
            onTap: ui.run(edition.onReserve),
            child: Text(edition.format),
          ),
        ),
      ],
      ObjectMapper(introspector: Introspector(introspections: introspections)),
      id: 'names:a2ui/v1',
      handlers: [
        A2uiActionHandler<ReserveEdition>(
          (reserve, event) => log.add(
            '${event.name} ${event.source<BookEdition>()?.format}',
          ),
        ),
      ],
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
  });

  test("a component's name is its class's from the introspection, or the "
      "one it is given; an action's event is its context class's", () {
    expect(catalog.nameOf(rating), 'Score');
    expect(
      (catalog.document()['components']! as Map).keys,
      ['Score', 'Edition'],
    );
    final edition = catalog.schemaOf(catalog.components.last);
    final event =
        (((edition['properties']! as Map)['onReserve'] as Map)['properties']
                as Map)['event']
            as Map;
    expect((event['properties'] as Map)['name'], {'const': 'Reserve'});
    final named = A2uiCatalog(
      [A2uiComponent<Rating>((rating, ui) => const SizedBox(), name: 'Stars')],
      catalog.mapper,
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    expect(named.nameOf(named.components.single), 'Stars');
  });

  test("a component's name that is no A2UI identifier (UAX #31) fails the "
      "catalog's constructor, given or its class's; the document of valid "
      'names reads back', () {
    Matcher refused(String name) => throwsA(
      isA<StateError>().having(
        (error) => error.message,
        'message',
        allOf(contains('"$name"'), contains('UAX #31')),
      ),
    );
    for (final name in ['minified:cb', 'Book Card', '1Card', 'Book-Card']) {
      expect(
        () => A2uiCatalog([
          A2uiComponent<Rating>((rating, ui) => const SizedBox(), name: name),
        ], catalog.mapper),
        refused(name),
      );
    }
    final dollar = ObjectMapper(
      introspector: Introspector(
        introspections: [
          for (final introspection in $application.introspections)
            if (introspection.type == Rating)
              _renamed<Rating>(introspection, r'Rating$1')
            else
              introspection,
        ],
      ),
    );
    expect(
      () => A2uiCatalog([
        A2uiComponent<Rating>((rating, ui) => const SizedBox()),
      ], dollar),
      refused(r'Rating$1'),
    );
    expect(
      Catalog.fromJson(catalog.document()).components.keys,
      ['Score', 'Edition'],
    );
  });

  testWidgets('a surface of those names is drawn, and the action of the '
      "context's class name reaches the handler of that class", (
    tester,
  ) async {
    SurfaceModel<ComponentImplementation>? surface;
    final errors = <String>[];
    final processor = processorOf(
      catalog,
      errors: errors,
      created: (created) => surface = created,
    );
    addTearDown(processor.dispose);
    processor.processMessages([
      createSurface(catalog.id, [
        {
          'id': 'root',
          'component': 'Edition',
          'format': 'Hardcover',
          'onReserve': {
            'event': {'name': 'Reserve'},
          },
        },
      ]),
    ]);
    await showSurface(tester, surface!);
    await tester.tap(find.text('Hardcover'));
    await tester.pump();
    expect(log, ['Reserve Hardcover']);
    expect(errors, isEmpty);
  });
}
