// Sessions as Spring AI 2.1 keeps them: the log, its filters and search,
// the in-memory repository's versions, the service's compaction (and its
// rebase when a write overtakes it), the window strategy with and without
// a summary, the two advisors around a ChatClient with the tool loop, and
// the recall tool.
import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

final class _Lookup implements ToolCallback {
  _Lookup({this.returnDirect = false});

  final bool returnDirect;
  final contexts = <Map<String, Object?>>[];

  @override
  ToolDefinition get definition => const ToolDefinition(
    name: 'lookup',
    description: 'Looks a book up.',
    inputSchema: {'type': 'object'},
  );

  @override
  ToolMetadata get metadata => ToolMetadata(returnDirect: returnDirect);

  @override
  String call(String arguments, [ToolContext? context]) {
    contexts.add(context?.values ?? const {});
    return 'Dune, 1965';
  }
}

/// One token a character.
final class _Characters implements Tokenizer {
  const _Characters();

  @override
  List<int> encode(String text) => text.codeUnits;

  @override
  String decode(List<int> tokens) => String.fromCharCodes(tokens);
}

final class _Audited extends SessionService {
  _Audited(this.inner);

  final SessionService inner;

  @override
  Future<Session> create(CreateSessionRequest request) => inner.create(request);

  @override
  Future<Session?> findById(String sessionId) => inner.findById(sessionId);

  @override
  Future<List<Session>> findByMetadata(String name, String value) =>
      inner.findByMetadata(name, value);

  @override
  Future<void> delete(String sessionId) => inner.delete(sessionId);

  @override
  Future<int> deleteExpiredSessions(DateTime before) =>
      inner.deleteExpiredSessions(before);

  @override
  Future<void> appendEvent(SessionEvent event) => inner.appendEvent(event);

  @override
  Future<bool> appendEvents(
    String sessionId,
    List<SessionEvent> events,
    int expectedVersion,
  ) => inner.appendEvents(sessionId, events, expectedVersion);

  @override
  Future<int> getEventVersion(String sessionId) =>
      inner.getEventVersion(sessionId);

  @override
  Future<List<SessionEvent>> getEvents(
    String sessionId, [
    EventFilter? filter,
  ]) => inner.getEvents(sessionId, filter);

  @override
  Future<CompactionResult> compact(
    String sessionId,
    CompactionTrigger trigger,
    CompactionStrategy strategy,
  ) => inner.compact(sessionId, trigger, strategy);
}

final class _GatedCompaction extends _Audited {
  _GatedCompaction(super.inner, {this.fail = false});

  final bool fail;
  final gate = Completer<void>();

  @override
  Future<CompactionResult> compact(
    String sessionId,
    CompactionTrigger trigger,
    CompactionStrategy strategy,
  ) async {
    await gate.future;
    if (fail) {
      throw const FormatException('compaction failed');
    }
    return await inner.compact(sessionId, trigger, strategy);
  }
}

final class _RecordingTracker implements BackgroundWorkTracker {
  final tracked = <Future<void>>[];

  @override
  void track(Future<void> work) => tracked.add(work);
}

final class _Auditing implements SessionServiceDecorator {
  const _Auditing();

  @override
  SessionService decorate(SessionService service) => _Audited(service);
}

SessionEvent _user(String sessionId, String text) =>
    SessionEvent(sessionId: sessionId, message: UserMessage(text));

SessionEvent _assistant(String sessionId, String text) =>
    SessionEvent(sessionId: sessionId, message: AssistantMessage.text(text));

Future<DefaultSessionService> _withTurns(int turns) async {
  final service = DefaultSessionService(InMemorySessionRepository());
  await service.create(CreateSessionRequest(id: 's'));
  for (var i = 1; i <= turns; i++) {
    await service.appendEvent(_user('s', 'question $i'));
    await service.appendEvent(_assistant('s', 'answer $i'));
  }
  return service;
}

