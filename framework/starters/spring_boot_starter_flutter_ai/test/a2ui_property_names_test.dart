// The names of a component's properties are their JSON names, as the
// mapper reads and writes them: a `@JsonProperty` name, a class's
// `@JsonNaming`, the mapper's naming strategy
// (`spring.json.property-naming-strategy`). The schema tells the model
// those names and the catalog reads those names, the properties of an
// action's context too, and its errors are at those names. A property
// name that is no A2UI identifier (UAX #31) fails the catalog's
// constructor.
import 'package:a2ui_core/a2ui_core.dart' show Catalog;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'app/library_app.dart';
import 'support/library.dart';

/// The names of the properties of [schema].
List<String> _names(Map<String, Object?> schema) => [
  ...(schema['properties']! as Map<String, Object?>).keys,
];

/// The names of the properties of the context of the action [field] in
/// [schema].
List<String> _contextNames(Map<String, Object?> schema, String field) {
  final action =
      (schema['properties']! as Map<String, Object?>)[field]!
          as Map<String, Object?>;
  final event =
      (action['properties']! as Map<String, Object?>)['event']!
          as Map<String, Object?>;
  final context =
      (event['properties']! as Map<String, Object?>)['context']!
          as Map<String, Object?>;
  return _names(context);
}

/// Draws the surface [surfaceId] of [components] with [processor], the
/// surface it made to [surfaces].
Future<void> _draw(
  WidgetTester tester,
  MessageProcessor<ComponentImplementation> processor,
  List<SurfaceModel<ComponentImplementation>> surfaces,
  String catalogId,
  List<Map<String, Object?>> components, {
  String surfaceId = 'library',
}) async {
  processor.processMessages([
    createSurface(catalogId, components, surfaceId: surfaceId),
  ]);
  await showSurface(tester, surfaces.last);
}

