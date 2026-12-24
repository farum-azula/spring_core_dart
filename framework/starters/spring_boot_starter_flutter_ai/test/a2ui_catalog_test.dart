// The catalog of the application's A2UI components: their schema from the
// data classes (A2UI's types, children from the types, constraints in the
// descriptions), a surface the model wrote rendered with the typed data
// of its components (children built from their data, the parent found),
// the errors of a catalog made wrong.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show ApplicationContextRunner;

import 'app/library_app.dart';
import 'spring_gen/app/library_app.spring.dart';

// The test application's components, without the modules its build
// imports.
final _library = BeanModule(
  'library',
  [
    for (final definition in $application.definitions)
      if (definition.name != 'application') definition,
  ],
  introspections: $application.introspections,
  typeTests: $application.typeTests,
  typeDepths: $application.typeDepths,
);

late Reservations _reservations;

Future<A2uiCatalog> _catalog() async {
  A2uiCatalog? catalog;
  await const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterFlutterAiAutoConfiguration)
      .withUserConfiguration(_library)
      .withPropertyValues(['spring.application.name=library'])
      .runAsync((context) async {
        expect(context.startupFailure, isNull);
        catalog = context.getBean<A2uiCatalog>();
        _reservations = context.getBean<Reservations>();
      });
  return catalog!;
}

List<Map<String, Object?>> _surface(String catalogId) => [
  {
    'version': '1.0',
    'createSurface': {'surfaceId': 'library', 'catalogId': catalogId},
  },
  {
    'version': '1.0',
    'updateDataModel': {
      'surfaceId': 'library',
      'path': '/note',
      'value': 'bound',
    },
  },
  {
    'version': '1.0',
    'updateComponents': {
      'surfaceId': 'library',
      'components': [
        {
          'id': 'root',
          'component': 'BookCard',
          'title': 'Dune',
          'author': 'Frank Herbert',
          'year': 1965,
          'editions': ['a1', 'a2', 'a3'],
        },
        {
          'id': 'a1',
          'component': 'BookEdition',
          'format': 'Hardcover',
          'available': true,
          'onReserve': {
            'event': {
              'name': 'ReserveEdition',
              'context': {
                'note': {'@path': '/note'},
              },
            },
          },
        },
        {'id': 'a2', 'component': 'BookEdition', 'format': 'Paperback'},
        {
          'id': 'a3',
          'component': 'BookEdition',
          'format': 'E-book',
          'onReserve': {
            'event': {
              'name': 'ReserveEdition',
              'context': {'note': 'third'},
            },
          },
        },
      ],
    },
  },
];

