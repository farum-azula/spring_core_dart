// A conversation whose model runs on a server: the app's A2uiConversation
// talks to an A2uiAgent (here in the test, as a server's controller would
// call it) and draws the same widgets as a local one; an action no handler
// of the app handles goes to the agent with the surfaces' data model.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'support/library.dart';

Map<String, Object?> _book(String catalogId) => createSurface(
  catalogId,
  [
    {
      'id': 'root',
      'component': 'BookCard',
      'title': 'Dune',
      'author': 'Frank Herbert',
      'year': 1965,
      'editions': ['a1', 'a2'],
    },
    {
      'id': 'a1',
      'component': 'BookEdition',
      'format': 'Hardcover',
      'onReserve': {
        'event': {
          'name': 'ReserveEdition',
          'context': {'note': 'right'},
        },
      },
    },
    {'id': 'a2', 'component': 'BookEdition', 'format': 'Paperback'},
  ],
  sendDataModel: true,
  dataModel: {'shelf': 'B'},
);

void main() {
  testWidgets('a remote conversation draws the agent\'s surface with the '
      'app\'s components, and tells the agent its catalogs', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = MockChatModel()
      ..respondStream([
        block('Here is a book.', [_book(catalog.id)]),
      ]);
    final agent = A2uiAgent(ChatClient.create(model), catalog.schema);
    final sent = <A2uiClientMessage>[];
    final conversation = A2uiConversation.remote((conversationId, message) {
      sent.add(message);
      return agent.reply(conversationId, message);
    }, catalog);
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A book for a rainy day'));
    await drain(tester, conversation);
    expect(kindsOf(conversation), [
      A2uiEntryKind.user,
      A2uiEntryKind.model,
      A2uiEntryKind.surface,
    ]);
    expect(conversation.entries[1].text.trim(), 'Here is a book.');
    await showSurface(tester, surfacesOf(conversation).single);
    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('Hardcover (Frank Herbert)'), findsOneWidget);
    expect(sent.single.text, 'A book for a rainy day');
    expect(
      jsonEncode(sent.single.capabilities),
      allOf(contains(catalog.id), contains(catalog.basic.id)),
    );
  });

  testWidgets('an action no handler of the app handles goes to the agent '
      'with the surfaces\' data model, and the reply is drawn', (
    tester,
  ) async {
    final (withHandlers, reservations) = await startLibraryIn(tester);
    final catalog = A2uiCatalog(
      withHandlers.components,
      withHandlers.mapper,
      id: withHandlers.id,
    );
    final model = MockChatModel()
      ..respondStream([
        block('Here is a book.', [_book(catalog.id)]),
      ])
      ..respondStream(['Reserved: the hardcover.']);
    final agent = A2uiAgent(ChatClient.create(model), catalog.schema);
    final sent = <A2uiClientMessage>[];
    final conversation = A2uiConversation.remote((conversationId, message) {
      sent.add(message);
      return agent.reply(conversationId, message);
    }, catalog);
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A book'));
    await drain(tester, conversation);
    await showSurface(tester, surfacesOf(conversation).single);
    await tester.tap(find.text('Hardcover (Frank Herbert)'));
    await drain(tester, conversation);
    await tester.pump();
    expect(sent, hasLength(2));
    expect(jsonEncode(sent.last.messages), contains('"ReserveEdition"'));
    expect(jsonEncode(sent.last.dataModel), contains('"shelf":"B"'));
    final turn = model.prompts.last.userMessage!.text;
    expect(turn, contains('"ReserveEdition"'));
    expect(turn, contains('"shelf":"B"'));
    expect(conversation.entries.last.text, 'Reserved: the hardcover.');
    expect(reservations.byTitle, isEmpty);
  });

  testWidgets('a remote conversation has no chat client of its own', (
    tester,
  ) async {
    final (catalog, _) = await startLibraryIn(tester);
    final conversation = A2uiConversation.remote(
      (conversationId, message) => const Stream.empty(),
      catalog,
    );
    addTearDown(conversation.dispose);
    expect(() => conversation.chat, throwsStateError);
  });
}
