// A conversation with a model answering in the catalog's components: the
// catalog's prompt in the system text, the reply streamed into its text
// and its surface, an action without a handler sent back as the next
// turn with its context, a reply the renderer cannot take reported; what
// the renderer meets while a reply streams held until its end, a surface
// sent again whole to correct it replacing the old one, the prompt of a
// pruned catalog.
import 'dart:async';
import 'dart:convert';

import 'package:a2ui_core/a2ui_core.dart' show FunctionCall;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_flutter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_flutter_ai/a2ui_basic_widgets.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show ApplicationContextRunner;

import 'spring_gen/app/library_app.spring.dart';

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

Future<A2uiCatalog> _catalog() async {
  A2uiCatalog? catalog;
  await const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterFlutterAiAutoConfiguration)
      .withUserConfiguration(_library)
      .withPropertyValues(['spring.application.name=library'])
      .runAsync((context) async {
        catalog = context.getBean<A2uiCatalog>();
      });
  return catalog!;
}

/// A model whose first streamed reply the test writes chunk by chunk
/// ([chunks]); the later ones are [then]'s.
final class _Typing implements ChatModel {
  _Typing(this.then);

  final MockChatModel then;
  final chunks = StreamController<String>();
  final prompts = <Prompt>[];
  var _first = true;

  @override
  ChatOptions get defaultOptions => const ChatOptions();

  @override
  Future<ChatResponse> call(Prompt prompt) => then.call(prompt);

  @override
  Stream<ChatResponse> stream(Prompt prompt) {
    prompts.add(prompt);
    if (!_first) {
      return then.stream(prompt);
    }
    _first = false;
    return chunks.stream.map(
      (chunk) => ChatResponse([Generation(AssistantMessage.text(chunk))]),
    );
  }
}

/// A reply of [text] and one block of [messages], in A2UI's JSON format.
String _block(String text, List<Map<String, Object?>> messages) =>
    '$text\n<a2ui-json>\n${jsonEncode(messages)}\n</a2ui-json>';

/// The book card [surfaceId] with the editions [formats] of [catalogId],
/// whole in a createSurface.
Map<String, Object?> _card(
  String catalogId,
  List<String> formats, {
  String surfaceId = 'library',
}) => {
  'version': '1.0',
  'createSurface': {
    'surfaceId': surfaceId,
    'catalogId': catalogId,
    'components': [
      {
        'id': 'root',
        'component': 'BookCard',
        'title': 'Dune',
        'author': 'Frank Herbert',
        'year': 1965,
        'editions': [for (var i = 0; i < formats.length; i++) 'a$i'],
      },
      for (final (i, format) in formats.indexed)
        {'id': 'a$i', 'component': 'BookEdition', 'format': format},
    ],
  },
};

List<A2uiEntryKind> _kinds(A2uiConversation conversation) => [
  for (final entry in conversation.entries) entry.kind,
];

String _reply(String catalogId) {
  final messages = [
    {
      'version': '1.0',
      'createSurface': {
        'surfaceId': 'library',
        'catalogId': catalogId,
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
            'onReserve': {
              'event': {
                'name': 'ReserveEdition',
                'context': {'note': 'right'},
              },
            },
          },
          {'id': 'a2', 'component': 'BookEdition', 'format': 'Paperback'},
          {'id': 'a3', 'component': 'BookEdition', 'format': 'E-book'},
        ],
      },
    },
  ];
  return 'Here is a book.\n<a2ui-json>\n${jsonEncode(messages)}\n</a2ui-json>';
}