void main() {
  group('the log', () {
    test('event types and events check what they carry', () {
      expect(EventType.of('MESSAGE'), EventType.message);
      expect(EventType.of('TOOL_APPROVAL').canCarryMessage, isFalse);
      expect(() => EventType.of('lower'), throwsArgumentError);
      expect(() => EventType.of('A' * 65), throwsArgumentError);
      expect(() => SessionEvent(sessionId: 's'), throwsArgumentError);
      expect(
        () => SessionEvent(
          sessionId: 's',
          type: EventType.compaction,
          message: UserMessage('x'),
        ),
        throwsArgumentError,
      );
      final event = _user('s', 'hi');
      expect(event.isTurnStart, isTrue);
      expect(event.id, matches(RegExp(r'^[0-9a-f-]{36}$')));
      expect(
        () => SessionEvent(sessionId: 's', type: EventType.of('X')).message,
        throwsStateError,
      );
    });

    test('lastN moves back to the start of a turn', () {
      final log = [
        _user('s', 'one'),
        _assistant('s', 'a1'),
        _user('s', 'two'),
        _assistant('s', 'a2'),
        _assistant('s', 'a2 more'),
      ];
      expect(
        EventFilter.lastN(2).apply(log).map((e) => e.message.text),
        ['two', 'a2', 'a2 more'],
      );
      expect(
        EventFilter(
          messageTypes: {MessageType.assistant},
          window: EventWindow.last(1),
        ).apply(log).map((e) => e.message.text),
        ['a2 more'],
      );
    });

    test('keyword search: any or all, case ignored, by page', () {
      final log = [
        for (var i = 0; i < 25; i++) _user('s', 'Invoice $i'),
        _user('s', 'invoice and REFUND'),
        SessionEvent(
          sessionId: 's',
          message: UserMessage('refund in a summary'),
          metadata: {SessionEvent.metadataSynthetic: true},
        ),
      ];
      expect(EventQuery(['refund']).apply(log), hasLength(1));
      expect(
        EventQuery([
          'refund',
          'invoice',
        ], matchMode: MatchMode.all).apply(log).single.message.text,
        'invoice and REFUND',
      );
      expect(EventQuery(['invoice'], page: 2).apply(log), hasLength(6));
      expect(() => EventQuery([' ']), throwsArgumentError);
      expect(
        () => EventQuery(['x'], page: 10, pageSize: 100),
        throwsArgumentError,
      );
    });
  });

  group('the repository and the service', () {
    test('appendEvents only at the version read', () async {
      final repository = InMemorySessionRepository();
      await repository.saveIfAbsent(Session(id: 's'));
      expect(await repository.saveIfAbsent(Session(id: 's')), isFalse);
      final version = await repository.getEventVersion('s');
      await repository.appendEvent(_user('s', 'first'));
      expect(
        await repository.appendEvents('s', [_user('s', 'late')], version),
        isFalse,
      );
      expect(
        await repository.appendEvents('s', [_user('s', 'now')], version + 1),
        isTrue,
      );
      final event = _user('s', 'twice');
      await repository.appendEvent(event);
      await repository.appendEvent(event);
      expect(await repository.findEvents('s', EventFilter.all()), hasLength(3));
    });

    test(
      'sessions made once, expired ones removed, no system messages',
      () async {
        final service = DefaultSessionService(
          InMemorySessionRepository(),
          defaultTimeToLive: const Duration(minutes: 1),
        );
        final made = await service.findOrCreate(
          CreateSessionRequest(id: 'a', metadata: {'principalName': 'ann'}),
        );
        expect(
          identical(
            await service.findOrCreate(CreateSessionRequest(id: 'a')),
            made,
          ),
          isTrue,
        );
        expect(SessionAttributes.principalNameOf(made), 'ann');
        expect(
          () => service.create(CreateSessionRequest(id: 'a')),
          throwsA(isA<SessionAlreadyExistsException>()),
        );
        expect(
          () => service.appendMessage('a', SystemMessage('Be brief.')),
          throwsArgumentError,
        );
        expect(
          await service.deleteExpiredSessions(
            DateTime.now().add(const Duration(minutes: 2)),
          ),
          1,
        );
        expect(await service.findById('a'), isNull);
      },
    );
  });

  group('compaction', () {
    test('the window keeps the last turns; the view shows only them', () async {
      final service = await _withTurns(5);
      final result = await service.compact(
        's',
        TurnCountTrigger(3),
        WindowCompactionStrategy(window: const CompactionWindow.lastTurns(2)),
      );
      expect(result.coveredEventCount, 6);
      final active = await service.getActiveMessages('s');
      expect(active.map((m) => m.text), [
        'question 4',
        'answer 4',
        'question 5',
        'answer 5',
      ]);
      expect(await service.getMessages('s'), hasLength(10));
      final again = await service.compact(
        's',
        TurnCountTrigger(3),
        WindowCompactionStrategy(),
      );
      expect(again.isUnchanged, isTrue);
    });

    test('a summary stands in for what it covers', () async {
      final service = await _withTurns(4);
      final model = MockChatModel()..respond('The user asked four things.');
      final result = await service.compact(
        's',
        TurnCountTrigger(1),
        WindowCompactionStrategy(
          window: const CompactionWindow.lastTurns(1),
          summarizer: ChatModelSummarizer(model),
          tokenCountEstimator: const TokenizerTokenCountEstimator(
            _Characters(),
          ),
        ),
      );
      expect(result.tokensEstimatedSaved, greaterThan(0));
      final active = await service.getActiveMessages('s');
      expect(active.map((m) => m.text), [
        ChatModelSummarizer.defaultShadowPrompt,
        'The user asked four things.',
        'question 4',
        'answer 4',
      ]);
      final prompt = model.lastPrompt.userMessage!.text;
      expect(prompt, contains('=== CONVERSATION TO SUMMARIZE ===\n'));
      expect(prompt, contains('User: question 1\nAssistant: answer 1\n'));
      expect(prompt, contains('=== UPCOMING CONTEXT'));
      expect(prompt, endsWith('Please write the summary now:'));
      expect(
        model.lastPrompt.systemMessage!.text,
        ChatModelSummarizer.defaultSystemPrompt,
      );
    });

    test('a failed summary leaves the log unchanged', () async {
      final service = await _withTurns(3);
      SummaryRequest? failed;
      final model = MockChatModel()..respond('  ');
      final result = await service.compact(
        's',
        TurnCountTrigger(1),
        WindowCompactionStrategy(
          window: const CompactionWindow.lastTurns(1),
          summarizer: ChatModelSummarizer(
            model,
            onSummarizationFailure: (request) => failed = request,
          ),
        ),
      );
      expect(result.isUnchanged, isTrue);
      expect(failed!.covered, hasLength(4));
      expect(await service.getActiveMessages('s'), hasLength(6));
    });

    test('by tokens: the budget and the trigger', () async {
      final service = await _withTurns(4);
      const estimator = TokenizerTokenCountEstimator(_Characters());
      final events = await service.getEvents('s', EventFilter.active());
      final request = CompactionRequest.of(Session(id: 's'), events);
      expect(TokenCountTrigger(100, estimator).shouldCompact(request), isTrue);
      expect(
        TokenCountTrigger(1000, estimator).shouldCompact(request),
        isFalse,
      );
      await service.compact(
        's',
        TokenCountTrigger(100, estimator),
        WindowCompactionStrategy(
          window: const CompactionWindow.tokenBudget(60),
          tokenCountEstimator: estimator,
        ),
      );
      expect(
        (await service.getActiveMessages('s')).map((m) => m.text),
        ['question 4', 'answer 4'],
      );
    });

    test("without an estimator, Spring AI's: cl100k_base", () async {
      final strategy = WindowCompactionStrategy(
        window: const CompactionWindow.tokenBudget(10),
      );
      final trigger = TokenCountTrigger(5);
      for (final estimator in [
        strategy.tokenCountEstimator,
        trigger.tokenCountEstimator,
      ]) {
        expect(
          estimator,
          isA<TokenizerTokenCountEstimator>().having(
            (e) => e.tokenizer,
            'tokenizer',
            same(TokenEncoding.cl100kBase),
          ),
        );
      }
      final service = await _withTurns(4);
      final events = await service.getEvents('s', EventFilter.active());
      final request = CompactionRequest.of(Session(id: 's'), events);
      expect(trigger.shouldCompact(request), isTrue);
      expect(TokenCountTrigger(1000).shouldCompact(request), isFalse);
      final result = await service.compact('s', trigger, strategy);
      expect(result.tokensEstimatedSaved, greaterThan(0));
    });
  });

  group('advisors', () {
    test('the history goes in, each turn is written', () async {
      final service = DefaultSessionService(InMemorySessionRepository());
      final model = MockChatModel()
        ..respond('Dune.')
        ..respond('Frank Herbert.');
      final chat = ChatClient.builder(
        model,
      ).defaultAdvisors(SessionAdvisors.of(service)).build();
      await chat
          .prompt('A sand book?')
          .advisors([], params: SessionAdvisors.session('s'))
          .call()
          .content();
      await chat
          .prompt('Its author?')
          .advisors([], params: SessionAdvisors.session('s'))
          .call()
          .content();
      expect(model.lastPrompt.messages.map((m) => m.text), [
        'A sand book?',
        'Dune.',
        'Its author?',
      ]);
      expect((await service.getMessages('s')).map((m) => m.text), [
        'A sand book?',
        'Dune.',
        'Its author?',
        'Frank Herbert.',
      ]);
      expect(
        () => chat.prompt('No session').call().content(),
        throwsStateError,
      );
    });

    test('every round of the tool loop is written', () async {
      final service = DefaultSessionService(InMemorySessionRepository());
      final tool = _Lookup();
      final model = MockChatModel()
        ..respondToolCalls([
          const ToolCallPart(id: 'c1', name: 'lookup', arguments: '{}'),
        ])
        ..respond('It is Dune.');
      final chat = ChatClient.builder(model)
          .defaultAdvisors(
            SessionAdvisors.of(service, sessionIdInToolContext: true),
          )
          .defaultTools([tool])
          .build();
      expect(
        await chat
            .prompt('Find it')
            .advisors([], params: SessionAdvisors.session('s'))
            .call()
            .content(),
        'It is Dune.',
      );
      final log = await service.getMessages('s');
      expect(log.map((m) => m.messageType), [
        MessageType.user,
        MessageType.assistant,
        MessageType.tool,
        MessageType.assistant,
      ]);
      expect(
        tool.contexts.single[SessionMemoryAdvisor.sessionIdContextKey],
        's',
      );
    });

    test('a returnDirect answer has its results written', () async {
      final service = DefaultSessionService(InMemorySessionRepository());
      final model = MockChatModel()
        ..respondToolCalls([
          const ToolCallPart(id: 'c1', name: 'lookup', arguments: '{}'),
        ]);
      final chat = ChatClient.builder(model)
          .defaultAdvisors(SessionAdvisors.of(service))
          .defaultTools([_Lookup(returnDirect: true)])
          .build();
      expect(
        await chat
            .prompt('Find it')
            .advisors([], params: SessionAdvisors.session('s'))
            .call()
            .content(),
        'Dune, 1965',
      );
      final log = await service.getEvents('s');
      expect(log.last.id, endsWith('-results'));
      expect(
        (log.last.message as ToolResponseMessage).responses.single.result,
        'Dune, 1965',
      );
    });

    test('a call left without its result is answered next time', () async {
      final service = DefaultSessionService(InMemorySessionRepository());
      await service.create(CreateSessionRequest(id: 's'));
      await service.appendEvent(_user('s', 'Find it'));
      await service.appendEvent(
        SessionEvent(
          sessionId: 's',
          message: AssistantMessage([
            const ToolCallPart(id: 'c1', name: 'lookup', arguments: '{}'),
          ]),
        ),
      );
      final model = MockChatModel()..respond('Sorry.');
      await ChatClient.builder(model)
          .defaultAdvisors(SessionAdvisors.of(service))
          .build()
          .prompt('Hello again')
          .advisors([], params: SessionAdvisors.session('s'))
          .call()
          .content();
      final sent = model.lastPrompt.messages;
      expect(sent[2], isA<ToolResponseMessage>());
      expect(
        (sent[2] as ToolResponseMessage).responses.single.result,
        SessionTurnAdvisor.unansweredToolResult,
      );
    });

    test('compaction after the turn, by the trigger', () async {
      final service = DefaultSessionService(InMemorySessionRepository());
      final model = MockChatModel()..respond('ok');
      final chat = ChatClient.builder(model)
          .defaultAdvisors(
            SessionAdvisors.of(
              service,
              compactionTrigger: TurnCountTrigger(2),
              compactionStrategy: WindowCompactionStrategy(
                window: const CompactionWindow.lastTurns(1),
              ),
            ),
          )
          .build();
      for (var i = 0; i < 3; i++) {
        await chat
            .prompt('turn $i')
            .advisors([], params: SessionAdvisors.session('s'))
            .call()
            .content();
      }
      expect(
        (await service.getActiveMessages('s')).map((m) => m.text),
        ['turn 2', 'ok'],
      );
      expect(
        () =>
            SessionTurnAdvisor(service, compactionTrigger: TurnCountTrigger(1)),
        throwsArgumentError,
      );
    });
  });

  group('background compaction', () {
    ChatClient chatOn(
      SessionService service,
      BackgroundWorkTracker tracker,
    ) => ChatClient.builder(MockChatModel()..respond('ok'))
        .defaultAdvisors(
          SessionAdvisors.of(
            service,
            compactionTrigger: TurnCountTrigger(1),
            compactionStrategy: WindowCompactionStrategy(
              window: const CompactionWindow.lastTurns(1),
            ),
            asyncCompaction: true,
            workTracker: tracker,
          ),
        )
        .build();

    Future<void> turn(ChatClient chat) => chat
        .prompt('turn')
        .advisors([], params: SessionAdvisors.session('s'))
        .call()
        .content();

    test(
      'is handed to the work tracker and ends after the call returned',
      () async {
        final service = _GatedCompaction(
          DefaultSessionService(InMemorySessionRepository()),
        );
        final tracker = _RecordingTracker();
        final chat = chatOn(service, tracker);
        await turn(chat);
        await turn(chat);
        expect(tracker.tracked, hasLength(1), reason: 'one at a time');
        service.gate.complete();
        await Future.wait(tracker.tracked);
        expect(
          (await service.inner.getActiveMessages('s')).map((m) => m.text),
          ['turn', 'ok'],
        );
      },
    );

    test('a failing compaction is logged, and the tracked work ends', () async {
      final service = _GatedCompaction(
        DefaultSessionService(InMemorySessionRepository()),
        fail: true,
      );
      final tracker = _RecordingTracker();
      final chat = chatOn(service, tracker);
      await turn(chat);
      await turn(chat);
      service.gate.complete();
      await Future.wait(tracker.tracked);
      expect(tracker.tracked, isNotEmpty);
    });

    test('without a tracker the compaction runs as before', () async {
      final service = _GatedCompaction(
        DefaultSessionService(InMemorySessionRepository()),
      );
      final advisor = SessionTurnAdvisor(
        service,
        compactionTrigger: TurnCountTrigger(1),
        compactionStrategy: WindowCompactionStrategy(
          window: const CompactionWindow.lastTurns(1),
        ),
        asyncCompaction: true,
      );
      expect(advisor.workTracker, isA<UnawaitedWorkTracker>());
      final chat = ChatClient.builder(MockChatModel()..respond('ok'))
          .defaultAdvisors([advisor])
          .build();
      await turn(chat);
      await turn(chat);
      expect(advisor.isCompacting('s'), isTrue);
      service.gate.complete();
      await pumpEventQueue();
      expect(advisor.isCompacting('s'), isFalse);
    });
  });

  group('the recall tool', () {
    test('finds what the view no longer has, page by page', () async {
      final service = await _withTurns(12);
      await service.compact(
        's',
        TurnCountTrigger(1),
        WindowCompactionStrategy(window: const CompactionWindow.lastTurns(1)),
      );
      final tool = SessionRecallTools(service).toolCallbacks.single;
      expect(tool.definition.name, 'conversation_search');
      const context = ToolContext({
        SessionMemoryAdvisor.sessionIdContextKey: 's',
      });
      final first = jsonDecode(
        await tool.call('{"query":"question"}', context),
      ) as Map<String, Object?>;
      expect(first['results']! as List<Object?>, hasLength(10));
      expect(first['nextPage'], 1);
      final second = jsonDecode(
        await tool.call('{"query":"question","page":1}', context),
      ) as Map<String, Object?>;
      expect(second['results']! as List<Object?>, hasLength(2));
      expect(second.containsKey('nextPage'), isFalse);
      expect(
        await tool.call(
          '{"query":"QUESTION 3, answer 3","match":"all"}',
          context,
        ),
        'No results found.',
      );
      expect(
        await tool.call('{"query":"nothing"}', context),
        'No results found.',
      );
      expect(
        await tool.call('{"query":"x"}', const ToolContext({})),
        startsWith('Error: conversation_search is unavailable'),
      );
      expect(
        await tool.call('{"query":"x","match":"some"}', context),
        "Error: match must be 'any' or 'all'.",
      );
    });
  });

  group('auto-configuration', () {
    const runner = ApplicationContextRunner();
    ApplicationContextRunner sessions() => runner
        .withAutoConfiguration(springBootAutoConfiguration)
        .withAutoConfiguration(springBootStarterAiSessionAutoConfiguration);

    test('the service on the single repository, from the properties', () async {
      await sessions()
          .withPropertyValues([
            'spring.ai.session.enabled=true',
            'spring.ai.session.time-to-live=7d',
          ])
          .withBean<SessionRepository>(InMemorySessionRepository.new)
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final service = context.getBean<SessionService>();
            expect(service, isA<DefaultSessionService>());
            expect(
              (service as DefaultSessionService).defaultTimeToLive,
              const Duration(days: 7),
            );
          });
    });

    test('no service: switched off, no repository, or two', () async {
      await sessions()
          .withBean<SessionRepository>(InMemorySessionRepository.new)
          .runAsync((context) async {
            expect(context.getBeanNamesForType<SessionService>(), isEmpty);
          });
      await sessions()
          .withPropertyValues(['spring.ai.session.enabled=true'])
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(context.getBeanNamesForType<SessionService>(), isEmpty);
          });
    });

    test('decorators wrap it', () async {
      await sessions()
          .withPropertyValues(['spring.ai.session.enabled=true'])
          .withBean<SessionRepository>(InMemorySessionRepository.new)
          .withBean<SessionServiceDecorator>(() => const _Auditing())
          .runAsync((context) async {
            expect(context.getBean<SessionService>(), isA<_Audited>());
          });
    });
  });
}
