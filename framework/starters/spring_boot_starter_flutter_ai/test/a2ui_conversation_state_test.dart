// What a conversation keeps: the errors already reported are each
// surface's own (another conversation, or a surface made again under the
// same id, reports its own); a request is cancelled with `cancel()` and on
// `dispose()`, both keeping the text so far in the session; the history in
// memory and in the session hold the same turns, the user's message and
// the reply appended together (none for an empty reply, neither when the
// session failed to save them), the session is read again after a failed
// read, the surfaces' data goes with the latest user message only; a
// failed request is shown to the user. A reply cut off (cancelled, or its
// request failed) shows and sends nothing it met, also from a component
// of it first built later, nor A2UI's own errors, until a complete reply
// names its surface again; an error the user caused, on any surface,
// meanwhile or later, is still sent. The model's text stays in one entry
// when an error is shown while it streams.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

import 'support/library.dart';

/// A model that answers the first prompts with [replies], whole; the
/// next reply the test writes ([chunks]), and knows whether its listener
/// cancelled; the replies after it are [then]'s.
final class _Writing implements ChatModel {
  _Writing({this.replies = const [], this.then});

  final List<String> replies;
  final MockChatModel? then;
  StreamController<String> chunks = StreamController<String>();
  var cancelled = false;
  final prompts = <Prompt>[];

  @override
  ChatOptions get defaultOptions => const ChatOptions();

  @override
  Future<ChatResponse> call(Prompt prompt) => throw UnimplementedError();

  @override
  Stream<ChatResponse> stream(Prompt prompt) {
    prompts.add(prompt);
    final index = prompts.length - 1;
    if (index < replies.length) {
      return Stream.value(
        ChatResponse([Generation(AssistantMessage.text(replies[index]))]),
      );
    }
    if (then case final then? when index > replies.length) {
      return then.stream(prompt);
    }
    chunks.onCancel = () => cancelled = true;
    return chunks.stream.map(
      (chunk) => ChatResponse([Generation(AssistantMessage.text(chunk))]),
    );
  }
}

/// A session service that fails: its first read of the messages with
/// [failFirstRead], any append of a message of the texts [refused]; with
/// [elsewhere], another writer appends that message to the log just
/// before the first append of events.
final class _Unreliable extends SessionService {
  _Unreliable(
    this._sessions, {
    this.failFirstRead = false,
    this.refused = const {},
    this.elsewhere,
  });

  final DefaultSessionService _sessions;
  final bool failFirstRead;
  final Set<String> refused;
  final String? elsewhere;
  var reads = 0;
  var appends = 0;

  @override
  Future<List<Message>> getActiveMessages(String sessionId) {
    if (reads++ == 0 && failFirstRead) {
      return Future.error(StateError('The session store is offline'));
    }
    return _sessions.getActiveMessages(sessionId);
  }

  bool _refuses(List<SessionEvent> events) =>
      events.any((event) => refused.contains(event.message.text));

  @override
  Future<Session> create(CreateSessionRequest request) =>
      _sessions.create(request);

  @override
  Future<Session?> findById(String sessionId) => _sessions.findById(sessionId);

  @override
  Future<List<Session>> findByMetadata(String name, String value) =>
      _sessions.findByMetadata(name, value);

  @override
  Future<void> delete(String sessionId) => _sessions.delete(sessionId);

  @override
  Future<int> deleteExpiredSessions(DateTime before) =>
      _sessions.deleteExpiredSessions(before);

  @override
  Future<void> appendEvent(SessionEvent event) {
    appends++;
    if (_refuses([event])) {
      return Future.error(StateError('The session store is offline'));
    }
    return _sessions.appendEvent(event);
  }

  @override
  Future<bool> appendEvents(
    String sessionId,
    List<SessionEvent> events,
    int expectedVersion,
  ) async {
    if (appends++ == 0 && elsewhere != null) {
      await _sessions.appendMessage(sessionId, UserMessage(elsewhere!));
    }
    if (_refuses(events)) {
      throw StateError('The session store is offline');
    }
    return _sessions.appendEvents(sessionId, events, expectedVersion);
  }

