// The contract every SessionRepository keeps, run against each of them:
// sessions and their index, the log's appends, versions and replays, the
// filters and windows that keep turns whole, compaction's append-only log
// and projected view, events that are not messages, the round trip of
// message parts, and the search. Spring AI 2.1's
// AbstractSessionRepositoryContractTests, case for case.
import 'dart:async';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart'
    show randomUuid;
import 'package:test/test.dart';

/// The contract's tests on the repository [create] makes before each
/// test; [dispose] is called after each.
void sessionRepositoryContract(
  FutureOr<SessionRepository> Function() create, {
  FutureOr<void> Function(SessionRepository repository)? dispose,
}) {
  late SessionRepository repository;

  setUp(() async => repository = await create());
  tearDown(() async {
    await dispose?.call(repository);
  });

  Session principalSession(String id, String principal) =>
      Session(id: id, metadata: {SessionAttributes.principalName: principal});

  Future<Session> newSession(String principal) =>
      repository.save(principalSession(randomUuid(), principal));

  Future<Session> findSession(String id) async =>
      await repository.findById(id) ?? fail('No session $id');

  SessionEvent event(String sessionId, Message message, [DateTime? at]) =>
      SessionEvent(sessionId: sessionId, message: message, timestamp: at);

  Future<void> append(String sessionId, List<Message> messages) async {
    for (final message in messages) {
      await repository.appendEvent(event(sessionId, message));
    }
  }

  Future<List<String>> texts(String sessionId, EventFilter filter) async => [
    for (final e in await repository.findEvents(sessionId, filter))
      if (e.hasMessage) e.message.text,
  ];

  Future<List<String>> searchTexts(String sessionId, EventQuery query) async =>
      [
        for (final e in await repository.searchEvents(sessionId, query))
          e.message.text,
      ];

  SessionEvent status(String sessionId, String status) => SessionEvent(
    sessionId: sessionId,
    type: EventType.of('STATUS'),
    payload: {'status': status},
  );

  SessionEvent synthetic(String sessionId, Message message) => SessionEvent(
    sessionId: sessionId,
    message: message,
    metadata: {SessionEvent.metadataSynthetic: true},
  );

  List<SessionEvent> summaryTurn(String sessionId, String summary) => [
    synthetic(
      sessionId,
      UserMessage('Summarize the conversation we had so far.'),
    ),
    synthetic(sessionId, AssistantMessage.text(summary)),
  ];

  List<String> ids(List<SessionEvent> events) => [
    for (final e in events) e.id,
  ];

  Future<void> compact(
    String sessionId,
    List<SessionEvent> pinned,
    List<SessionEvent> summary,
    List<SessionEvent> preserved,
  ) async {
    final boundaryId = randomUuid();
    final boundary = CompactionBoundary(
      id: boundaryId,
      pinnedEventIds: ids(pinned),
      summaryEventIds: ids(summary),
      preservedEventIds: ids(preserved),
      strategy: 'test',
    );
    final appended = await repository.appendEvents(sessionId, [
      SessionEvent(
        id: boundaryId,
        sessionId: sessionId,
        type: EventType.compaction,
        payload: boundary.toPayload(),
      ),
      ...summary,
    ], await repository.getEventVersion(sessionId));
    expect(appended, isTrue);
  }

  String label(SessionEvent e) {
    if (e.type == EventType.compaction) {
      return 'BOUNDARY';
    }
    if (!e.hasMessage) {
      return '${e.payload['status'] ?? e.type.name}';
    }
    if (e.isSynthetic) {
      return e.messageType == MessageType.user ? 'S?' : 'S:${e.message.text}';
    }
    return switch (e.message) {
      final AssistantMessage a when a.hasToolCalls =>
        'A[${a.toolCalls.first.name}]',
      final ToolResponseMessage r => 'T[${r.responses.first.name}]',
      final message => message.text,
    };
  }

  List<String> labels(List<SessionEvent> events) => [
    for (final e in events) label(e),
  ];

  Message user(String text) => UserMessage(text);
  Message assistant(String text) => AssistantMessage.text(text);
  Message system(String text) => SystemMessage(text);
  Message toolCall(String id, String name) =>
      AssistantMessage([ToolCallPart(id: id, name: name, arguments: '{}')]);
  Message toolResponse(String id, String name, String data) =>
      ToolResponseMessage([ToolResultPart(id: id, name: name, result: data)]);

  EventFilter types(Set<String> names) =>
      EventFilter(eventTypes: {for (final name in names) EventType.of(name)});

  Future<List<Object?>> statuses(String sessionId, EventFilter filter) async =>
      [
        for (final e in await repository.findEvents(sessionId, filter))
          e.payload['status'],
      ];

  group('sessions', () {
    test('save and findById round-trip', () async {
      final session = await newSession('user-1');
      final found = await findSession(session.id);
      expect(found.id, session.id);
      expect(SessionAttributes.principalNameOf(found), 'user-1');
    });

    test('findById returns null for an unknown session', () async {
      expect(await repository.findById(randomUuid()), isNull);
    });

    test('findByMetadata returns the sessions of that value, oldest '
        'first', () async {
      final alice = 'alice-${randomUuid()}';
      final bob = 'bob-${randomUuid()}';
      final t0 = DateTime.utc(2026, 2);
      final second = await repository.save(
        Session(
          id: randomUuid(),
          createdAt: t0.add(const Duration(seconds: 60)),
          metadata: {SessionAttributes.principalName: alice},
        ),
      );
      final first = await repository.save(
        Session(
          id: randomUuid(),
          createdAt: t0,
          metadata: {SessionAttributes.principalName: alice},
        ),
      );
      await newSession(bob);

      expect(
        [
          for (final s in await repository.findByMetadata(
            SessionAttributes.principalName,
            alice,
          ))
            s.id,
        ],
        [first.id, second.id],
      );
      expect(
        await repository.findByMetadata(SessionAttributes.principalName, bob),
        hasLength(1),
      );
      expect(
        await repository.findByMetadata(
          SessionAttributes.principalName,
          'nobody-${randomUuid()}',
        ),
        isEmpty,
      );
      expect(
        await repository.findByMetadata('no-such-attribute', alice),
        isEmpty,
      );
    });

    test('findByMetadata compares the value as a string', () async {
      final id = randomUuid();
      await repository.save(
        Session(id: id, metadata: {SessionAttributes.principalName: 4242}),
      );
      expect(
        [
          for (final s in await repository.findByMetadata(
            SessionAttributes.principalName,
            '4242',
          ))
            s.id,
        ],
        [id],
      );
    });

    test('long values that share a prefix are told apart', () async {
      final value = 'p-${randomUuid()}-${'x' * 600}';
      final shorter = await newSession(value);
      final longer = await newSession('${value}tail');
      final start = 'e-${randomUuid()}-';
      // One character of two code units, where a 512-unit prefix would cut.
      final emoji =
          '$start${'a' * (511 - start.length)}${String.fromCharCode(0x1F600)}';
      final cutInside = await newSession('${emoji}tail');

      Future<List<String>> found(String value) async => [
        for (final s in await repository.findByMetadata(
          SessionAttributes.principalName,
          value,
        ))
          s.id,
      ];
      expect(await found(value), [shorter.id]);
      expect(await found('${value}tail'), [longer.id]);
      expect(await found('${emoji}tail'), [cutInside.id]);
      expect(await found(emoji), isEmpty);
    });

    test('a session without the attribute is not indexed', () async {
      final id = randomUuid();
      await repository.save(Session(id: id, metadata: {'agent': 'support'}));
      expect(SessionAttributes.principalNameOf(await findSession(id)), isNull);
      expect(
        await repository.findByMetadata(SessionAttributes.principalName, ''),
        isEmpty,
      );
    });

    test('saveIfAbsent never overwrites a session', () async {
      final id = randomUuid();
      expect(
        await repository.saveIfAbsent(principalSession(id, 'alice')),
        isTrue,
      );
      expect(
        await repository.saveIfAbsent(principalSession(id, 'mallory')),
        isFalse,
      );
      expect(SessionAttributes.principalNameOf(await findSession(id)), 'alice');
      expect(
        [
          for (final s in await repository.findByMetadata(
            SessionAttributes.principalName,
            'mallory',
          ))
            s.id,
        ],
        isNot(contains(id)),
      );
    });

    test('concurrent saveIfAbsent of one id has exactly one winner', () async {
      final id = randomUuid();
      final results = await Future.wait([
        for (var i = 0; i < 8; i++)
          repository.saveIfAbsent(principalSession(id, 'user-$i')),
      ]);
      expect(results.where((won) => won), hasLength(1));
      expect(await repository.findById(id), isNotNull);
    });

    test(
      'save of a session there keeps its creation time and its log',
      () async {
        final id = randomUuid();
        final created = DateTime.utc(2026);
        await repository.save(
          Session(
            id: id,
            createdAt: created,
            metadata: {SessionAttributes.principalName: 'user-1'},
          ),
        );
        await append(id, [user('kept')]);

        final updated = await repository.save(
          Session(
            id: id,
            createdAt: DateTime.utc(2026, 6),
            metadata: {
              'key': 'value',
              SessionAttributes.principalName: 'user-2',
            },
          ),
        );

        expect(updated.createdAt, created);
        final found = await findSession(id);
        expect(found.createdAt, created);
        expect(SessionAttributes.principalNameOf(found), 'user-2');
        expect(found.metadata, containsPair('key', 'value'));
        expect(await texts(id, EventFilter.all()), ['kept']);
        Future<List<String>> of(String principal) async => [
          for (final s in await repository.findByMetadata(
            SessionAttributes.principalName,
            principal,
          ))
            s.id,
        ];
        expect(await of('user-1'), isNot(contains(id)));
        expect(await of('user-2'), contains(id));
      },
    );

    test('delete removes the session and its log', () async {
      final session = await newSession('user-4');
      await append(session.id, [user('gone')]);
      await repository.delete(session.id);
      expect(await repository.findById(session.id), isNull);
      expect(
        await repository.findEvents(session.id, EventFilter.all()),
        isEmpty,
      );
      expect(
        [
          for (final s in await repository.findByMetadata(
            SessionAttributes.principalName,
            'user-4',
          ))
            s.id,
        ],
        isNot(contains(session.id)),
      );
    });

    test('deleteExpiredSessions deletes only the expired sessions and their '
        'logs', () async {
      final now = DateTime.now().toUtc();
      final principal = 'user-ttl-${randomUuid()}';
      final expired = randomUuid();
      final extended = randomUuid();
      final noTtl = randomUuid();
      await repository.save(
        Session(
          id: expired,
          expiresAt: now.subtract(const Duration(seconds: 60)),
          metadata: {SessionAttributes.principalName: principal},
        ),
      );
      await repository.save(
        Session(
          id: extended,
          expiresAt: now.add(const Duration(seconds: 60)),
          metadata: {SessionAttributes.principalName: principal},
        ),
      );
      await repository.save(principalSession(noTtl, principal));
      await append(expired, [user('gone')]);
      await append(extended, [user('kept')]);

      expect(await repository.deleteExpiredSessions(now), greaterThan(0));
      expect(await repository.findById(expired), isNull);
      expect(await repository.findEvents(expired, EventFilter.all()), isEmpty);
      expect(await repository.findById(extended), isNotNull);
      expect(await repository.findById(noTtl), isNotNull);
      expect(await texts(extended, EventFilter.all()), ['kept']);
    });

    test('a session without an expiry reads back without one and is never '
        'swept away', () async {
      final session = await repository.save(
        principalSession(randomUuid(), 'user-forever'),
      );
      expect((await findSession(session.id)).expiresAt, isNull);
      await repository.deleteExpiredSessions(
        DateTime.now().toUtc().add(const Duration(days: 365 * 100)),
      );
      expect((await findSession(session.id)).expiresAt, isNull);
    });

    test('findByMetadata is case-sensitive', () async {
      final alice = 'alice-${randomUuid()}';
      final lower = await newSession(alice);
      final upper = await newSession(alice.toUpperCase());
      Future<List<String>> of(String value) async => [
        for (final s in await repository.findByMetadata(
          SessionAttributes.principalName,
          value,
        ))
          s.id,
      ];
      expect(await of(alice), [lower.id]);
      expect(await of(alice.toUpperCase()), [upper.id]);
    });
  });

  group('append', () {
    test('appended events come back in append order', () async {
      final session = await newSession('user-order');
      await append(session.id, [for (var i = 1; i <= 5; i++) user('msg-$i')]);
      expect(await texts(session.id, EventFilter.all()), [
        'msg-1',
        'msg-2',
        'msg-3',
        'msg-4',
        'msg-5',
      ]);
    });

    test('an append of the same event id is an idempotent replay', () async {
      final session = await newSession('user-replay');
      final once = event(session.id, user('once'));
      await repository.appendEvent(once);
      final version = await repository.getEventVersion(session.id);
      await repository.appendEvent(once);
      expect(await texts(session.id, EventFilter.all()), ['once']);
      expect(await repository.getEventVersion(session.id), version);
    });

    test(
      "an event id of another session's is never dropped silently",
      () async {
        final owner = await newSession('user-a');
        final other = await newSession('user-b');
        final eventId = randomUuid();
        await repository.appendEvent(
          SessionEvent(id: eventId, sessionId: owner.id, message: user('mine')),
        );
        var rejected = false;
        try {
          await repository.appendEvent(
            SessionEvent(
              id: eventId,
              sessionId: other.id,
              message: user('theirs'),
            ),
          );
        } on StateError {
          rejected = true;
        }
        expect(await texts(owner.id, EventFilter.all()), ['mine']);
        if (rejected) {
          expect(
            await repository.findEvents(other.id, EventFilter.all()),
            isEmpty,
          );
        } else {
          expect(await texts(other.id, EventFilter.all()), ['theirs']);
        }
      },
    );

    test('an append to an unknown session is rejected', () async {
      await expectLater(
        repository.appendEvent(event(randomUuid(), user('orphan'))),
        throwsArgumentError,
      );
    });

    test('the version starts at 0 and grows with each new event', () async {
      final session = await newSession('user-version');
      expect(await repository.getEventVersion(session.id), 0);
      await append(session.id, [user('a')]);
      expect(await repository.getEventVersion(session.id), 1);
      await append(session.id, [user('b')]);
      expect(await repository.getEventVersion(session.id), 2);
    });
  });

  group('reads', () {
    test('findEvents of an unknown session is empty', () async {
      expect(
        await repository.findEvents(randomUuid(), EventFilter.all()),
        isEmpty,
      );
    });

    test('a message type filter keeps only those types', () async {
      final session = await newSession('user-types');
      await append(session.id, [user('q'), assistant('a'), user('q2')]);
      expect(
        await texts(
          session.id,
          EventFilter(messageTypes: {MessageType.assistant}),
        ),
        ['a'],
      );
    });

    test('excludeSynthetic hides the summaries', () async {
      final session = await newSession('user-synthetic');
      await append(session.id, [user('real')]);
      await repository.appendEvent(
        synthetic(session.id, AssistantMessage.text('summary')),
      );
      expect(
        await texts(session.id, EventFilter(excludeSynthetic: true)),
        ['real'],
      );
      expect(await texts(session.id, EventFilter.all()), ['real', 'summary']);
    });

    test('the active view hides what a compaction covers', () async {
      final session = await newSession('user-covered');
      await append(session.id, [user('old'), user('new')]);
      final log = await repository.findEvents(session.id, EventFilter.all());
      await compact(session.id, [], [], [log[1]]);
      expect(await texts(session.id, EventFilter.active()), ['new']);
      expect(await texts(session.id, EventFilter.all()), ['old', 'new']);
    });

    test('lastN gives the newest events in log order', () async {
      final session = await newSession('user-lastn');
      await append(session.id, [for (var i = 1; i <= 5; i++) user('msg-$i')]);
      expect(await texts(session.id, EventFilter.lastN(2)), ['msg-4', 'msg-5']);
    });
  });

  group('windows keep turns whole', () {
    test('lastN never splits a tool call from its results', () async {
      final session = await newSession('user-tool-window');
      await append(session.id, [
        user('u1'),
        assistant('a1'),
        user('u2'),
        toolCall('call-1', 'get_weather'),
        toolResponse('call-1', 'get_weather', '22C'),
        assistant('a2'),
      ]);
      const turn = ['u2', 'A[get_weather]', 'T[get_weather]', 'a2'];
      for (var n = 1; n <= 4; n++) {
        expect(
          labels(await repository.findEvents(session.id, EventFilter.lastN(n))),
          turn,
          reason: 'lastN($n)',
        );
      }
      expect(
        labels(await repository.findEvents(session.id, EventFilter.lastN(5))),
        ['u1', 'a1', ...turn],
      );
    });

    test('lastN never splits a summary pair', () async {
      final id = (await newSession('user-summary-window')).id;
      for (final e in summaryTurn(id, 'summary')) {
        await repository.appendEvent(e);
      }
      await append(id, [user('u3'), assistant('a3')]);
      expect(labels(await repository.findEvents(id, EventFilter.lastN(3))), [
        'S?',
        'S:summary',
        'u3',
        'a3',
      ]);
    });

    test('lastN landing on an assistant goes back to the turn start', () async {
      final session = await newSession('user-assistant-cut');
      await append(session.id, [
        user('u1'),
        assistant('a1'),
        user('u2'),
        assistant('a2'),
      ]);
      expect(await texts(session.id, EventFilter.lastN(1)), ['u2', 'a2']);
      expect(await texts(session.id, EventFilter.lastN(2)), ['u2', 'a2']);
      expect(await texts(session.id, EventFilter.lastN(3)), [
        'u1',
        'a1',
        'u2',
        'a2',
      ]);
    });

    test('lastN without a turn start before the cut is plain', () async {
      final session = await newSession('user-preamble');
      await append(session.id, [
        system('s1'),
        system('s2'),
        user('u1'),
        assistant('a1'),
      ]);
      expect(await texts(session.id, EventFilter.lastN(3)), ['s2', 'u1', 'a1']);
      expect(
        await texts(
          session.id,
          EventFilter(
            messageTypes: {MessageType.assistant},
            window: EventWindow.last(1),
          ),
        ),
        ['a1'],
      );
    });

    test('lastN goes back past events that are not messages to the turn '
        'start', () async {
      final session = await newSession('user-window-typed');
      await append(session.id, [user('u1'), assistant('a1')]);
      await repository.appendEvent(
        SessionEvent(sessionId: session.id, type: EventType.of('STATUS')),
      );
      await append(session.id, [user('u2')]);
      await repository.appendEvent(
        SessionEvent(sessionId: session.id, type: EventType.of('USAGE')),
      );
      await append(session.id, [assistant('a2')]);

      final window = await repository.findEvents(
        session.id,
        EventFilter.lastN(1),
      );
      expect(
        [for (final e in window) e.type.name],
        [
          'MESSAGE',
          'USAGE',
          'MESSAGE',
        ],
      );
      expect(
        [
          for (final e in window)
            if (e.hasMessage) e.message.text,
        ],
        ['u2', 'a2'],
      );
      expect(
        await texts(
          session.id,
          EventFilter.active().merge(EventFilter.lastN(1)),
        ),
        ['u2', 'a2'],
      );
    });
  });

  group('compaction: an append-only log and a projected view', () {
    test('appendEvents appends at once and the version grows by one', () async {
      final session = await newSession('user-append-events');
      await append(session.id, [user('u1'), assistant('a1')]);
      final version = await repository.getEventVersion(session.id);
      expect(
        await repository.appendEvents(session.id, [
          event(session.id, user('u2')),
          event(session.id, assistant('a2')),
        ], version),
        isTrue,
      );
      expect(await repository.getEventVersion(session.id), version + 1);
      expect(await texts(session.id, EventFilter.all()), [
        'u1',
        'a1',
        'u2',
        'a2',
      ]);
    });

    test('appendEvents on a stale version writes nothing', () async {
      final session = await newSession('user-stale');
      await append(session.id, [user('u1')]);
      final version = await repository.getEventVersion(session.id);
      expect(
        await repository.appendEvents(session.id, [
          event(session.id, assistant('should-not-land')),
        ], version - 1),
        isFalse,
      );
      expect(await repository.getEventVersion(session.id), version);
      expect(await texts(session.id, EventFilter.all()), ['u1']);
    });

    test(
      'concurrent appendEvents on one version have exactly one winner',
      () async {
        final session = await newSession('user-race');
        await append(session.id, [user('u1')]);
        final version = await repository.getEventVersion(session.id);
        final results = await Future.wait([
          for (var i = 0; i < 8; i++)
            repository.appendEvents(session.id, [
              status(session.id, 'claimed-by-$i'),
            ], version),
        ]);
        final winners = [
          for (final (i, won) in results.indexed)
            if (won) i,
        ];
        expect(winners, hasLength(1));
        expect(await repository.getEventVersion(session.id), version + 1);
        final claims = types({'STATUS'});
        expect(await statuses(session.id, claims), [
          'claimed-by-${winners.single}',
        ]);
        expect(
          await statuses(session.id, claims.withWindow(EventWindow.last(1))),
          ['claimed-by-${winners.single}'],
        );
      },
    );

    test('appendEvents rejects an event of another session and an id in the '
        'log, and changes nothing', () async {
      final session = await newSession('user-reject');
      final other = await newSession('user-reject');
      await append(session.id, [user('u1')]);
      final version = await repository.getEventVersion(session.id);
      final existing = (await repository.findEvents(
        session.id,
        EventFilter.all(),
      )).first;
      await expectLater(
        repository.appendEvents(session.id, [
          event(other.id, user('wrong session')),
        ], version),
        throwsArgumentError,
      );
      await expectLater(
        repository.appendEvents(session.id, [
          event(session.id, user('fresh')),
          SessionEvent(
            id: existing.id,
            sessionId: session.id,
            message: user('dup'),
          ),
        ], version),
        throwsArgumentError,
      );
      expect(await repository.getEventVersion(session.id), version);
      expect(await texts(session.id, EventFilter.all()), ['u1']);
    });

    test(
      'appendEvents rejects an id twice in the batch and an empty batch',
      () async {
        final session = await newSession('user-batch-dup');
        await append(session.id, [user('u1')]);
        final version = await repository.getEventVersion(session.id);
        final fresh = event(session.id, user('fresh'));
        final twin = SessionEvent(
          id: fresh.id,
          sessionId: session.id,
          message: user('twin'),
        );
        await expectLater(
          repository.appendEvents(session.id, [fresh, twin], version),
          throwsArgumentError,
        );
        await expectLater(
          repository.appendEvents(session.id, [], version),
          throwsArgumentError,
        );
        expect(await repository.getEventVersion(session.id), version);
        expect(await texts(session.id, EventFilter.all()), ['u1']);
      },
    );

    test('appendEvents on an unknown session is rejected', () async {
      final unknown = randomUuid();
      await expectLater(
        repository.appendEvents(unknown, [event(unknown, user('u1'))], 0),
        throwsArgumentError,
      );
    });

    test('the view is pinned, then summary, then preserved, then what '
        'follows', () async {
      final id = (await newSession('user-view')).id;
      await append(id, [
        user('u1'),
        system('rules'),
        assistant('a1'),
        user('u2'),
        assistant('a2'),
      ]);
      final log = await repository.findEvents(id, EventFilter.all());
      await compact(
        id,
        [log[1]],
        summaryTurn(id, 'summary 1'),
        [
          log[3],
          log[4],
        ],
      );
      await append(id, [user('u3')]);
      expect(labels(await repository.findEvents(id, EventFilter.active())), [
        'rules',
        'S?',
        'S:summary 1',
        'u2',
        'a2',
        'u3',
      ]);
      expect(labels(await repository.findEvents(id, EventFilter.all())), [
        'u1',
        'rules',
        'a1',
        'u2',
        'a2',
        'BOUNDARY',
        'S?',
        'S:summary 1',
        'u3',
      ]);
    });

    test('a later boundary wins and the log only grows', () async {
      final id = (await newSession('user-chain')).id;
      await append(id, [user('u1'), user('u2')]);
      final log = await repository.findEvents(id, EventFilter.all());
      await compact(id, [], summaryTurn(id, 'summary 1'), [log[1]]);
      await append(id, [user('u3'), user('u4')]);
      final logAfterFirst = labels(
        await repository.findEvents(id, EventFilter.all()),
      );
      final view = await repository.findEvents(id, EventFilter.active());
      await compact(id, [], summaryTurn(id, 'summary 2'), [view.last]);
      await append(id, [user('u5')]);
      expect(labels(await repository.findEvents(id, EventFilter.active())), [
        'S?',
        'S:summary 2',
        'u4',
        'u5',
      ]);
      final whole = labels(await repository.findEvents(id, EventFilter.all()));
      expect(whole.take(logAfterFirst.length), logAfterFirst);
      expect(whole.skip(whole.length - 4), [
        'BOUNDARY',
        'S?',
        'S:summary 2',
        'u5',
      ]);
    });

    test('a pinned event older than an earlier boundary is still in the '
        'view', () async {
      final id = (await newSession('user-pinned')).id;
      await append(id, [system('rules'), user('u1'), assistant('a1')]);
      final log = await repository.findEvents(id, EventFilter.all());
      final rules = log.first;
      await compact(id, [rules], [], [log[1], log[2]]);
      await append(id, [user('u2'), assistant('a2')]);
      final view = await repository.findEvents(id, EventFilter.active());
      await compact(id, [rules], [], view.sublist(view.length - 2));
      expect(labels(await repository.findEvents(id, EventFilter.active())), [
        'rules',
        'u2',
        'a2',
      ]);
    });

    test('windows and criteria apply to the view', () async {
      final id = (await newSession('user-view-window')).id;
      await append(id, [
        user('u1 secret'),
        assistant('a1'),
        user('u2'),
        assistant('a2'),
        user('u3'),
        assistant('a3'),
      ]);
      final log = await repository.findEvents(id, EventFilter.all());
      await compact(id, [], summaryTurn(id, 'summary'), log.sublist(2, 6));
      expect(
        await texts(id, EventFilter.active().merge(EventFilter.lastN(1))),
        ['u3', 'a3'],
      );
      expect(
        await texts(id, EventFilter.active().merge(EventFilter.lastN(5))),
        [
          'Summarize the conversation we had so far.',
          'summary',
          'u2',
          'a2',
          'u3',
          'a3',
        ],
      );
      expect(
        await texts(
          id,
          EventFilter(activeView: true, messageTypes: {MessageType.user}),
        ),
        ['Summarize the conversation we had so far.', 'u2', 'u3'],
      );
      expect(await texts(id, EventFilter.all()), contains('u1 secret'));
    });

    test('a boundary naming ids the log does not hold skips them', () async {
      final id = (await newSession('user-ghost-ids')).id;
      await append(id, [user('u1'), user('u2')]);
      final log = await repository.findEvents(id, EventFilter.all());
      final ghost = event(id, user('ghost'));
      await compact(id, [ghost], [], [log[1], ghost]);
      await append(id, [user('u3')]);
      expect(await texts(id, EventFilter.active()), ['u2', 'u3']);
    });

    test('an event that is not a message is in the view only when it '
        'follows the boundary', () async {
      final id = (await newSession('user-typed-view')).id;
      await append(id, [user('u1')]);
      await repository.appendEvent(status(id, 'RUNNING'));
      await append(id, [user('u2')]);
      final log = await repository.findEvents(id, EventFilter.all());
      await compact(id, [], [], [log[2]]);
      await repository.appendEvent(status(id, 'IDLE'));

      final statusFilter = types({'STATUS'});
      expect(await statuses(id, statusFilter), ['RUNNING', 'IDLE']);
      expect(
        await statuses(id, statusFilter.merge(EventFilter(activeView: true))),
        ['IDLE'],
      );
      expect(
        labels(
          await repository.findEvents(id, EventFilter(activeView: true)),
        ),
        ['u2', 'IDLE'],
      );
    });
  });

  group('events that are not messages', () {
    test(
      'an event that is not a message round-trips its type and payload',
      () async {
        final session = await newSession('user-typed');
        await append(session.id, [user('hello')]);
        await repository.appendEvent(
          SessionEvent(
            sessionId: session.id,
            type: EventType.of('STATUS'),
            payload: {'status': 'IDLE', 'stopReason': 'END_TURN', 'turn': 1},
          ),
        );
        final all = await repository.findEvents(session.id, EventFilter.all());
        expect(
          [for (final e in all) e.type],
          [
            EventType.message,
            EventType.of('STATUS'),
          ],
        );
        final stored = all[1];
        expect(stored.hasMessage, isFalse);
        expect(stored.payload, {
          'status': 'IDLE',
          'stopReason': 'END_TURN',
          'turn': 1,
        });
      },
    );

    test('active keeps only the messages, in log order, before any '
        'boundary', () async {
      final session = await newSession('user-active');
      await append(session.id, [user('q1')]);
      await repository.appendEvent(
        SessionEvent(sessionId: session.id, type: EventType.of('USAGE')),
      );
      await append(session.id, [assistant('a1')]);
      expect(await texts(session.id, EventFilter.active()), ['q1', 'a1']);
      expect(
        [
          for (final e in await repository.findEvents(
            session.id,
            EventFilter.all(),
          ))
            e.type.name,
        ],
        ['MESSAGE', 'USAGE', 'MESSAGE'],
      );
    });

    test('an event types filter selects types; message types skip the '
        'events that are not messages', () async {
      final session = await newSession('user-types');
      await append(session.id, [user('hello')]);
      await repository.appendEvent(status(session.id, 'hello'));
      await repository.appendEvent(
        SessionEvent(sessionId: session.id, type: EventType.of('USAGE')),
      );
      expect(
        [
          for (final e in await repository.findEvents(
            session.id,
            types({'STATUS', 'USAGE'}),
          ))
            e.type.name,
        ],
        ['STATUS', 'USAGE'],
      );
      expect(
        await texts(session.id, EventFilter(messageTypes: {MessageType.user})),
        ['hello'],
      );
    });

    test('an event type of the longest name goes through the store', () async {
      final session = await newSession('user-long-type');
      final longest = EventType.of(
        'LONG.${'X' * (EventType.maxNameLength - 5)}',
      );
      await repository.appendEvent(
        SessionEvent(sessionId: session.id, type: longest, payload: {'k': 'v'}),
      );
      final stored = await repository.findEvents(
        session.id,
        EventFilter(eventTypes: {longest}),
      );
      expect([for (final e in stored) e.type], [longest]);
      expect(longest.name, hasLength(EventType.maxNameLength));
    });

    test("an application's own event type goes through the store", () async {
      final session = await newSession('user-custom-type');
      final progress = EventType.of('MY_APP.PROGRESS');
      await append(session.id, [user('u1')]);
      await repository.appendEvent(
        SessionEvent(
          sessionId: session.id,
          type: progress,
          payload: {'step': 2, 'note': 'halfway'},
        ),
      );
      final stored = await repository.findEvents(
        session.id,
        EventFilter(eventTypes: {progress}),
      );
      expect(stored, hasLength(1));
      expect(stored.single.type, progress);
      expect(stored.single.hasMessage, isFalse);
      expect(stored.single.payload['note'], 'halfway');
      expect((stored.single.payload['step']! as num).toInt(), 2);
      expect(
        await repository.findEvents(session.id, EventFilter.active()),
        hasLength(1),
      );
    });
  });

  group('round trips', () {
    test("a message's parts and metadata survive the store", () async {
      final session = await newSession('user-parts');
      final image = Media.uri(
        'image/png',
        Uri.parse('https://example.com/cat.png'),
      );
      const signature = OpaquePayload('anthropic', {'signature': 'sig-1'});
      await append(session.id, [
        UserMessage('look', media: [image], metadata: {'source': 'web'}),
        AssistantMessage([
          const ReasoningPart('thinking', payload: signature),
          const TextPart('a cat'),
        ]),
        ToolResponseMessage([
          const ToolResultPart(
            id: 'c1',
            name: 'lookup',
            result: 'boom',
            isError: true,
          ),
        ]),
      ]);
      final events = await repository.findEvents(session.id, EventFilter.all());
      final userMessage = events[0].message as UserMessage;
      expect(userMessage.text, 'look');
      expect(userMessage.media, hasLength(1));
      expect(userMessage.media.single.mimeType, 'image/png');
      expect(
        userMessage.media.single.uri,
        Uri.parse('https://example.com/cat.png'),
      );
      expect(userMessage.metadata, containsPair('source', 'web'));
      final assistantMessage = events[1].message as AssistantMessage;
      expect(assistantMessage.text, 'a cat');
      final reasoning = assistantMessage.parts.whereType<ReasoningPart>();
      expect(reasoning, hasLength(1));
      expect(reasoning.single.payload!.provider, 'anthropic');
      expect(reasoning.single.payload!.value, {'signature': 'sig-1'});
      final tool = events[2].message as ToolResponseMessage;
      expect(tool.responses, hasLength(1));
      expect(tool.responses.single.isError, isTrue);
      expect(tool.responses.single.result, 'boom');
    });

    test(
      'ids at the column limit and with odd characters round-trip',
      () async {
        final longId = 's' * 255;
        final oddId = 'test-with:complex@chars#123/${randomUuid()}';
        for (final id in [longId, oddId]) {
          await repository.save(principalSession(id, 'user-ids'));
          final eventId = 'e-$id${'-' * 255}'.substring(0, 255);
          await repository.appendEvent(
            SessionEvent(id: eventId, sessionId: id, message: user('hi $id')),
          );
          expect(await repository.findById(id), isNotNull);
          final log = await repository.findEvents(id, EventFilter.all());
          expect(log.single.id, hasLength(255));
        }
        expect(
          await repository.findByMetadata(
            SessionAttributes.principalName,
            'user-ids',
          ),
          hasLength(2),
        );
      },
    );

    test('a large log keeps its order and windows', () async {
      final session = await newSession('user-large');
      await append(session.id, [for (var i = 0; i < 100; i++) user('m-$i')]);
      expect(
        await repository.appendEvents(session.id, [
          for (var i = 100; i < 150; i++) event(session.id, user('m-$i')),
        ], 100),
        isTrue,
      );
      final all = await texts(session.id, EventFilter.all());
      expect(all, [for (var i = 0; i < 150; i++) 'm-$i']);
      expect(await texts(session.id, EventFilter.lastN(7)), [
        for (var i = 143; i < 150; i++) 'm-$i',
      ]);
      expect(await repository.getEventVersion(session.id), 101);
    });

    test('an event keeps its id, timestamp and metadata', () async {
      final session = await newSession('user-round-trip');
      final at = DateTime.parse('2026-03-01T10:15:30.123456Z');
      await repository.appendEvent(
        SessionEvent(
          id: 'event-${session.id}',
          sessionId: session.id,
          timestamp: at,
          message: user('hello'),
          metadata: {'model': 'm-1', 'latencyMs': 230},
        ),
      );
      final stored = (await repository.findEvents(
        session.id,
        EventFilter.all(),
      )).first;
      expect(stored.id, 'event-${session.id}');
      expect(stored.timestamp, at);
      expect(stored.metadata, containsPair('model', 'm-1'));
      expect(stored.metadata, containsPair('latencyMs', 230));
      expect(stored.isSynthetic, isFalse);
    });
  });

  group('search', () {
    test('a keyword is found, case ignored', () async {
      final session = await newSession('user-1');
      await append(session.id, [
        user('Where is my Invoice?'),
        assistant('The INVOICE was sent on Monday.'),
        user('Thanks'),
      ]);
      expect(await searchTexts(session.id, EventQuery.keyword('invoice')), [
        'Where is my Invoice?',
        'The INVOICE was sent on Monday.',
      ]);
      expect(
        await searchTexts(session.id, EventQuery.keyword('iNvOiCe')),
        hasLength(2),
      );
      expect(
        await searchTexts(session.id, EventQuery.keyword('refund')),
        isEmpty,
      );
    });

    test('keywords combine with any or all', () async {
      final session = await newSession('user-1');
      await append(session.id, [
        user('Where is my invoice?'),
        assistant('It was sent on Monday.'),
        user('I want a refund for that invoice.'),
      ]);
      expect(await searchTexts(session.id, EventQuery(['monday', 'refund'])), [
        'It was sent on Monday.',
        'I want a refund for that invoice.',
      ]);
      expect(
        await searchTexts(
          session.id,
          EventQuery(['invoice', 'refund'], matchMode: MatchMode.all),
        ),
        ['I want a refund for that invoice.'],
      );
      expect(
        await searchTexts(
          session.id,
          EventQuery(['monday', 'refund'], matchMode: MatchMode.all),
        ),
        isEmpty,
      );
    });

    test('a keyword is literal text', () async {
      final session = await newSession('user-1');
      const special = r"A 100% match_ing [text]! with a \ and a ' quote";
      await append(session.id, [user('plain words only'), user(special)]);
      for (final keyword in [
        '%',
        '_',
        '100%',
        'match_',
        '[text]',
        'text]!',
        r'a \ and',
        "a ' quote",
      ]) {
        expect(
          await searchTexts(session.id, EventQuery.keyword(keyword)),
          [special],
          reason: keyword,
        );
      }
      for (final keyword in ['p%s', 'pl_in', '[a-z]lain', 'plain%']) {
        expect(
          await searchTexts(session.id, EventQuery.keyword(keyword)),
          isEmpty,
          reason: keyword,
        );
      }
    });

    test('the matches come oldest first, a page at a time', () async {
      final session = await newSession('user-1');
      for (var i = 0; i < 5; i++) {
        await append(session.id, [user('invoice $i'), assistant('noted')]);
      }
      Future<List<String>> page(int page) => searchTexts(
        session.id,
        EventQuery(['invoice'], pageSize: 2, page: page),
      );
      expect(await page(0), ['invoice 0', 'invoice 1']);
      expect(await page(1), ['invoice 2', 'invoice 3']);
      expect(await page(2), ['invoice 4']);
      expect(await page(3), isEmpty);
    });

    test('a search narrows by message type and time', () async {
      final session = await newSession('user-1');
      final start = DateTime.utc(2026, 1, 1, 10);
      await repository.appendEvent(
        event(session.id, user('invoice one'), start),
      );
      await repository.appendEvent(
        event(
          session.id,
          assistant('invoice two'),
          start.add(const Duration(seconds: 60)),
        ),
      );
      await repository.appendEvent(
        event(
          session.id,
          user('invoice three'),
          start.add(const Duration(seconds: 120)),
        ),
      );
      expect(
        await searchTexts(
          session.id,
          EventQuery(['invoice'], messageTypes: {MessageType.user}),
        ),
        ['invoice one', 'invoice three'],
      );
      expect(
        await searchTexts(
          session.id,
          EventQuery(
            ['invoice'],
            since: start.add(const Duration(seconds: 60)),
          ),
        ),
        ['invoice two', 'invoice three'],
      );
      expect(
        await searchTexts(
          session.id,
          EventQuery(
            ['invoice'],
            since: start.add(const Duration(seconds: 121)),
          ),
        ),
        isEmpty,
      );
    });

    test(
      'a search finds what a compaction covers and skips the summaries',
      () async {
        final session = await newSession('user-1');
        final question = event(session.id, user('Where is my invoice?'));
        final answer = event(session.id, assistant('It was sent on Monday.'));
        final thanks = event(session.id, user('Thanks'));
        for (final e in [question, answer, thanks]) {
          await repository.appendEvent(e);
        }
        await compact(
          session.id,
          [],
          summaryTurn(session.id, 'The user asked about an invoice.'),
          [thanks],
        );
        expect(
          await texts(session.id, EventFilter.active()),
          isNot(contains('Where is my invoice?')),
        );
        expect(await searchTexts(session.id, EventQuery.keyword('invoice')), [
          'Where is my invoice?',
        ]);
      },
    );

    test('a search reads only the message text of its session', () async {
      final session = await newSession('user-1');
      final other = await newSession('user-2');
      await append(session.id, [
        user('my invoice'),
        toolCall('c1', 'find_invoice'),
        toolResponse('c1', 'find_invoice', 'invoice 42'),
      ]);
      await repository.appendEvent(status(session.id, 'invoice'));
      await append(other.id, [user('their invoice')]);
      expect(await searchTexts(session.id, EventQuery.keyword('invoice')), [
        'my invoice',
      ]);
      expect(await searchTexts(other.id, EventQuery.keyword('invoice')), [
        'their invoice',
      ]);
      expect(
        await repository.searchEvents(
          'no-such-session',
          EventQuery.keyword('invoice'),
        ),
        isEmpty,
      );
    });
  });
}