void main() {
  testWidgets('@JsonProperty: the schema names the property by its JSON '
      'name, the catalog reads it by that name, its errors are at it', (
    tester,
  ) async {
    final (library, _) = await startLibraryIn(tester);
    final notice = A2uiComponent<ShelfNotice>(
      (notice, ui) => Text('notice: ${notice.label}'),
    );
    final catalog = A2uiCatalog(
      [notice],
      library.mapper,
      id: 'names:a2ui/v1',
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    final schema = catalog.schemaOf(notice);
    expect(_names(schema), ['display_label']);
    expect(schema['required'], ['display_label']);

    final errors = <String>[];
    final surfaces = <SurfaceModel<ComponentImplementation>>[];
    final processor = processorOf(
      catalog,
      errors: errors,
      created: surfaces.add,
    );
    addTearDown(processor.dispose);
    await _draw(tester, processor, surfaces, catalog.id, [
      {'id': 'root', 'component': 'ShelfNotice', 'display_label': 'Quiet'},
    ]);
    expect(find.text('notice: Quiet'), findsOneWidget);
    expect(errors, isEmpty);

    await _draw(tester, processor, surfaces, catalog.id, [
      {'id': 'root', 'component': 'ShelfNotice', 'display_label': ' '},
    ], surfaceId: 'blank');
    await tester.pump();
    expect(errors, ['VALIDATION_FAILED /components/root/display_label']);
    expect(
      catalog.validate(surfaces.last).single.message,
      'display_label must not be blank',
    );
  });

  testWidgets("@JsonNaming: the class's properties in its naming, in the "
      'schema and as read; an error at the name the model wrote', (
    tester,
  ) async {
    final (library, _) = await startLibraryIn(tester);
    final renewals = <String>[];
    final slip = A2uiComponent<LoanSlip>(
      (slip, ui) => GestureDetector(
        onTap: ui.run(slip.onRenew),
        child: Text('${slip.readerName}, due in ${slip.dueInDays} days'),
      ),
    );
    final catalog = A2uiCatalog(
      [slip],
      library.mapper,
      id: 'names:a2ui/v1',
      handlers: [
        A2uiActionHandler<RenewLoan>(
          (renew, event) =>
              renewals.add('${renew.extraDays} ${renew.readerNote}'),
        ),
      ],
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    final schema = catalog.schemaOf(slip);
    expect(_names(schema), ['reader_name', 'due_in_days', 'on_renew']);
    expect(_contextNames(schema, 'on_renew'), ['extraDays', 'readerNote']);

    final errors = <String>[];
    final surfaces = <SurfaceModel<ComponentImplementation>>[];
    final processor = processorOf(
      catalog,
      errors: errors,
      created: surfaces.add,
    );
    addTearDown(processor.dispose);
    await _draw(tester, processor, surfaces, catalog.id, [
      {
        'id': 'root',
        'component': 'LoanSlip',
        'reader_name': 'Ada',
        'due_in_days': 7,
        'on_renew': {
          'event': {
            'name': 'RenewLoan',
            'context': {'extraDays': 7, 'readerNote': 'exam week'},
          },
        },
      },
    ]);
    await tester.tap(find.text('Ada, due in 7 days'));
    await tester.pump();
    expect(renewals, ['7 exam week']);
    expect(errors, isEmpty);

    await _draw(tester, processor, surfaces, catalog.id, [
      {
        'id': 'root',
        'component': 'LoanSlip',
        'reader_name': 'Ada',
        'due_in_days': 0,
      },
    ], surfaceId: 'overdue');
    await tester.pump();
    expect(errors, ['VALIDATION_FAILED /components/root/due_in_days']);
    expect(
      catalog.validate(surfaces.last).single.message,
      'due_in_days must be greater than or equal to 1',
    );
  });

  // Every naming strategy whose names are A2UI identifiers (kebab and dot
  // case are not: see below).
  for (final (strategy, desk, renew, extra, note) in [
    ('LOWER_CAMEL_CASE', 'pickupDesk', 'onRenew', 'extraDays', 'readerNote'),
    ('UPPER_CAMEL_CASE', 'PickupDesk', 'OnRenew', 'ExtraDays', 'ReaderNote'),
    ('SNAKE_CASE', 'pickup_desk', 'on_renew', 'extra_days', 'reader_note'),
    (
      'UPPER_SNAKE_CASE',
      'PICKUP_DESK',
      'ON_RENEW',
      'EXTRA_DAYS',
      'READER_NOTE',
    ),
    ('LOWER_CASE', 'pickupdesk', 'onrenew', 'extradays', 'readernote'),
  ]) {
    testWidgets('spring.json.property-naming-strategy=$strategy: a '
        "component's properties and its action context's in that naming, "
        'in the schema and as read; an error at the name the model wrote', (
      tester,
    ) async {
      final (library, _) = await startLibraryIn(
        tester,
        properties: ['spring.json.property-naming-strategy=$strategy'],
      );
      final renewals = <String>[];
      final hold = A2uiComponent<BookHold>(
        (hold, ui) => GestureDetector(
          onTap: ui.run(hold.onRenew),
          child: Text('hold at ${hold.pickupDesk}'),
        ),
      );
      final catalog = A2uiCatalog(
        [hold],
        library.mapper,
        id: 'names:a2ui/v1',
        handlers: [
          A2uiActionHandler<RenewLoan>(
            (renew, event) =>
                renewals.add('${renew.extraDays} ${renew.readerNote}'),
          ),
        ],
        basicWidgets: const A2uiMaterialWidgets(),
        replyFormat: const A2uiAgentReplyFormat(),
      );
      final schema = catalog.schemaOf(hold);
      expect(_names(schema), [desk, renew]);
      expect(_contextNames(schema, renew), [extra, note]);

      final errors = <String>[];
      final surfaces = <SurfaceModel<ComponentImplementation>>[];
      final processor = processorOf(
        catalog,
        errors: errors,
        created: surfaces.add,
      );
      addTearDown(processor.dispose);
      Map<String, Object?> holdOf(int days) => {
        'id': 'root',
        'component': 'BookHold',
        desk: 'North',
        renew: {
          'event': {
            'name': 'RenewLoan',
            'context': {extra: days, note: 'exam week'},
          },
        },
      };
      await _draw(tester, processor, surfaces, catalog.id, [holdOf(7)]);
      await tester.tap(find.text('hold at North'));
      await tester.pump();
      expect(renewals, ['7 exam week']);
      expect(errors, isEmpty);

      final messages = <String>[];
      await _draw(tester, processor, surfaces, catalog.id, [
        holdOf(40),
      ], surfaceId: 'long');
      surfaces.last.onError.subscribe((error) => messages.add(error.message));
      await tester.tap(find.text('hold at North'));
      await tester.pump();
      expect(renewals, hasLength(1));
      expect(errors, [
        'VALIDATION_FAILED /components/root/$renew/event/context/$extra',
      ]);
      expect(messages, ['$extra must be less than or equal to 30']);
    });
  }

  test('a property name that is no A2UI identifier (UAX #31) fails the '
      "catalog's constructor: a Dart field's, a JSON rename's; a catalog of "
      'renamed properties reads back from its document', () async {
    final (library, _) = await startLibrary();
    Matcher refused(String name, String component, [String? field]) => throwsA(
      isA<StateError>().having(
        (error) => error.message,
        'message',
        allOf([
          contains('"$name"'),
          contains('A2uiComponent $component'),
          contains('UAX #31'),
          if (field != null) contains('its field $field'),
        ]),
      ),
    );
    expect(
      () => A2uiCatalog([
        A2uiComponent<PriceTag>((tag, ui) => Text(tag.amount$)),
      ], library.mapper),
      refused(r'amount$', 'PriceTag'),
    );
    expect(
      () => A2uiCatalog([
        A2uiComponent<DashedLabel>((label, ui) => Text(label.text)),
      ], library.mapper),
      refused('display-label', 'DashedLabel', 'text'),
    );
    final renamed = A2uiCatalog(
      [
        A2uiComponent<ShelfNotice>((notice, ui) => Text(notice.label)),
        A2uiComponent<LoanSlip>((slip, ui) => Text(slip.readerName)),
        A2uiComponent<BookHold>((hold, ui) => Text(hold.pickupDesk)),
      ],
      library.mapper,
      id: 'names:a2ui/v1',
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    expect(Catalog.fromJson(renamed.document()).components.keys, [
      'ShelfNotice',
      'LoanSlip',
      'BookHold',
    ]);
  });

  for (final strategy in [
    PropertyNamingStrategy.kebabCase,
    PropertyNamingStrategy.lowerDotCase,
  ]) {
    testWidgets('${strategy.name}: its names are no A2UI identifiers, so the '
        'catalog refuses the component; a class with its own @JsonNaming '
        'still works', (tester) async {
      final (library, _) = await startLibraryIn(tester);
      final mapper = ObjectMapper(
        introspector: library.mapper.introspector,
        namingStrategy: strategy,
      );
      final hold = A2uiComponent<BookHold>(
        (hold, ui) => Text('hold at ${hold.pickupDesk}'),
      );
      expect(
        () => A2uiCatalog([hold], mapper, id: 'names:a2ui/v1'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('UAX #31'),
          ),
        ),
      );
      final slip = A2uiComponent<LoanSlip>(
        (slip, ui) => Text('slip ${slip.readerName}'),
      );
      final catalog = A2uiCatalog(
        [slip],
        mapper,
        id: 'names:a2ui/v1',
        basicWidgets: const A2uiMaterialWidgets(),
        replyFormat: const A2uiAgentReplyFormat(),
      );
      expect(Catalog.fromJson(catalog.document()).components.keys, [
        'LoanSlip',
      ]);
    });
  }
}