  @override
  Future<int> getEventVersion(String sessionId) =>
      _sessions.getEventVersion(sessionId);

  @override
  Future<List<SessionEvent>> getEvents(
    String sessionId, [
    EventFilter? filter,
  ]) => _sessions.getEvents(sessionId, filter);

  @override
  Future<CompactionResult> compact(
    String sessionId,
    CompactionTrigger trigger,
    CompactionStrategy strategy,
  ) => _sessions.compact(sessionId, trigger, strategy);
}

Map<String, Object?> _rating(String catalogId) => createSurface(
  catalogId,
  [
    {
      'id': 'root',
      'component': 'Rating',
      'stars': {'@path': '/stars'},
    },
  ],
  surfaceId: 'rate',
  dataModel: {'stars': 5},
  sendDataModel: true,
);

/// A surface of the basic catalog [basicId] whose text is an A2UI
/// expression that fails: a regular expression that does not compile. A2UI
/// sends its surface EXPRESSION_ERROR each time it resolves it.
Map<String, Object?> _indexText(String basicId) => createSurface(
  basicId,
  [
    {
      'id': 'root',
      'component': 'Text',
      'text': {
        '@call': 'regex',
        'args': {'value': 'a', 'pattern': '('},
      },
    },
  ],
  surfaceId: 'index',
);

