// The actions of the application's components: the handler gets the data
// of the very component tapped (an item of a template list too), runs
// only for an action of an app component's @A2uiAction field of its
// context's class (any other goes to the model, and to `outbound` without
// the dispatch token), gets a context that was validated first, and its
// failure is reported, not lost, and shown to the user; the action's
// schema takes no key it does not name, and an action A2UI refuses at the
// tap is INVALID_ACTION on its surface. Each error a surface meets goes to
// `outbound` once.
import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart'
    show A2uiValidationError, ErrorMessage;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'support/library.dart';

/// A basic Button of [catalog] whose action is [action], on the surface
/// `other`.
Map<String, Object?> _button(
  A2uiCatalog catalog,
  Map<String, Object?> action,
) => createSurface(
  catalog.basic.id,
  [
    {'id': 'root', 'component': 'Button', 'child': 'label', 'action': action},
    {'id': 'label', 'component': 'Text', 'text': 'Tap me'},
  ],
  surfaceId: 'other',
);

Map<String, Object?> _edition(String id, String format, {Object? note}) => {
  'id': id,
  'component': 'BookEdition',
  'format': format,
  'onReserve': {
    'event': {
      'name': 'ReserveEdition',
      'context': {'note': ?note},
    },
  },
};

Map<String, Object?> _card(List<Object?> editions) => {
  'id': 'root',
  'component': 'BookCard',
  'title': 'Dune',
  'author': 'Frank Herbert',
  'year': 1965,
  'editions': editions,
};