void main() {
  test('the catalog: its id, the components of the beans, their schema '
      "in A2UI's types", () async {
    final catalog = await _catalog();
    expect(catalog.id, 'library:a2ui/v1');
    expect(catalog.implementation.id, 'library:a2ui/v1');
    expect(
      [for (final c in catalog.components) catalog.nameOf(c)],
      unorderedEquals(['BookCard', 'BookEdition', 'Rating']),
    );
    final card = catalog.schemaOf(
      catalog.components.firstWhere((c) => catalog.nameOf(c) == 'BookCard'),
    );
    final properties = card['properties']! as Map<String, Object?>;
    expect(card['required'], containsAll(['title', 'editions']));
    final title = properties['title']! as Map<String, Object?>;
    expect(
      title['commonTypesRef'],
      'common_types.json#/\$defs/DynamicString',
    );
    expect(title['description'], startsWith('The title of the book. '));
    expect(title['description'], contains('"minLength":1'));
    expect(
      card['description'],
      'A book the library has, with the editions a reader can reserve',
    );
    final year = properties['year']! as Map<String, Object?>;
    expect(year['commonTypesRef'], 'common_types.json#/\$defs/DynamicNumber');
    expect(
      year['description'],
      'The year of the first edition. It must satisfy '
      '{"minimum":0}.',
    );
    final editions = properties['editions']! as Map<String, Object?>;
    expect(editions[r'$ref'], r'common_types.json#/$defs/ChildList');
    expect(editions['description'], contains('"minItems":2'));
    expect(editions['description'], contains('"maxItems":4'));
    final edition = catalog.schemaOf(
      catalog.components.firstWhere((c) => catalog.nameOf(c) == 'BookEdition'),
    );
    expect(
      ((edition['properties']! as Map)['available'] as Map)['commonTypesRef'],
      'common_types.json#/\$defs/DynamicBoolean',
    );
  });

  testWidgets('a surface of the model: the card and its editions built from '
      'their typed data, each edition finding its card', (tester) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final processor = catalog.processor();
    SurfaceModel<ComponentImplementation>? surface;
    processor.model.onSurfaceCreated.subscribe((created) => surface = created);
    processor.processMessages([
      {
        'version': '1.0',
        'createSurface': {'surfaceId': 'library', 'catalogId': catalog.id},
      },
      {
        'version': '1.0',
        'updateComponents': {
          'surfaceId': 'library',
          'components': [
            {
              'id': 'root',
              'component': 'BookCard',
              'title': 'Dune',
              'author': 'Frank Herbert',
              'year': 1965,
              'editions': ['a1', 'a2', 'a3'],
            },
            {
              'id': 'a1',
              'component': 'BookEdition',
              'format': 'Hardcover',
              'available': true,
            },
            {'id': 'a2', 'component': 'BookEdition', 'format': 'Paperback'},
            {'id': 'a3', 'component': 'BookEdition', 'format': 'E-book'},
          ],
        },
      },
    ]);
    expect(surface, isNotNull);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiSurface(surface: surface!),
      ),
    );
    await tester.pump();
    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('Frank Herbert, 1965'), findsOneWidget);
    expect(find.text('Hardcover (Frank Herbert)'), findsOneWidget);
    expect(find.text('E-book (Frank Herbert)'), findsOneWidget);
    processor.dispose();
  });

  test(
    "the application's own A2uiCatalog bean replaces the starter's",
    () async {
      final own = A2uiCatalog(
        const [],
        ObjectMapper(),
        id: 'own:a2ui/v1',
        basicWidgets: const A2uiMaterialWidgets(),
        replyFormat: const A2uiAgentReplyFormat(),
      );
      await const ApplicationContextRunner()
          .withAutoConfiguration(springBootAutoConfiguration)
          .withAutoConfiguration(springBootStarterFlutterAiAutoConfiguration)
          .withBean<A2uiCatalog>(() => own)
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(identical(context.getBean<A2uiCatalog>(), own), isTrue);
          });
    },
  );

  test('the start-up errors name the class, also of a component given a '
      'name; a handler of a context no action has fails', () async {
    final catalog = await _catalog();
    String failure(void Function() make) {
      try {
        make();
      } on StateError catch (error) {
        return error.message;
      }
      fail('The catalog was made');
    }

    expect(
      failure(
        () => A2uiCatalog([
          A2uiComponent<_Plain>((plain, ui) => const SizedBox()),
        ], catalog.mapper),
      ),
      'The data of the A2uiComponent<_Plain> is no @Introspected class '
      'with a constructor',
    );
    expect(
      failure(
        () => A2uiCatalog([
          A2uiComponent<FixedRating>(
            (rating, ui) => const SizedBox(),
            name: 'Stars',
          ),
        ], catalog.mapper),
      ),
      '@A2uiBinding FixedRating.stars: the field is final, so the widget '
      'cannot change it',
    );
    expect(
      failure(
        () => A2uiCatalog(
          [A2uiComponent<BookCard>((card, ui) => const SizedBox())],
          catalog.mapper,
          handlers: [A2uiActionHandler<RenewLoan>((renew, event) {})],
        ),
      ),
      'The A2uiActionHandler of RenewLoan handles no action: no component '
      'of the catalog has an @A2uiAction field of class RenewLoan',
    );
  });

  test('two components of one name fail the catalog', () async {
    final catalog = await _catalog();
    expect(
      () => A2uiCatalog([
        A2uiComponent<BookEdition>((a, ui) => const SizedBox()),
        A2uiComponent<BookCard>(
          (a, ui) => const SizedBox(),
          name: 'BookEdition',
        ),
      ], catalog.mapper),
      throwsA(isA<StateError>()),
    );
  });

  test("an action's schema: the event named after its context's class, "
      'the context of its properties', () async {
    final catalog = await _catalog();
    final edition = catalog.schemaOf(
      catalog.components.firstWhere((c) => catalog.nameOf(c) == 'BookEdition'),
    );
    final onReserve =
        (edition['properties']! as Map<String, Object?>)['onReserve']!
            as Map<String, Object?>;
    final event =
        (onReserve['properties']! as Map<String, Object?>)['event']!
            as Map<String, Object?>;
    final eventProperties = event['properties']! as Map<String, Object?>;
    expect(eventProperties['name'], {'const': 'ReserveEdition'});
    expect(
      (((eventProperties['context']! as Map)['properties'] as Map)['note']
          as Map)['commonTypesRef'],
      'common_types.json#/\$defs/DynamicString',
    );
    expect(
      onReserve['description'],
      startsWith('What a tap on the edition does'),
    );
  });

  testWidgets('a tap runs the action: its handler gets the typed context '
      '(a binding resolved), the tapped edition and its card; an edition '
      'without an action is not tappable', (tester) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final unhandled = <String>[];
    final processor = catalog.processor(
      unhandled: (action) => unhandled.add(action.name),
    );
    SurfaceModel<ComponentImplementation>? surface;
    processor.model.onSurfaceCreated.subscribe((created) => surface = created);
    processor.processMessages(_surface(catalog.id));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiSurface(surface: surface!),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Hardcover (Frank Herbert)'));
    await tester.pump();
    await tester.tap(find.text('E-book (Frank Herbert)'));
    await tester.pump();
    await tester.tap(
      find.text('Paperback (Frank Herbert)'),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(_reservations.log, [
      'bound: Hardcover of Dune',
      'third: E-book of Dune',
    ]);
    expect(_reservations.byTitle, {'Dune': 'E-book'});
    expect(unhandled, isEmpty);
    processor.dispose();
  });

  testWidgets('an action without a handler goes to the unhandled callback', (
    tester,
  ) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final bare = A2uiCatalog(
      catalog.components,
      catalog.mapper,
      id: catalog.id,
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    final unhandled = <String>[];
    final processor = bare.processor(
      unhandled: (action) => unhandled.add('${action.name} ${action.context}'),
    );
    SurfaceModel<ComponentImplementation>? surface;
    processor.model.onSurfaceCreated.subscribe((created) => surface = created);
    processor.processMessages(_surface(bare.id));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiSurface(surface: surface!),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('E-book (Frank Herbert)'));
    await tester.pump();
    expect(unhandled, ['ReserveEdition {note: third}']);
    processor.dispose();
  });

  testWidgets('a binding: the schema asks for a data binding, a tap writes '
      'the changed field to the data model, a value past its constraint is '
      'refused and reported', (tester) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final rating = catalog.schemaOf(
      catalog.components.firstWhere((c) => catalog.nameOf(c) == 'Rating'),
    );
    expect(
      ((rating['properties']! as Map)['stars'] as Map)['commonTypesRef'],
      'common_types.json#/\$defs/DataBinding',
    );
    final processor = catalog.processor();
    SurfaceModel<ComponentImplementation>? surface;
    final errors = <String>[];
    processor.model.onSurfaceCreated.subscribe((created) {
      surface = created;
      created.onError.subscribe((e) => errors.add('${e.code} ${e.path}'));
    });
    processor.processMessages([
      {
        'version': '1.0',
        'createSurface': {'surfaceId': 'rate', 'catalogId': catalog.id},
      },
      {
        'version': '1.0',
        'updateDataModel': {'surfaceId': 'rate', 'path': '/stars', 'value': 4},
      },
      {
        'version': '1.0',
        'updateComponents': {
          'surfaceId': 'rate',
          'components': [
            {
              'id': 'root',
              'component': 'Rating',
              'stars': {'@path': '/stars'},
            },
          ],
        },
      },
    ]);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiSurface(surface: surface!),
      ),
    );
    await tester.pump();
    expect(find.text('4 stars'), findsOneWidget);
    await tester.tap(find.text('4 stars'));
    await tester.pump();
    expect(surface!.dataModel.get('/stars'), 5);
    expect(find.text('5 stars'), findsOneWidget);
    await tester.tap(find.text('5 stars'));
    await tester.pump();
    expect(surface!.dataModel.get('/stars'), 5);
    expect(errors, ['VALIDATION_FAILED /components/root/stars']);
    processor.dispose();
  });

  testWidgets('data that breaks its constraints is not drawn; the violation '
      'goes to the surface for the model to correct', (tester) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final processor = catalog.processor();
    SurfaceModel<ComponentImplementation>? surface;
    final errors = <String>[];
    processor.model.onSurfaceCreated.subscribe((created) {
      surface = created;
      created.onError.subscribe((e) => errors.add('${e.code} ${e.path}'));
    });
    processor.processMessages([
      {
        'version': '1.0',
        'createSurface': {'surfaceId': 'bad', 'catalogId': catalog.id},
      },
      {
        'version': '1.0',
        'updateComponents': {
          'surfaceId': 'bad',
          'components': [
            {'id': 'root', 'component': 'BookEdition', 'format': ' '},
          ],
        },
      },
    ]);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiSurface(surface: surface!),
      ),
    );
    await tester.pump();
    expect(find.textContaining('('), findsNothing);
    expect(errors, ['VALIDATION_FAILED /components/root/format']);
    processor.dispose();
  });
}

final class _Plain {}