/// Cuts off the reply [model] is writing: `cancel()`, or its request
/// failing.
Future<void> _cutOff(
  WidgetTester tester,
  A2uiConversation conversation,
  _Writing model,
  String how,
) async {
  if (how == 'cancel()') {
    conversation.cancel();
    return;
  }
  await tester.runAsync(() async {
    model.chunks.addError(StateError('Connection reset'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
}

/// A client of [model] without the tool loop it adds by default (an
/// `async*` loop that passes a cancel on only at the model's next chunk),
/// so a cancel reaches the model at once.
ChatClient _withoutToolLoop(ChatModel model) =>
    ChatClient.builder(model)
        .defaultAdvisors(
          const [],
          params: {AdvisorParams.toolCallingAdvisorAutoRegister: false},
        )
        .build();

/// Sends a turn to [conversation] whose reply [model] has begun with
/// [text]; the turn, still running.
Future<(Future<void>,)> _writing(
  WidgetTester tester,
  A2uiConversation conversation,
  _Writing model,
  String text,
) async {
  late Future<void> turn;
  await tester.runAsync(() async {
    turn = conversation.send(
      model.prompts.isEmpty ? 'Tell me about Dune' : 'Tell me more',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    model.chunks.add(text);
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  return (turn,);
}

void main() {
  testWidgets('a refused binding is reported in a second conversation on a '
      'surface of the same id, and again on a surface made anew', (
    tester,
  ) async {
    final (catalog, _) = await startLibraryIn(tester);
    Future<(MockChatModel, A2uiConversation)> rate(
      List<List<String>> replies,
    ) async {
      final model = MockChatModel();
      for (final reply in replies) {
        model.respondStream(reply);
      }
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
      );
      addTearDown(conversation.dispose);
      await tester.runAsync(() => conversation.send('Rate it'));
      await drain(tester, conversation);
      return (model, conversation);
    }

    Future<void> tapSixth(A2uiConversation conversation) async {
      await showSurface(tester, surfacesOf(conversation).last);
      await tester.tap(find.text('5 stars'));
      await tester.pump();
      await drain(tester, conversation);
    }

    final (first, one) = await rate([
      [
        block('Rate.', [_rating(catalog.id)]),
      ],
      ['Five is the most.'],
    ]);
    await tapSixth(one);
    expect(first.prompts, hasLength(2));

    final (second, two) = await rate([
      [
        block('Rate.', [_rating(catalog.id)]),
      ],
      [
        block('Again.', [
          {
            'version': '1.0',
            'deleteSurface': {'surfaceId': 'rate'},
          },
          _rating(catalog.id),
        ]),
      ],
      ['Five is the most.'],
    ]);
    await tapSixth(two);
    expect(second.prompts, hasLength(2));
    expect(textsOf(two, A2uiEntryKind.error), [
      'VALIDATION_FAILED on "rate": stars must be less than or equal to 5',
    ]);
    await tapSixth(two);
    expect(second.prompts, hasLength(3));
    expect(textsOf(two, A2uiEntryKind.error), hasLength(2));
  });

  testWidgets("every refused tap is reported and sent: the user's own "
      'actions do not use up the error turns', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = MockChatModel()
      ..respondStream([
        block('Rate.', [_rating(catalog.id)]),
      ]);
    for (var i = 0; i < 5; i++) {
      model.respondStream(['Five is the most.']);
    }
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Rate it'));
    await drain(tester, conversation);
    for (var tap = 1; tap <= 5; tap++) {
      await showSurface(tester, surfacesOf(conversation).last);
      await tester.tap(find.text('5 stars'));
      await tester.pump();
      await drain(tester, conversation);
      expect(model.prompts, hasLength(1 + tap), reason: 'tap $tap');
      expect(
        textsOf(conversation, A2uiEntryKind.error),
        hasLength(tap),
        reason: 'tap $tap',
      );
    }
  });

  testWidgets('cancel() stops the request in flight: the text so far stays, '
      'the next turn runs', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = _Writing();
    final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
    addTearDown(conversation.dispose);
    final (turn,) = await _writing(
      tester,
      conversation,
      model,
      'Dune is a novel',
    );
    conversation.cancel();
    await tester.runAsync(() => turn);
    expect(model.cancelled, isTrue);
    expect(conversation.busy, isFalse);
    expect(textsOf(conversation, A2uiEntryKind.model), ['Dune is a novel']);
    expect(kindsOf(conversation), [A2uiEntryKind.user, A2uiEntryKind.model]);

    model
      ..chunks = StreamController<String>()
      ..cancelled = false;
    final (next,) = await _writing(tester, conversation, model, 'Emma too.');
    await model.chunks.close();
    await tester.runAsync(() => next);
    expect(conversation.busy, isFalse);
    expect(conversation.entries.last.text, 'Emma too.');
    expect(
      [for (final m in model.prompts.last.messages.skip(1)) m.text],
      ['Tell me about Dune', 'Dune is a novel', 'Tell me more'],
    );
  });

  testWidgets('dispose() cancels the request in flight, and may be called '
      'twice', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = _Writing();
    final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
    final (turn,) = await _writing(tester, conversation, model, 'Dune');
    conversation.dispose();
    await tester.runAsync(() => turn);
    expect(model.cancelled, isTrue);
    conversation.dispose();
  });

  testWidgets("with the client's tool loop, the turn ends at once too; the "
      "loop passes the cancel on at the model's next chunk", (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = _Writing();
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    final (turn,) = await _writing(tester, conversation, model, 'Dune');
    conversation.cancel();
    await tester.runAsync(() => turn.timeout(const Duration(seconds: 1)));
    expect(conversation.busy, isFalse);
    await tester.runAsync(() async {
      model.chunks.add(' is a novel.');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    expect(model.cancelled, isTrue);
    expect(textsOf(conversation, A2uiEntryKind.model), ['Dune']);
  });

  testWidgets('an empty reply leaves the user message out of the memory and '
      'out of the session alike', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final sessions = DefaultSessionService(InMemorySessionRepository());
    await tester.runAsync(
      () => sessions.create(CreateSessionRequest(id: 'library-1')),
    );
    final model = MockChatModel()
      ..respondStream([''])
      ..respondStream(['Hello.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
      sessions: sessions,
      sessionId: 'library-1',
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Hi'));
    await drain(tester, conversation);
    expect(textsOf(conversation, A2uiEntryKind.failure), [
      'The model gave no reply.',
    ]);
    final kept = await tester.runAsync(() => sessions.getMessages('library-1'));
    expect(kept, isEmpty);

    await tester.runAsync(() => conversation.send('Hi again'));
    await drain(tester, conversation);
    expect(
      [for (final m in model.prompts.last.messages.skip(1)) m.text],
      ['Hi again'],
    );
    final both = await tester.runAsync(() => sessions.getMessages('library-1'));
    expect([for (final m in both!) m.text], ['Hi again', 'Hello.']);
  });

  testWidgets('a session read that failed is read again on the next turn', (
    tester,
  ) async {
    final (catalog, _) = await startLibraryIn(tester);
    final store = DefaultSessionService(InMemorySessionRepository());
    final sessions = _Unreliable(store, failFirstRead: true);
    await tester.runAsync(() async {
      await store.create(CreateSessionRequest(id: 'library-1'));
      await store.appendMessage('library-1', UserMessage('Earlier'));
      await store.appendMessage(
        'library-1',
        AssistantMessage.text('Earlier answer.'),
      );
    });
    final model = MockChatModel()..respondStream(['Hello.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
      sessions: sessions,
      sessionId: 'library-1',
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Hi'));
    await drain(tester, conversation);
    expect(textsOf(conversation, A2uiEntryKind.failure), [
      contains('The session store is offline'),
    ]);
    expect(model.prompts, isEmpty);

    await tester.runAsync(() => conversation.send('Hi again'));
    await drain(tester, conversation);
    expect(sessions.reads, 2);
    expect(
      [for (final m in model.prompts.single.messages.skip(1)) m.text],
      ['Earlier', 'Earlier answer.', 'Hi again'],
    );
  });

  testWidgets("the surfaces' data goes with the latest user message only, "
      'not into the history', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final sessions = DefaultSessionService(InMemorySessionRepository());
    await tester.runAsync(
      () => sessions.create(CreateSessionRequest(id: 'library-1')),
    );
    final model = MockChatModel()
      ..respondStream([
        block('Rate.', [_rating(catalog.id)]),
      ])
      ..respondStream(['Thanks.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
      sessions: sessions,
      sessionId: 'library-1',
    );
    addTearDown(conversation.dispose);
    for (final text in ['Rate it', 'Second', 'Third']) {
      await tester.runAsync(() => conversation.send(text));
      await drain(tester, conversation);
    }
    final users = [
      for (final message in model.prompts.last.messages)
        if (message is UserMessage) message.text,
    ];
    expect(users.sublist(0, 2), ['Rate it', 'Second']);
    expect(users.last, startsWith('Third\n\n'));
    expect(users.last, contains('a2uiRendererDataModel'));
    final kept = await tester.runAsync(() => sessions.getMessages('library-1'));
    expect(
      [for (final m in kept!) m.text],
      everyElement(isNot(contains('a2uiRendererDataModel'))),
    );
  });

  testWidgets('a failed request is shown to the user, also with the '
      'diagnostics off', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = MockChatModel()
      ..respondBy((prompt) => throw StateError('Connection refused'));
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Hi'));
    await drain(tester, conversation);
    expect(textsOf(conversation, A2uiEntryKind.failure), [
      allOf(startsWith('The request failed: '), contains('Connection refused')),
    ]);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: A2uiConversationView(conversation, showDiagnostics: false),
      ),
    );
    expect(find.textContaining('Connection refused'), findsOneWidget);
  });

  testWidgets('cancel() keeps an error the user caused on another surface '
      'while the reply streamed: it is sent once the turn ends', (
    tester,
  ) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = _Writing(
      replies: [
        block('Rate.', [_rating(catalog.id)]),
      ],
      then: MockChatModel()..respondStream(['Five is the most.']),
    );
    final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Rate it'));
    await drain(tester, conversation);
    await showSurface(tester, surfacesOf(conversation).single);
    final (turn,) = await _writing(tester, conversation, model, 'Dune is');
    await tester.tap(find.text('5 stars'));
    await tester.pump();
    expect(textsOf(conversation, A2uiEntryKind.error), [
      'VALIDATION_FAILED on "rate": stars must be less than or equal to 5',
    ]);
    conversation.cancel();
    await tester.runAsync(() => turn);
    await drain(tester, conversation);
    expect(model.prompts, hasLength(3));
    expect(
      model.prompts.last.messages.last.text,
      allOf(contains('VALIDATION_FAILED'), contains('/components/root/stars')),
    );
    expect(conversation.entries.last.text, 'Five is the most.');
  });

  testWidgets('cancel() keeps an action A2UI refused as the user tapped '
      'another surface while the reply streamed: INVALID_ACTION is sent once '
      'the turn ends', (tester) async {
    final (catalog, reservations) = await startLibraryIn(tester);
    final model = _Writing(
      replies: [
        block('A book.', [
          createSurface(catalog.id, [
            {
              'id': 'root',
              'component': 'BookCard',
              'title': 'Dune',
              'author': 'Frank Herbert',
              'year': 1965,
              'editions': ['a1', 'a2'],
            },
            {'id': 'a1', 'component': 'BookEdition', 'format': 'Hardcover'},
            {'id': 'a2', 'component': 'BookEdition', 'format': 'Paperback'},
          ]),
        ]),
      ],
      then: MockChatModel()..respondStream(['Sorry.']),
    );
    final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('A book'));
    await drain(tester, conversation);
    final surface = surfacesOf(conversation).single;
    // Metadata the schema refuses, set past it: A2UI refuses the action
    // when it runs.
    final edition = surface.componentsModel.get('a1')!;
    edition.properties = {
      ...edition.properties,
      'onReserve': {
        'event': {
          'name': 'ReserveEdition',
          'metadata': {'bogus': 1},
        },
      },
    };
    await showSurface(tester, surface);
    final (turn,) = await _writing(tester, conversation, model, 'Dune is');
    await tester.tap(find.text('Hardcover (Frank Herbert)'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    expect(textsOf(conversation, A2uiEntryKind.error), [
      startsWith('INVALID_ACTION on "library"'),
    ]);
    conversation.cancel();
    await tester.runAsync(() => turn);
    await drain(tester, conversation);
    expect(reservations.log, isEmpty);
    expect(model.prompts, hasLength(3));
    expect(model.prompts.last.messages.last.text, contains('INVALID_ACTION'));
    expect(conversation.entries.last.text, 'Sorry.');
  });

  for (final how in ['cancel()', 'a failed request']) {
    testWidgets('after $how, a component of the reply first built later '
        '(off screen until then) reports nothing and sends nothing', (
      tester,
    ) async {
      final (catalog, _) = await startLibraryIn(tester);
      final model = _Writing(
        then: MockChatModel()..respondStream(['Not asked.']),
      );
      final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
      addTearDown(conversation.dispose);
      final (turn,) = await _writing(
        tester,
        conversation,
        model,
        block('A book.', [
          createSurface(catalog.id, [
            {
              'id': 'root',
              'component': 'BookCard',
              'title': 'Dune',
              'author': 'Frank Herbert',
              'year': -5,
              'editions': ['a1', 'a2'],
            },
            {'id': 'a1', 'component': 'BookEdition', 'format': 'Hardcover'},
            {'id': 'a2', 'component': 'BookEdition', 'format': 'Paperback'},
          ]),
        ]),
      );
      if (how == 'cancel()') {
        conversation.cancel();
      } else {
        await tester.runAsync(() async {
          model.chunks.addError(StateError('Connection reset'));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
      }
      await tester.runAsync(() => turn);
      await showSurface(tester, surfacesOf(conversation).single);
      await drain(tester, conversation);
      expect(find.text('Dune'), findsNothing);
      expect(kindsOf(conversation), [
        A2uiEntryKind.user,
        A2uiEntryKind.model,
        A2uiEntryKind.surface,
        if (how != 'cancel()') A2uiEntryKind.failure,
      ]);
      expect(model.prompts, hasLength(1));
    });
  }

  for (final how in ['cancel()', 'a failed request']) {
    for (final drawn in ['while it streamed', 'never', 'after it']) {
      testWidgets("after $how, A2UI's own error on the reply's surface, drawn "
          '$drawn, is neither shown nor sent', (tester) async {
        final (catalog, _) = await startLibraryIn(tester);
        final model = _Writing(
          then: MockChatModel()..respondStream(['Not asked.']),
        );
        final conversation = A2uiConversation(
          _withoutToolLoop(model),
          catalog,
        );
        addTearDown(conversation.dispose);
        final (turn,) = await _writing(
          tester,
          conversation,
          model,
          block('Here.', [_indexText(catalog.basic.id)]),
        );
        if (drawn == 'while it streamed') {
          await showSurface(tester, surfacesOf(conversation).single);
        }
        await _cutOff(tester, conversation, model, how);
        await tester.runAsync(() => turn);
        await drain(tester, conversation);
        if (drawn == 'after it') {
          await showSurface(tester, surfacesOf(conversation).single);
          await drain(tester, conversation);
        }
        expect(kindsOf(conversation), [
          A2uiEntryKind.user,
          A2uiEntryKind.model,
          A2uiEntryKind.surface,
          if (how != 'cancel()') A2uiEntryKind.failure,
        ]);
        expect(model.prompts, hasLength(1));
      });
    }
  }

  for (final drawn in [true, false]) {
    testWidgets("a complete reply: A2UI's own error on its surface "
        '(${drawn ? 'drawn' : 'not drawn'}) is shown and sent in exactly '
        'one error turn', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      final model = _Writing(
        then: MockChatModel()
          ..respondStream(['Corrected.'])
          ..respondStream(['Again.']),
      );
      final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
      addTearDown(conversation.dispose);
      final (turn,) = await _writing(
        tester,
        conversation,
        model,
        block('Here.', [_indexText(catalog.basic.id)]),
      );
      if (drawn) {
        await showSurface(tester, surfacesOf(conversation).single);
      }
      await model.chunks.close();
      await tester.runAsync(() => turn);
      await drain(tester, conversation);
      expect(textsOf(conversation, A2uiEntryKind.error), [
        startsWith('EXPRESSION_ERROR on "index"'),
      ]);
      expect(textsOf(conversation, A2uiEntryKind.sent), [
        'error EXPRESSION_ERROR',
      ]);
      expect(model.prompts, hasLength(2));
    });
  }

  testWidgets('a complete reply naming a surface a cut-off reply left '
      'unfinished finishes it: what it meets is reported again', (
    tester,
  ) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = _Writing(
      then: MockChatModel()
        ..respondStream([
          block('Still here.', [
            {
              'version': '1.0',
              'updateDataModel': {
                'surfaceId': 'index',
                'path': '/seen',
                'value': true,
              },
            },
          ]),
        ])
        ..respondStream(['Corrected.']),
    );
    final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
    addTearDown(conversation.dispose);
    final (turn,) = await _writing(
      tester,
      conversation,
      model,
      block('Here.', [_indexText(catalog.basic.id)]),
    );
    conversation.cancel();
    await tester.runAsync(() => turn);
    await drain(tester, conversation);
    expect(kindsOf(conversation), isNot(contains(A2uiEntryKind.error)));

    await tester.runAsync(() => conversation.send('And now?'));
    await drain(tester, conversation);
    expect(textsOf(conversation, A2uiEntryKind.error), [
      startsWith('EXPRESSION_ERROR on "index"'),
    ]);
    expect(textsOf(conversation, A2uiEntryKind.sent), [
      'error EXPRESSION_ERROR',
    ]);
    expect(model.prompts, hasLength(3));
  });

  testWidgets('cancel() keeps an error the user caused on a surface the '
      'reply named: it is sent once the turn ends, and the same tap after '
      'it is reported again', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = _Writing(
      replies: [
        block('Rate.', [_rating(catalog.id)]),
      ],
      then: MockChatModel()
        ..respondStream(['Five is the most.'])
        ..respondStream(['Still five.']),
    );
    final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Rate it'));
    await drain(tester, conversation);
    await showSurface(tester, surfacesOf(conversation).single);
    final (turn,) = await _writing(
      tester,
      conversation,
      model,
      block('Dune is', [
        {
          'version': '1.0',
          'updateDataModel': {
            'surfaceId': 'rate',
            'path': '/note',
            'value': 'a novel',
          },
        },
      ]),
    );
    await tester.tap(find.text('5 stars'));
    await tester.pump();
    // The reply named the surface: the error waits for its end.
    expect(textsOf(conversation, A2uiEntryKind.error), isEmpty);
    conversation.cancel();
    await tester.runAsync(() => turn);
    await drain(tester, conversation);
    expect(model.prompts, hasLength(3));
    expect(
      model.prompts.last.messages.last.text,
      allOf(contains('VALIDATION_FAILED'), contains('/components/root/stars')),
    );

    await tester.tap(find.text('5 stars'));
    await tester.pump();
    await drain(tester, conversation);
    expect(model.prompts, hasLength(4));
    expect(textsOf(conversation, A2uiEntryKind.error), [
      'VALIDATION_FAILED on "rate": stars must be less than or equal to 5',
      'VALIDATION_FAILED on "rate": stars must be less than or equal to 5',
    ]);
  });

  testWidgets('an error the user causes on another surface while the reply '
      "streams is shown after the model's text, which stays in one entry", (
    tester,
  ) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = _Writing(
      replies: [
        block('Rate.', [_rating(catalog.id)]),
      ],
      then: MockChatModel()..respondStream(['Five is the most.']),
    );
    final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Rate it'));
    await drain(tester, conversation);
    await showSurface(tester, surfacesOf(conversation).single);
    final (turn,) = await _writing(tester, conversation, model, 'Dune is');
    await tester.tap(find.text('5 stars'));
    await tester.pump();
    await tester.runAsync(() async {
      model.chunks.add(' a novel.');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await model.chunks.close();
    });
    await tester.runAsync(() => turn);
    await drain(tester, conversation);
    expect(textsOf(conversation, A2uiEntryKind.model), [
      'Rate.',
      'Dune is a novel.',
      'Five is the most.',
    ]);
    expect(kindsOf(conversation).sublist(3), [
      A2uiEntryKind.user,
      A2uiEntryKind.model,
      A2uiEntryKind.error,
      A2uiEntryKind.sent,
      A2uiEntryKind.model,
    ]);
  });

  testWidgets('a failed request sends no error turn: a block its reply had '
      'refused is neither shown nor sent', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final model = _Writing(
      then: MockChatModel()..respondStream(['Not asked.']),
    );
    final conversation = A2uiConversation(_withoutToolLoop(model), catalog);
    addTearDown(conversation.dispose);
    final (turn,) = await _writing(
      tester,
      conversation,
      model,
      block('A book.', [
        createSurface(catalog.id, [
          {
            'id': 'root',
            'component': 'BookCard',
            'title': 'Dune',
            'author': 'Frank Herbert',
            'year': 1965,
            'editions': ['a1', 'a2'],
          },
          {'id': 'a1', 'component': 'BookEdition', 'format': 'Hardcover'},
          {'id': 'a2', 'component': 'BookEdition', 'format': 5},
        ]),
      ]),
    );
    await tester.runAsync(() async {
      model.chunks.addError(StateError('Connection reset'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.runAsync(() => turn);
    await drain(tester, conversation);
    expect(textsOf(conversation, A2uiEntryKind.failure), [
      allOf(startsWith('The request failed: '), contains('Connection reset')),
    ]);
    expect(kindsOf(conversation), isNot(contains(A2uiEntryKind.error)));
    expect(kindsOf(conversation), isNot(contains(A2uiEntryKind.sent)));
    expect(model.prompts, hasLength(1));
  });

  for (final (refused, saved) in [
    ('Hi', ['Next', 'Again.']),
    ('Hello.', ['Next', 'Again.']),
    ('Again.', ['Hi', 'Hello.']),
  ]) {
    testWidgets('a session that does not save "$refused": neither the user '
        'message nor the reply of its turn is kept, in the session or in '
        'memory, and the entry says the reply was shown but not saved', (
      tester,
    ) async {
      final (catalog, _) = await startLibraryIn(tester);
      final store = DefaultSessionService(InMemorySessionRepository());
      await tester.runAsync(
        () => store.create(CreateSessionRequest(id: 'library-1')),
      );
      final model = MockChatModel()
        ..respondStream(['Hello.'])
        ..respondStream(['Again.'])
        ..respondStream(['Third.']);
      final conversation = A2uiConversation(
        ChatClient.builder(model).build(),
        catalog,
        sessions: _Unreliable(store, refused: {refused}),
        sessionId: 'library-1',
      );
      addTearDown(conversation.dispose);
      for (final text in ['Hi', 'Next']) {
        await tester.runAsync(() => conversation.send(text));
        await drain(tester, conversation);
      }
      final kept = await tester.runAsync(() => store.getMessages('library-1'));
      expect([for (final m in kept!) m.text], saved);
      await tester.runAsync(() => conversation.send('Third'));
      await drain(tester, conversation);
      expect(
        [for (final m in model.prompts.last.messages.skip(1)) m.text],
        [...saved, 'Third'],
      );
      expect(textsOf(conversation, A2uiEntryKind.model), [
        'Hello.',
        'Again.',
        'Third.',
      ]);
      expect(textsOf(conversation, A2uiEntryKind.failure), [
        allOf(
          startsWith('The reply is shown, but the session did not save it'),
          contains('The session store is offline'),
        ),
      ]);
    });
  }

  testWidgets('a session another writer appended to meanwhile: the turn is '
      "appended again at the log's new version, the user message and the "
      'reply together', (tester) async {
    final (catalog, _) = await startLibraryIn(tester);
    final store = DefaultSessionService(InMemorySessionRepository());
    await tester.runAsync(
      () => store.create(CreateSessionRequest(id: 'library-1')),
    );
    final model = MockChatModel()..respondStream(['Hello.']);
    final conversation = A2uiConversation(
      ChatClient.builder(model).build(),
      catalog,
      sessions: _Unreliable(store, elsewhere: 'From another device'),
      sessionId: 'library-1',
    );
    addTearDown(conversation.dispose);
    await tester.runAsync(() => conversation.send('Hi'));
    await drain(tester, conversation);
    final kept = await tester.runAsync(() => store.getMessages('library-1'));
    expect(
      [for (final m in kept!) m.text],
      [
        'From another device',
        'Hi',
        'Hello.',
      ],
    );
    expect(textsOf(conversation, A2uiEntryKind.failure), isEmpty);
  });

  for (final how in ['cancel', 'dispose']) {
    testWidgets('$how() mid-reply keeps the user message and the text so far '
        'in the session', (tester) async {
      final (catalog, _) = await startLibraryIn(tester);
      final sessions = DefaultSessionService(InMemorySessionRepository());
      await tester.runAsync(
        () => sessions.create(CreateSessionRequest(id: 'library-1')),
      );
      final model = _Writing();
      final conversation = A2uiConversation(
        _withoutToolLoop(model),
        catalog,
        sessions: sessions,
        sessionId: 'library-1',
      );
      addTearDown(conversation.dispose);
      final (turn,) = await _writing(
        tester,
        conversation,
        model,
        'Dune is a novel',
      );
      if (how == 'cancel') {
        conversation.cancel();
      } else {
        conversation.dispose();
      }
      await tester.runAsync(() => turn);
      expect(model.cancelled, isTrue);
      final kept = await tester.runAsync(
        () => sessions.getMessages('library-1'),
      );
      expect(
        [for (final m in kept!) m.text],
        ['Tell me about Dune', 'Dune is a novel'],
      );
    });
  }
}
