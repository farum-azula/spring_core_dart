// Data the model wrote that cannot be made into a component's class (a
// binding to "nineteen" for an int, a required value missing) is no
// exception: the component is drawn as an empty placeholder and each
// failure goes to the surface as VALIDATION_FAILED at its property; in a
// conversation the reply stays in the history and the model is asked to
// correct it. A component whose child is still on its way waits for it.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'app/library_app.dart';
import 'spring_gen/app/library_app.spring.dart';
import 'support/library.dart';

List<Map<String, Object?>> _card({
  Object? title = 'Dune',
  Object? year = 1965,
}) => [
  {
    'id': 'root',
    'component': 'BookCard',
    'title': title,
    'author': 'Frank Herbert',
    'year': year,
    'editions': ['a0', 'a1'],
  },
  {'id': 'a0', 'component': 'BookEdition', 'format': 'Hardcover'},
  {'id': 'a1', 'component': 'BookEdition', 'format': 'Paperback'},
];

void main() {
  for (final (name, components, dataModel, path) in [
    (
      'an int bound to "nineteen"',
      _card(year: {'@path': '/year'}),
      {'year': 'nineteen'},
      '/components/root/year',
    ),
    (
      'a required value bound to nothing',
      _card(title: {'@path': '/title'}),
      <String, Object?>{},
      '/components/root/title',
    ),
  ]) {
    testWidgets('$name: no exception, an empty placeholder, '
        'VALIDATION_FAILED at the property', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      SurfaceModel<ComponentImplementation>? surface;
      final errors = <String>[];
      final processor = processorOf(
        catalog,
        errors: errors,
        created: (created) => surface = created,
      );
      addTearDown(processor.dispose);
      processor.processMessages([
        createSurface(catalog.id, components, dataModel: dataModel),
      ]);
      await showSurface(tester, surface!);
      expect(tester.takeException(), isNull);
      expect(find.text('Frank Herbert, 1965'), findsNothing);
      expect(errors, ['VALIDATION_FAILED $path']);
      expect(
        [for (final error in catalog.validate(surface!)) error.path],
        [path],
      );
    });

    testWidgets('$name in a reply: the model is asked to correct it, the '
        'reply stays in the history', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      final model = MockChatModel()
        ..respondStream([
          block('A book.', [
            createSurface(catalog.id, components, dataModel: dataModel),
          ]),
        ])
        ..respondStream(['Corrected.'])
        ..respondStream(['Next.']);
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
      );
      addTearDown(conversation.dispose);
      await tester.runAsync(() => conversation.send('A book'));
      await drain(tester, conversation);
      expect(model.prompts, hasLength(2));
      final turn = model.prompts.last.messages.last.text;
      expect(turn, contains('VALIDATION_FAILED'));
      expect(turn, contains(path));
      expect(textsOf(conversation, A2uiEntryKind.error), [
        startsWith('VALIDATION_FAILED on "library"'),
      ]);

      await tester.runAsync(() => conversation.send('Another'));
      await drain(tester, conversation);
      expect(
        [
          for (final message in model.prompts.last.messages.skip(1))
            message.text.split('\n').first,
        ],
        ['A book', 'A book.', startsWith('{"a2ui"'), 'Corrected.', 'Another'],
      );
    });
  }

  testWidgets('a component whose required child is still on its way waits '
      'for it: no error, then drawn', (tester) async {
    final catalog = A2uiCatalog(
      [
        A2uiComponent<Shelf>(
          (shelf, ui) => Column(
            children: [Text(shelf.label), ui.child(shelf.featured)],
          ),
        ),
        A2uiComponent<BookCard>(
          (card, ui) => Column(
            children: [Text(card.title), ...ui.children(card.editions)],
          ),
        ),
        A2uiComponent<BookEdition>((edition, ui) => Text(edition.format)),
      ],
      ObjectMapper(
        introspector: Introspector(introspections: $application.introspections),
      ),
      id: 'shelf:a2ui/v1',
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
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
          'component': 'Shelf',
          'label': 'Featured',
          'featured': 'card',
        },
      ]),
    ]);
    await showSurface(tester, surface!);
    expect(tester.takeException(), isNull);
    expect(find.text('Featured'), findsNothing);
    expect(catalog.validate(surface!), isEmpty);

    processor.processMessages([
      {
        'version': '1.0',
        'updateComponents': {
          'surfaceId': 'library',
          'components': _card().map((component) {
            return component['id'] == 'root'
                ? {...component, 'id': 'card'}
                : component;
          }).toList(),
        },
      },
    ]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Featured'), findsOneWidget);
    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('Paperback'), findsOneWidget);
    expect(errors, isEmpty);
  });

  testWidgets("ui.child of data that is no child of this component (its "
      "parent's) throws, instead of drawing the parent inside it", (
    tester,
  ) async {
    final failures = <Object>[];
    final catalog = A2uiCatalog(
      [
        A2uiComponent<BookCard>(
          (card, ui) => Column(
            children: [Text(card.title), ...ui.children(card.editions)],
          ),
        ),
        A2uiComponent<BookEdition>((edition, ui) {
          try {
            return ui.child(ui.parent<BookCard>()!);
          } on ArgumentError catch (error) {
            failures.add(error);
            return Text(edition.format);
          }
        }),
      ],
      ObjectMapper(
        introspector: Introspector(introspections: $application.introspections),
      ),
      id: 'own:a2ui/v1',
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    SurfaceModel<ComponentImplementation>? surface;
    final processor = processorOf(
      catalog,
      created: (created) => surface = created,
    );
    addTearDown(processor.dispose);
    processor.processMessages([createSurface(catalog.id, _card())]);
    await showSurface(tester, surface!);
    expect(tester.takeException(), isNull);
    expect(find.text('Hardcover'), findsOneWidget);
    expect(failures, hasLength(2));
    expect(
      '${failures.first}',
      contains("is not the data of one of this component's children"),
    );
  });
}