void main() {
  testWidgets('an item of a template list: the handler gets the data of the '
      'item tapped, not of the last one built', (tester) async {
    final (catalog, reservations) = await startLibraryIn(tester);
    SurfaceModel<ComponentImplementation>? surface;
    final errors = <String>[];
    final processor = processorOf(
      catalog,
      errors: errors,
      created: (created) => surface = created,
    );
    addTearDown(processor.dispose);
    processor.processMessages([
      createSurface(
        catalog.id,
        [
          {
            ..._card(const []),
            'editions': {'componentId': 'edition', 'path': '/editions'},
          },
          {
            ..._edition('edition', '', note: {'@path': 'format'}),
            'format': {'@path': 'format'},
          },
        ],
        dataModel: {
          'editions': [
            {'format': 'Hardcover'},
            {'format': 'Paperback'},
            {'format': 'E-book'},
          ],
        },
      ),
    ]);
    await showSurface(tester, surface!);
    expect(find.text('E-book (Frank Herbert)'), findsOneWidget);

    await tester.tap(find.text('Paperback (Frank Herbert)'));
    await tester.pump();
    await tester.tap(find.text('Hardcover (Frank Herbert)'));
    await tester.pump();
    expect(reservations.log, [
      'Paperback: Paperback of Dune',
      'Hardcover: Hardcover of Dune',
    ]);
    expect(reservations.byTitle, {'Dune': 'Hardcover'});
    expect(errors, isEmpty);
  });

  testWidgets("a basic Button naming an app action's event does not run the "
      "app's handler: the action goes to the model", (tester) async {
    final (catalog, reservations) = await startLibraryIn(tester);
    SurfaceModel<ComponentImplementation>? surface;
    final unhandled = <String>[];
    final processor = processorOf(
      catalog,
      unhandled: unhandled,
      created: (created) => surface = created,
    );
    addTearDown(processor.dispose);
    processor.processMessages([
      createSurface(catalog.basic.id, [
        {
          'id': 'root',
          'component': 'Button',
          'child': 'label',
          'action': {
            'event': {
              'name': 'ReserveEdition',
              'context': {'note': 'spoofed'},
            },
          },
        },
        {'id': 'label', 'component': 'Text', 'text': 'Tap me'},
      ]),
    ]);
    await showSurface(tester, surface!);
    await tester.tap(find.text('Tap me'));
    await tester.pump();
    expect(reservations.log, isEmpty);
    expect(unhandled, ['ReserveEdition {note: spoofed}']);
  });

  testWidgets('the context is validated before the handler: a violation, or '
      'a context that cannot be read as its class, is refused as '
      'VALIDATION_FAILED at the action', (tester) async {
    final (catalog, reservations) = await startLibraryIn(tester);
    SurfaceModel<ComponentImplementation>? surface;
    final errors = <String>[];
    final processor = processorOf(
      catalog,
      errors: errors,
      created: (created) => surface = created,
    );
    addTearDown(processor.dispose);
    processor.processMessages([
      createSurface(
        catalog.id,
        [
          _card(['a1', 'a2']),
          _edition('a1', 'Hardcover', note: {'@path': '/long'}),
          _edition('a2', 'Paperback', note: {'@path': '/short'}),
        ],
        dataModel: {
          'long': 'a note far longer than twenty characters',
          'short': 'fine',
        },
      ),
    ]);
    await showSurface(tester, surface!);
    await tester.tap(find.text('Hardcover (Frank Herbert)'));
    await tester.pump();
    expect(reservations.log, isEmpty);
    expect(errors, [
      'VALIDATION_FAILED /components/a1/onReserve/event/context/note',
    ]);

    // The data the context binds changes after the build: read as the
    // context's class at the tap, it fails.
    processor.processMessages([
      {
        'version': '1.0',
        'updateDataModel': {
          'surfaceId': 'library',
          'path': '/short',
          'value': {'not': 'a string'},
        },
      },
    ]);
    await tester.pump();
    await tester.tap(find.text('Paperback (Frank Herbert)'));
    await tester.pump();
    expect(reservations.log, isEmpty);
    expect(errors, [
      'VALIDATION_FAILED /components/a1/onReserve/event/context/note',
      'VALIDATION_FAILED /components/a2/onReserve/event/context',
    ]);
  });

  testWidgets("a handler's failure is reported (FlutterError), shown to the "
      'user as a failure (its details an error entry, a diagnostic); '
      'nothing goes to the model', (tester) async {
    final (catalog, reservations) = await startLibraryIn(tester);
    final model = MockChatModel()
      ..respondStream([
        block('An edition.', [
          // An edition with no card: the handler's `parent<BookCard>()!`
          // throws.
          createSurface(catalog.id, [
            _edition('root', 'Hardcover', note: 'alone'),
          ]),
        ]),
      ]);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('An edition'));
    await drain(tester, conversation);
    await showSurface(tester, surfacesOf(conversation).single);
    await tester.tap(find.text('Hardcover (null)'));
    await tester.pump();
    await drain(tester, conversation);
    expect(tester.takeException(), isA<TypeError>());
    expect(reservations.log, isEmpty);
    expect(textsOf(conversation, A2uiEntryKind.failure), [
      'The action ReserveEdition failed.',
    ]);
    expect(textsOf(conversation, A2uiEntryKind.error), [
      startsWith('The action ReserveEdition failed: '),
    ]);
    expect(model.prompts, hasLength(1));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiConversationView(conversation, showDiagnostics: false),
      ),
    );
    expect(find.text('The action ReserveEdition failed.'), findsOneWidget);
    expect(
      find.textContaining('The action ReserveEdition failed: '),
      findsNothing,
    );
  });

  testWidgets('in a conversation, a basic Button naming an app action is '
      "the model's next turn, not the app's handler", (tester) async {
    final (catalog, reservations) = await startLibraryIn(tester);
    final model = MockChatModel()
      ..respondStream([
        block('Tap.', [
          createSurface(catalog.basic.id, [
            {
              'id': 'root',
              'component': 'Button',
              'child': 'label',
              'action': {
                'event': {
                  'name': 'ReserveEdition',
                  'context': {'note': 'spoofed'},
                },
              },
            },
            {'id': 'label', 'component': 'Text', 'text': 'Tap me'},
          ]),
        ]),
      ])
      ..respondStream(['Noted.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A button'));
    await drain(tester, conversation);
    await showSurface(tester, surfacesOf(conversation).single);
    await tester.tap(find.text('Tap me'));
    await tester.pump();
    await drain(tester, conversation);
    expect(reservations.log, isEmpty);
    expect(model.prompts, hasLength(2));
    final turn = model.prompts.last.messages.last.text;
    expect(turn, contains('"ReserveEdition"'));
    expect(turn, isNot(contains('springA2ui')));
  });

  testWidgets('processor(outbound:) gets only the actions no handler '
      'handled, without the dispatch token', (tester) async {
    final (catalog, reservations) = await startLibraryIn(tester);
    Future<(List<String>, List<String>)> tap(
      A2uiCatalog catalog,
      String text,
    ) async {
      final outbound = <String>[];
      final unhandled = <String>[];
      final surfaces = <SurfaceModel<ComponentImplementation>>[];
      final processor = catalog.processor(
        outbound: (message) => outbound.add(jsonEncode(message.toJson())),
        unhandled: (action) => unhandled.add(jsonEncode(action.toJson())),
      );
      processor.model.onSurfaceCreated.subscribe(surfaces.add);
      addTearDown(processor.dispose);
      processor.processMessages([
        createSurface(catalog.id, [
          _card(['a1', 'a2']),
          _edition('a1', 'Hardcover', note: 'kept'),
          _edition('a2', 'Paperback', note: 'kept'),
        ]),
        _button(catalog, {
          'event': {
            'name': 'ReserveEdition',
            'context': {'note': 'spoofed'},
          },
        }),
      ]);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              for (final surface in surfaces)
                A2uiSurface(key: ObjectKey(surface), surface: surface),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text(text));
      await tester.pump();
      return (outbound, unhandled);
    }

    final (handled, none) = await tap(catalog, 'Hardcover (Frank Herbert)');
    expect(reservations.log, ['kept: Hardcover of Dune']);
    expect(handled, isEmpty);
    expect(none, isEmpty);

    final (button, buttonUnhandled) = await tap(catalog, 'Tap me');
    expect(reservations.log, hasLength(1));
    expect(button, [
      allOf(contains('"action"'), contains('"note":"spoofed"')),
    ]);
    expect(buttonUnhandled, hasLength(1));

    // Without a handler, the app component's action (dispatched with the
    // token) goes to the agent without it.
    final withoutHandlers = A2uiCatalog(
      catalog.components,
      catalog.mapper,
      id: catalog.id,
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    final (forwarded, unhandled) = await tap(
      withoutHandlers,
      'Paperback (Frank Herbert)',
    );
    expect(forwarded, [
      allOf(
        contains('"name":"ReserveEdition"'),
        contains('"sourceComponentId":"a2"'),
        isNot(contains('springA2uiDispatch')),
        isNot(contains('metadata')),
      ),
    ]);
    expect(unhandled, [isNot(contains('springA2uiDispatch'))]);
    expect(reservations.log, hasLength(1));
  });

  testWidgets('processor(outbound:) gets each error its surfaces meet, once, '
      'as an ErrorMessage: a constraint violation, an A2UI expression '
      'error, a refused action context, INVALID_ACTION, a refused block', (
    tester,
  ) async {
    final (catalog, reservations) = await startLibraryIn(tester);
    String describe(A2uiRendererError error) =>
        '${error.surfaceId} ${error.code} ${error.path}';
    final outbound = <String>[];
    final met = <String>[];
    final surfaces = <SurfaceModel<ComponentImplementation>>[];
    final processor = catalog.processor(
      outbound: (message) => outbound.add(switch (message) {
        ErrorMessage(:final error) => describe(error),
        _ => '${message.runtimeType}',
      }),
    );
    processor.model.onSurfaceCreated.subscribe((surface) {
      surfaces.add(surface);
      surface.onError.subscribe((error) => met.add(describe(error)));
    });
    addTearDown(processor.dispose);
    processor.processMessages([
      createSurface(catalog.id, [
        _card(['a1', 'a2']),
        _edition('a1', 'Hardcover', note: 'a note longer than twenty chars'),
        _edition('a2', 'Paperback', note: 'n'),
      ]),
      createSurface(catalog.id, [
        {
          ..._card(['b1', 'b2']),
          'year': -5,
        },
        _edition('b1', 'Hardcover'),
        _edition('b2', 'Paperback'),
      ], surfaceId: 'bad'),
      createSurface(catalog.basic.id, [
        {
          'id': 'root',
          'component': 'Text',
          'text': {'@call': '@index'},
        },
      ], surfaceId: 'index'),
    ]);
    // Metadata the schema refuses, set past it: A2UI refuses the action
    // when it runs.
    final edition = surfaces.first.componentsModel.get('a2')!;
    edition.properties = {
      ...edition.properties,
      'onReserve': {
        'event': {
          'name': 'ReserveEdition',
          'context': {'note': 'n'},
          'metadata': {'bogus': 1},
        },
      },
    };
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final surface in surfaces)
              A2uiSurface(key: ObjectKey(surface), surface: surface),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Hardcover (Frank Herbert)'));
    await tester.pump();
    await tester.tap(find.text('Paperback (Frank Herbert)'));
    await tester.pump();
    await tester.pump();
    expect(
      () => processor.processMessages([
        {
          'version': '1.0',
          'updateComponents': {
            'surfaceId': 'library',
            'components': [
              {'id': 'a2', 'component': 'BookEdition', 'format': 5},
            ],
          },
        },
      ]),
      throwsA(isA<A2uiValidationError>()),
    );
    await tester.pump();
    expect(reservations.log, isEmpty);
    expect(met, [
      'bad VALIDATION_FAILED /components/root/year',
      'index EXPRESSION_ERROR null',
      'library VALIDATION_FAILED /components/a1/onReserve/event/context/note',
      'library INVALID_ACTION null',
      // The block refused: A2UI sends it to outbound and to its surface.
      'library VALIDATION_FAILED /components/0/format',
    ]);
    expect(outbound, unorderedEquals(met));
  });

  testWidgets("an action's schema takes no key it does not name: metadata "
      'the model writes on the action or on its event is refused', (
    tester,
  ) async {
    final (catalog, _) = await startLibraryIn(tester);
    final edition = catalog.schemaOf(
      catalog.components.firstWhere(
        (component) => catalog.nameOf(component) == 'BookEdition',
      ),
    );
    final action =
        (edition['properties']! as Map)['onReserve'] as Map<String, Object?>;
    expect(action['additionalProperties'], isFalse);
    expect(
      ((action['properties']! as Map)['event'] as Map)['additionalProperties'],
      isFalse,
    );
    final processor = processorOf(catalog);
    addTearDown(processor.dispose);
    for (final (i, onReserve) in <Map<String, Object?>>[
      {
        'event': {
          'name': 'ReserveEdition',
          'metadata': {'bogus': 1},
        },
      },
      {
        'event': {'name': 'ReserveEdition'},
        'metadata': {
          'extensions': {'springA2uiDispatch': '1'},
        },
      },
    ].indexed) {
      expect(
        () => processor.processMessages([
          createSurface(catalog.id, [
            {
              'id': 'root',
              'component': 'BookEdition',
              'format': 'Hardcover',
              'onReserve': onReserve,
            },
          ], surfaceId: 'edition$i'),
        ]),
        throwsA(isA<A2uiValidationError>()),
      );
    }
  });

  testWidgets('an action A2UI refuses at the tap is INVALID_ACTION on its '
      'surface: the handler does not run, nothing is thrown', (tester) async {
    final (catalog, reservations) = await startLibraryIn(tester);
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
        _card(['a1', 'a2']),
        _edition('a1', 'Hardcover', note: 'n'),
        _edition('a2', 'Paperback', note: 'n'),
      ]),
    ]);
    // Metadata the schema refuses, set past it: A2UI refuses the action
    // when it runs.
    final edition = surface!.componentsModel.get('a1')!;
    edition.properties = {
      ...edition.properties,
      'onReserve': {
        'event': {
          'name': 'ReserveEdition',
          'context': {'note': 'n'},
          'metadata': {'bogus': 1},
        },
      },
    };
    await showSurface(tester, surface!);
    await tester.tap(find.text('Hardcover (Frank Herbert)'));
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(reservations.log, isEmpty);
    expect(errors, ['INVALID_ACTION null']);
  });
}