void main() {
  testWidgets("a turn: the catalog's prompt, the reply's text and surface "
      'as it streams; an unhandled action is the next turn', (tester) async {
    late A2uiCatalog withHandlers;
    await tester.runAsync(() async => withHandlers = await _catalog());
    final catalog = A2uiCatalog(
      withHandlers.components,
      withHandlers.mapper,
      id: withHandlers.id,
      basicWidgets: const A2uiMaterialWidgets(),
      replyFormat: const A2uiAgentReplyFormat(),
    );
    final model = MockChatModel();
    final reply = _reply(catalog.id);
    model
      ..respondStream([
        reply.substring(0, 20),
        reply.substring(20, 200),
        reply.substring(200),
      ])
      ..respondStream(['Reserved: the hardcover.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    await tester.runAsync(
      () => conversation.send('Recommend a book for a rainy evening'),
    );
    expect(
      [for (final e in conversation.entries) e.kind],
      [A2uiEntryKind.user, A2uiEntryKind.model, A2uiEntryKind.surface],
      reason: [for (final e in conversation.entries) e.text].join(' | '),
    );
    expect(conversation.entries[1].text.trim(), 'Here is a book.');
    final system = model.prompts.first.messages.first.text;
    expect(system, contains('BookCard'));
    expect(system, contains(catalog.id));

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiSurface(surface: conversation.entries[2].surface!),
      ),
    );
    await tester.pump();
    expect(find.text('Hardcover (Frank Herbert)'), findsOneWidget);
    await tester.tap(find.text('Hardcover (Frank Herbert)'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(model.prompts, hasLength(2));
    final turn = model.prompts.last.messages.last.text;
    expect(turn, contains('"ReserveEdition"'));
    expect(turn, contains('"note":"right"'));
    expect(
      [for (final e in conversation.entries) e.kind].sublist(3),
      [A2uiEntryKind.sent, A2uiEntryKind.model],
    );
    expect(conversation.entries.last.text, 'Reserved: the hardcover.');
    conversation.dispose();
  });

  testWidgets("the history in a session: a turn's messages appended, a new "
      'conversation on it sending them first', (tester) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final sessions = DefaultSessionService(InMemorySessionRepository());
    await tester.runAsync(
      () => sessions.create(CreateSessionRequest(id: 'library-1')),
    );
    final model = MockChatModel()
      ..respondStream(['Hello.'])
      ..respondStream(['Again.']);
    final chat = ChatClient.builder(model).build();
    final first = A2uiConversation(
      chat,
      catalog,
      sessions: sessions,
      sessionId: 'library-1',
    );
    await tester.runAsync(() => first.send('Hi'));
    final kept = await tester.runAsync(() => sessions.getMessages('library-1'));
    expect([for (final m in kept!) m.text], ['Hi', 'Hello.']);
    first.dispose();

    final second = A2uiConversation(
      chat,
      catalog,
      sessions: sessions,
      sessionId: 'library-1',
    );
    await tester.runAsync(() => second.send('Once more'));
    expect(
      [for (final m in model.prompts.last.messages.skip(1)) m.text],
      ['Hi', 'Hello.', 'Once more'],
    );
    second.dispose();
  });

  testWidgets('a small window: the compact Express format; components '
      'prune the catalog the model is told of', (tester) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final model = MockChatModel()
      ..respondStream(['ok'])
      ..respondStream(['ok']);
    final chat = ChatClient.builder(model).build();
    final small = A2uiConversation(
      chat,
      catalog,
      capabilities: const ModelCapabilities(contextWindow: 8192),
      components: {'BookCard', 'BookEdition', 'Text'},
    );
    await tester.runAsync(() => small.send('x'));
    final compact = model.prompts.last.messages.first.text;
    expect(compact, contains('<a2ui>'));
    expect(compact, isNot(contains('<a2ui-json>')));
    expect(compact, contains('BookCard'));
    expect(compact, isNot(contains('Rating')));
    small.dispose();
    final large = A2uiConversation(chat, catalog);
    await tester.runAsync(() => large.send('x'));
    final full = model.prompts.last.messages.first.text;
    expect(full, contains('<a2ui-json>'));
    expect(full, contains('Rating'));
    large.dispose();
  });

  testWidgets('the view: the texts and the surfaces of the conversation', (
    tester,
  ) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final model = MockChatModel()..respondStream([_reply(catalog.id)]);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiConversationView(conversation),
      ),
    );
    await tester.runAsync(() => conversation.send('Recommend a book'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Recommend a book'), findsOneWidget);
    expect(find.textContaining('Here is a book.'), findsOneWidget);
    expect(find.text('Dune'), findsOneWidget);
    conversation.dispose();
  });

  test("the catalog's document: its id and its components", () async {
    final catalog = await _catalog();
    final document = catalog.document();
    expect(jsonEncode(document), contains(catalog.id));
    expect(
      (document['components']! as Map).keys,
      containsAll(['BookCard', 'BookEdition', 'Rating']),
    );
  });

  // A model's reply is shown as it streams: in JSON a message comes when
  // it is whole, so a card may come before the message of its editions
  // (it waits for them: placeholders); Express sends the card with the
  // editions written so far (one, half its text).
  for (final (name, format, reply, drawn) in [
    (
      'JSON',
      const A2uiAgentReplyFormat(A2uiAgent.defaultFormat),
      _block('A book.', [
        {
          'version': '1.0',
          'createSurface': {
            ...((_card('library:a2ui/v1', ['Hardcover', 'Paperback', 'E-book'])
                    as Map)['createSurface']
                as Map<String, Object?>),
            'components':
                (((_card('library:a2ui/v1', [
                              'Hardcover',
                              'Paperback',
                              'E-book',
                            ]) as Map)['createSurface']
                            as Map)['components']
                        as List)
                    .take(2)
                    .toList(),
          },
        },
        {
          'version': '1.0',
          'updateComponents': {
            'surfaceId': 'library',
            'components': [
              {'id': 'a1', 'component': 'BookEdition', 'format': 'Paperback'},
              {'id': 'a2', 'component': 'BookEdition', 'format': 'E-book'},
            ],
          },
        },
      ]),
      true,
    ),
    (
      'Express',
      const A2uiAgentReplyFormat(
        ExpressFormatFactory(progressiveKeys: {'format'}),
      ),
      'A book.\n<a2ui>\nsurface("library")\n'
          'root = BookCard(title="Dune", author="Frank Herbert", year=1965, '
          'editions=[BookEdition(format="Hardcover"), '
          'BookEdition(format="Paperback"), BookEdition(format="E-book")])\n'
          '</a2ui>\n',
      false,
    ),
  ]) {
    testWidgets('$name: a card streamed before its editions is no error; '
        "the reply's end checks it again, nothing is sent", (tester) async {
      late A2uiCatalog catalog;
      await tester.runAsync(() async => catalog = await _catalog());
      final model = _Typing(MockChatModel()..respondStream(['Not asked.']));
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
        format: format,
      );
      addTearDown(conversation.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: A2uiConversationView(conversation),
        ),
      );
      final cut = drawn
          ? reply.indexOf('{"version":"1.0","updateComponents"')
          : reply.indexOf('Hardcover') + 3;
      unawaited(conversation.send('Recommend a book'));
      await tester.pump();
      model.chunks.add(reply.substring(0, cut));
      await tester.pump();
      await tester.pump();
      expect(_kinds(conversation), [
        A2uiEntryKind.user,
        A2uiEntryKind.model,
        A2uiEntryKind.surface,
      ]);
      // A card waiting for editions is drawn unchecked; one with a single
      // edition breaks @Length(min: 2), so it is not, but is not reported.
      expect(
        find.text('Dune'),
        drawn ? findsOneWidget : findsNothing,
      );

      model.chunks.add(reply.substring(cut));
      await model.chunks.close();
      await tester.pump();
      await tester.pump();
      expect(find.text('Dune'), findsOneWidget);
      expect(find.text('E-book (Frank Herbert)'), findsOneWidget);
      expect(_kinds(conversation), [
        A2uiEntryKind.user,
        A2uiEntryKind.model,
        A2uiEntryKind.surface,
      ]);
      expect(model.prompts, hasLength(1));
    });
  }

  testWidgets('an error met while the reply streams waits for its end: one '
      'the rest of the reply corrects is neither shown nor sent', (
    tester,
  ) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final model = _Typing(MockChatModel()..respondStream(['Not asked.']));
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiConversationView(conversation),
      ),
    );
    unawaited(conversation.send('Recommend a book'));
    await tester.pump();
    // One edition: the card breaks @Length(min: 2) and is not
    // drawn, but nothing is reported yet.
    model.chunks.add(
      _block('A book.', [
        _card(catalog.id, ['Hardcover']),
      ]),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Dune'), findsNothing);
    expect(_kinds(conversation), isNot(contains(A2uiEntryKind.error)));

    model.chunks.add(
      _block('', [
        {
          'version': '1.0',
          'updateComponents': {
            'surfaceId': 'library',
            'components': [
              (((_card(catalog.id, ['Hardcover', 'Paperback', 'E-book'])
                              as Map)['createSurface']
                          as Map)['components']
                      as List)
                  .first,
              {'id': 'a1', 'component': 'BookEdition', 'format': 'Paperback'},
              {'id': 'a2', 'component': 'BookEdition', 'format': 'E-book'},
            ],
          },
        },
      ]),
    );
    await model.chunks.close();
    await tester.pump();
    await tester.pump();
    expect(find.text('Dune'), findsOneWidget);
    expect(find.text('E-book (Frank Herbert)'), findsOneWidget);
    expect(_kinds(conversation), isNot(contains(A2uiEntryKind.error)));
    expect(_kinds(conversation), isNot(contains(A2uiEntryKind.sent)));
    expect(model.prompts, hasLength(1));
  });

  testWidgets("a card that stays invalid is reported at the reply's end and "
      'sent to the model once', (tester) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final model = MockChatModel()
      ..respondStream([
        _block('A book.', [
          _card(catalog.id, ['Hardcover']),
        ]),
      ])
      ..respondStream(['Sorry.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Recommend a book'));
    while (conversation.busy) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
    }
    expect(model.prompts, hasLength(2));
    final turn = model.prompts.last.messages.last.text;
    expect(turn, contains('VALIDATION_FAILED'));
    expect(turn, contains('/components/root/editions'));
    expect(_kinds(conversation), [
      A2uiEntryKind.user,
      A2uiEntryKind.model,
      A2uiEntryKind.surface,
      A2uiEntryKind.error,
      A2uiEntryKind.sent,
      A2uiEntryKind.model,
    ]);
  });

  for (final (how, correction) in [
    (
      'sent again whole replaces the surface',
      (String catalogId) => _block('Corrected.', [
        _card(catalogId, ['Hardcover', 'Paperback', 'E-book']),
      ]),
    ),
    (
      'as updateComponents updates it',
      (String catalogId) => _block('Corrected.', [
        {
          'version': '1.0',
          'updateComponents': {
            'surfaceId': 'library',
            'components':
                ((_card(catalogId, ['Hardcover', 'Paperback', 'E-book'])
                            as Map)['createSurface']
                        as Map)['components']
                    as List,
          },
        },
      ]),
    ),
  ]) {
    testWidgets('a correction of an error $how: no error of it', (
      tester,
    ) async {
      late A2uiCatalog catalog;
      await tester.runAsync(() async => catalog = await _catalog());
      final model = MockChatModel()
        ..respondStream([
          _block('A book.', [
            _card(catalog.id, ['Hardcover']),
          ]),
        ])
        ..respondStream([correction(catalog.id)])
        ..respondStream(['Not asked.']);
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
      );
      addTearDown(conversation.dispose);
      await tester.runAsync(() => conversation.send('Recommend a book'));
      while (conversation.busy) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
      }
      expect(model.prompts, hasLength(2));
      expect(
        [
          for (final entry in conversation.entries)
            if (entry.kind == A2uiEntryKind.error) entry.text,
        ],
        [contains('VALIDATION_FAILED')],
      );
      final surfaces = [
        for (final entry in conversation.entries) ?entry.surface,
      ];
      expect(surfaces, hasLength(1));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: A2uiSurface(surface: surfaces.single),
        ),
      );
      await tester.pump();
      expect(find.text('E-book (Frank Herbert)'), findsOneWidget);
    });
  }

  testWidgets('the pruned prompt: none of the basic catalog when none of its '
      'components is kept, else only the guidance and examples of those '
      'kept', (tester) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final model = MockChatModel()..respondStream(['ok']);
    final chat = ChatClient.builder(model).build();
    Future<String> prompt(Set<String>? components, {bool small = true}) async {
      final conversation = A2uiConversation(
        chat,
        catalog,
        components: components,
        capabilities: small
            ? const ModelCapabilities(contextWindow: 8192)
            : null,
      );
      await tester.runAsync(() => conversation.send('x'));
      conversation.dispose();
      return model.prompts.last.messages.first.text;
    }

    for (final small in [true, false]) {
      final own = await prompt({
        'BookCard',
        'BookEdition',
        'Rating',
      }, small: small);
      expect(own, contains('BookCard'));
      expect(own, isNot(contains(catalog.basic.id)));
      expect(own, isNot(contains('formatString')));
      expect(own, isNot(contains('Row and Column')));
      expect(own, isNot(contains('Dynamic text form')));
    }

    final form = await prompt({
      'BookCard',
      'BookEdition',
      'Column',
      'TextField',
    });
    expect(form, contains(catalog.basic.id));
    expect(form, contains('TextField'));
    // The basic catalog's first example is a Column of TextFields, its
    // second a Card of a List of Images; its layout line names Row.
    expect(form, contains('Dynamic text form'));
    expect(form, isNot(contains('Dynamic list with templates')));
    expect(form, isNot(contains('Row and Column')));
    expect(form, contains('Strict Hierarchy'));

    // The whole basic catalog but its media (no media origin allowed):
    // its example of a List of Images goes with them.
    final whole = await prompt(null);
    expect(whole, contains('Row and Column'));
    expect(whole, isNot(contains('Dynamic list with templates')));
  });

  testWidgets("a surface's call of the agent's function is a turn, shown as "
      'words, not as a class name (minified in a release web build)', (
    tester,
  ) async {
    late A2uiCatalog catalog;
    await tester.runAsync(() async => catalog = await _catalog());
    final model = MockChatModel()
      ..respondStream([_reply(catalog.id)])
      ..respondStream(['Twelve euros.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A book'));
    final surface = conversation.entries[2].surface!;
    await tester.runAsync(() async {
      unawaited(
        conversation.processor
            .callAgentFunction(
              surface.id,
              FunctionCall(call: 'lookupPrice', args: const {}),
            )
            .then<Object?>((value) => value, onError: (Object _) => null),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    final sent = [
      for (final entry in conversation.entries)
        if (entry.kind == A2uiEntryKind.sent) entry.text,
    ];
    expect(sent, ['function lookupPrice']);
  });
}
