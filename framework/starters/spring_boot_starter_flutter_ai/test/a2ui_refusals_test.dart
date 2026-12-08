// A block of the reply the A2UI state refuses (a value of the wrong type,
// an unknown component, an unknown property) is reported at the reply's
// end and sent to the model, also when an earlier block of the same reply
// made its surface: such a refusal is no constraint the surface can be
// checked for again. A refusal of a surface the same reply then deletes is
// dropped with it.
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'support/library.dart';

final _refused = <(String, Map<String, Object?>, String)>[
  (
    'a value of the wrong type',
    {'id': 'a1', 'component': 'BookEdition', 'format': 5},
    "does not match the 'BookEdition' schema",
  ),
  (
    'an unknown component',
    {'id': 'a1', 'component': 'BookEditon', 'format': 'Paperback'},
    "declares no component named 'BookEditon'",
  ),
  (
    'an unknown property',
    {
      'id': 'a1',
      'component': 'BookEdition',
      'format': 'Paperback',
      'colour': 'red',
    },
    "unknown property 'colour'",
  ),
];

void main() {
  for (final (name, component, message) in _refused) {
    testWidgets('$name in a block after the one that made the surface: '
        'reported and sent to the model', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      final model = MockChatModel()
        ..respondStream([
          block('A book.', [
            createSurface(catalog.id, [
              {
                'id': 'root',
                'component': 'BookCard',
                'title': 'Dune',
                'author': 'Frank Herbert',
                'year': 1965,
                'editions': ['a0', 'a1'],
              },
              {'id': 'a0', 'component': 'BookEdition', 'format': 'Hardcover'},
              {'id': 'a1', 'component': 'BookEdition', 'format': 'Paperback'},
            ]),
          ]),
          block('', [
            {
              'version': '1.0',
              'updateComponents': {
                'surfaceId': 'library',
                'components': [component],
              },
            },
          ]),
        ])
        ..respondStream(['Corrected.']);
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
      );
      addTearDown(conversation.dispose);
      await tester.runAsync(() => conversation.send('A book'));
      await drain(tester, conversation);
      expect(textsOf(conversation, A2uiEntryKind.error), [
        allOf(startsWith('VALIDATION_FAILED on "library"'), contains(message)),
      ]);
      expect(model.prompts, hasLength(2));
      expect(model.prompts.last.messages.last.text, contains(message));
      expect(conversation.entries.last.text, 'Corrected.');
    });
  }

  testWidgets('a refusal of a surface a later block of the same reply '
      'deletes is neither shown nor sent', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = MockChatModel()
      ..respondStream([
        block('A book.', [_book(catalog.id)]),
        block('', [_update(_refused.first.$2)]),
        block('', [_delete]),
      ])
      ..respondStream(['Not asked.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A book'));
    await drain(tester, conversation);
    expect(surfacesOf(conversation), isEmpty);
    expect(kindsOf(conversation), isNot(contains(A2uiEntryKind.error)));
    expect(kindsOf(conversation), isNot(contains(A2uiEntryKind.sent)));
    expect(model.prompts, hasLength(1));
  });

  testWidgets('a refusal of a surface the reply then deletes and makes again '
      'is dropped; one of the surface made again is sent', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final (_, before, dropped) = _refused.first;
    final (_, after, sent) = _refused.last;
    final model = MockChatModel()
      ..respondStream([
        block('A book.', [_book(catalog.id)]),
        block('', [_update(before)]),
        block('', [_delete, _book(catalog.id)]),
        block('', [_update(after)]),
      ])
      ..respondStream(['Corrected.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A book'));
    await drain(tester, conversation);
    expect(textsOf(conversation, A2uiEntryKind.error), [contains(sent)]);
    expect(model.prompts, hasLength(2));
    expect(model.prompts.last.messages.last.text, isNot(contains(dropped)));
  });
}

/// An updateComponents of the surface `library` with [component].
Map<String, Object?> _update(Map<String, Object?> component) => {
  'version': '1.0',
  'updateComponents': {
    'surfaceId': 'library',
    'components': [component],
  },
};

/// The deleteSurface of the surface `library`.
const _delete = {
  'version': '1.0',
  'deleteSurface': {'surfaceId': 'library'},
};

/// The book card of [catalogId], whole in a createSurface.
Map<String, Object?> _book(String catalogId) => createSurface(catalogId, [
  {
    'id': 'root',
    'component': 'BookCard',
    'title': 'Dune',
    'author': 'Frank Herbert',
    'year': 1965,
    'editions': ['a0', 'a1'],
  },
  {'id': 'a0', 'component': 'BookEdition', 'format': 'Hardcover'},
  {'id': 'a1', 'component': 'BookEdition', 'format': 'Paperback'},
]);
