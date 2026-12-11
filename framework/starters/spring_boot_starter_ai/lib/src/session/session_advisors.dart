import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show BackgroundWorkTracker, Ordered, SpringLog, UnawaitedWorkTracker;
import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/model/message_aggregator.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/session/compaction.dart';
import 'package:spring_boot_starter_ai/src/session/event_filter.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart';
import 'package:spring_boot_starter_ai/src/session/session_service.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_calling_manager.dart';

const _log = SpringLog('spring.ai.session');

/// The session of a request, from its advisor params.
///
/// Spring AI (Java): `SessionContexts`.
abstract final class SessionContexts {
  /// The session id of [context]; a [StateError] when there is none.
  static String sessionId(Map<String, Object?> context) =>
      switch (context[SessionMemoryAdvisor.sessionIdContextKey]) {
        final String id when id.trim().isNotEmpty => id,
        _ => throw StateError(
          'No session id in the advisor context. Give it on every request: '
          '.advisors([], params: SessionAdvisors.session(sessionId))',
        ),
      };

  /// The request that makes the session [sessionId] with the metadata of
  /// [context] ([SessionMemoryAdvisor.sessionMetadataContextKey]).
  static CreateSessionRequest createRequest(
    String sessionId,
    Map<String, Object?> context,
  ) => CreateSessionRequest(
    id: sessionId,
    metadata: switch (context[SessionMemoryAdvisor.sessionMetadataContextKey]) {
      null => const {},
      final Map<Object?, Object?> map => {
        for (final MapEntry(:key, :value) in map.entries)
          if (key != null && value != null) '$key': value,
      },
      final other => throw ArgumentError(
        'The advisor context value of '
        '${SessionMemoryAdvisor.sessionMetadataContextKey} must be a Map, '
        'not ${other.runtimeType}',
      ),
    },
  );
}

/// The two advisors of a session's memory: [SessionTurnAdvisor] around
/// the whole call (the session made, unanswered tool calls answered,
/// compaction after) and [SessionMemoryAdvisor] around every model call
/// of the tool loop (the history in, the messages written).
///
/// ```dart
/// @Service()
/// class NotesAssistant {
///   NotesAssistant(
///     ChatClientBuilder builder,
///     SessionService sessions,
///     ChatModel chatModel,
///   ) : _chat = builder
///           .defaultAdvisors(
///             SessionAdvisors.of(
///               sessions,
///               compactionTrigger: TurnCountTrigger(20),
///               compactionStrategy: WindowCompactionStrategy(
///                 summarizer: ChatModelSummarizer(chatModel),
///               ),
///             ),
///           )
///           .build();
///
///   final ChatClient _chat;
///
///   /// The answer to [question], in the session of [userId].
///   Future<String?> ask(String userId, String question) => _chat
///       .prompt(question)
///       .advisors([], params: SessionAdvisors.session(userId))
///       .call()
///       .content();
/// }
/// ```
///
/// Spring AI (Java): `SessionAdvisors` (`builder(service)`, `compaction`,
/// `asyncCompaction`, `sessionIdInToolContext`, `memory`, `session(id)`).
abstract final class SessionAdvisors {
  /// The advisors on [service].
  static List<Advisor> of(
    SessionService service, {
    CompactionTrigger? compactionTrigger,
    CompactionStrategy? compactionStrategy,
    bool asyncCompaction = false,
    BackgroundWorkTracker workTracker = const UnawaitedWorkTracker(),
    bool sessionIdInToolContext = false,
    int memoryOrder = SessionMemoryAdvisor.defaultOrder,
    EventFilter? eventFilter,
    MessageFilter messageFilter = MessageFilter.skipEmptyMessages,
  }) => List.unmodifiable([
    SessionTurnAdvisor(
      service,
      compactionTrigger: compactionTrigger,
      compactionStrategy: compactionStrategy,
      asyncCompaction: asyncCompaction,
      workTracker: workTracker,
      sessionIdInToolContext: sessionIdInToolContext,
    ),
    SessionMemoryAdvisor(
      service,
      order: memoryOrder,
      eventFilter: eventFilter,
      messageFilter: messageFilter,
    ),
  ]);

  /// The advisor params of a request in the session [sessionId].
  static Map<String, Object?> session(String sessionId) => {
    SessionMemoryAdvisor.sessionIdContextKey: sessionId,
  };
}

/// A session's memory around every model call: the session's active
/// history goes into the prompt (what the request already has once), the
/// request's newest user message or tool results and the model's answer
/// go into the log.
///
/// Its place ([defaultOrder]) is inside the tool loop, so every round of
/// tool calls is written. A request may narrow the history with an
/// [EventFilter] under [eventFilterContextKey].
///
/// Spring AI (Java): `SessionMemoryAdvisor` (`HIGHEST_PRECEDENCE + 1000`;
/// the context keys `chat_memory_conversation_id`,
/// `chat_memory_session_metadata`, `chat_memory_event_filter`,
/// `chat_memory_request_event_id`, `chat_memory_response_event_ids`).
final class SessionMemoryAdvisor
    implements CallAdvisor, StreamAdvisor, MemoryAdvisor {
  /// The advisor on [sessionService].
  SessionMemoryAdvisor(
    this.sessionService, {
    this.order = defaultOrder,
    EventFilter? eventFilter,
    this.messageFilter = MessageFilter.skipEmptyMessages,
  }) : eventFilter = eventFilter ?? EventFilter.all();

  /// Inside the tool loop.
  static const int defaultOrder = Ordered.highestPrecedence + 1000;

  /// The advisor param of the session id.
  static const sessionIdContextKey = 'chat_memory_conversation_id';

  /// The advisor param of a new session's metadata.
  static const sessionMetadataContextKey = 'chat_memory_session_metadata';

  /// The advisor param of a request's own [EventFilter].
  static const eventFilterContextKey = 'chat_memory_event_filter';

  /// The context key of the id the request's message was written as.
  static const requestEventIdContextKey = 'chat_memory_request_event_id';

  /// The context key of the ids the answer was written as.
  static const responseEventIdsContextKey = 'chat_memory_response_event_ids';

  /// The sessions.
  final SessionService sessionService;

  @override
  final int order;

  /// What of the history goes into the prompt.
  final EventFilter eventFilter;

  /// What is written (tool calls and their results always are).
  final MessageFilter messageFilter;

  @override
  String get name => 'SessionMemoryAdvisor';

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async => await _after(await chain.nextCall(await _before(request)));

  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => StreamLoop.run((loop) async {
    final forwarded = await _before(request);
    final chats = <ChatResponse>[];
    var context = forwarded.context;
    await loop.forEach(chain.nextStream(forwarded), (response) {
      if (response.chatResponse case final chat?) {
        chats.add(chat);
      }
      context = response.context;
      loop.add(response);
    });
    if (loop.cancelled) {
      return;
    }
    await _after(
      ChatClientResponse(
        await MessageAggregator.aggregate(Stream.fromIterable(chats)),
        context: context,
      ),
    );
  });

  Future<ChatClientRequest> _before(ChatClientRequest request) async {
    final sessionId = SessionContexts.sessionId(request.context);
    await sessionService.findOrCreate(
      SessionContexts.createRequest(sessionId, request.context),
    );
    final filter = _filterOf(request.context).merge(EventFilter.active());
    // The window is applied here, so a window that cut the history is
    // known: what came before every message it kept changed.
    final view = await sessionService.getEvents(
      sessionId,
      filter.withWindow(EventWindow.all),
    );
    final events = filter.applyWindow(view);
    var systemPrompt = _PromptHistory.latestStoredSystemPrompt(events);
    if (systemPrompt == null && !_canReturnSystemPrompt(filter)) {
      systemPrompt = await _latestStoredSystemPrompt(sessionId);
    }
    final messages = _PromptHistory.of(
      events,
      systemPrompt?.message,
      windowCut: events.length < view.length,
    ).prompt(request.prompt.messages, sessionId);
    final message = _PromptHistory.lastUserOrToolResponse(
      request.prompt.messages,
    );
    String? eventId;
    if (message != null && _shouldPersist(message)) {
      eventId = randomUuid();
      await sessionService.appendEvent(
        SessionEvent(id: eventId, sessionId: sessionId, message: message),
      );
    }
    final forwarded = request.copyWith(
      prompt: request.prompt.copyWith(messages: messages),
    );
    return eventId == null
        ? forwarded
        : forwarded.withContext({requestEventIdContextKey: eventId});
  }

  Future<ChatClientResponse> _after(ChatClientResponse response) async {
    final sessionId = SessionContexts.sessionId(response.context);
    final ids = <String>[];
    for (final generation
        in response.chatResponse?.results ?? const <Generation>[]) {
      final reply = generation.output;
      if (!_shouldPersist(reply)) {
        continue;
      }
      final id = randomUuid();
      await sessionService.appendEvent(
        SessionEvent(id: id, sessionId: sessionId, message: reply),
      );
      ids.add(id);
    }
    return response.copyWith(
      context: {
        ...response.context,
        responseEventIdsContextKey: List<String>.unmodifiable(ids),
      },
    );
  }

  EventFilter _filterOf(Map<String, Object?> context) =>
      switch (context[eventFilterContextKey]) {
        null => eventFilter,
        final EventFilter own => eventFilter.merge(own),
        final other => throw ArgumentError(
          'The advisor context value of $eventFilterContextKey must be an '
          'EventFilter, not ${other.runtimeType}',
        ),
      };

  static bool _canReturnSystemPrompt(EventFilter filter) =>
      filter.window == EventWindow.all &&
      (filter.messageTypes?.contains(MessageType.system) ?? true);

  Future<SessionEvent?> _latestStoredSystemPrompt(String sessionId) async {
    final found = await sessionService.getEvents(
      sessionId,
      EventFilter(
        messageTypes: {MessageType.system},
        excludeSynthetic: true,
        activeView: true,
        window: EventWindow.last(1),
      ),
    );
    return found.firstOrNull;
  }

  bool _shouldPersist(Message message) =>
      message is ToolResponseMessage ||
      (message is AssistantMessage && message.hasToolCalls) ||
      messageFilter.shouldPersist(message);
}

/// A session around a whole `ChatClient` call, outside the tool loop: the
/// session made, the tool calls an earlier call left without results
/// answered (so the model is never given a call without its result), the
/// results of a loop that ended without the model written (`returnDirect`
/// tools, a limit reached), and the log compacted after, when
/// [compactionTrigger] says so (in the background with
/// [asyncCompaction]). A background compaction is handed to
/// [workTracker], so a function that answers its request is not stopped
/// before the compaction ends; pass the context's `BackgroundWorkTracker`
/// bean.
///
/// With [sessionIdInToolContext] the session id is in every tool's
/// context ([SessionMemoryAdvisor.sessionIdContextKey]), for
/// `SessionRecallTools`.
///
/// Spring AI (Java): `SessionTurnAdvisor` (`HIGHEST_PRECEDENCE + 200`).
final class SessionTurnAdvisor implements CallAdvisor, StreamAdvisor {
  /// The advisor on [sessionService]; a trigger and a strategy go
  /// together.
  SessionTurnAdvisor(
    this.sessionService, {
    this.order = defaultOrder,
    this.compactionTrigger,
    this.compactionStrategy,
    this.asyncCompaction = false,
    this.workTracker = const UnawaitedWorkTracker(),
    this.sessionIdInToolContext = false,
  }) {
    if ((compactionTrigger == null) != (compactionStrategy == null)) {
      throw ArgumentError(
        'compactionTrigger and compactionStrategy go together: set both or '
        'neither',
      );
    }
  }

  /// Outside the tool loop.
  static const int defaultOrder = Ordered.highestPrecedence + 200;

  /// The result written for a call the limit did not let run.
  static const notRunToolResult =
      'The tool call did not run: the tool call limit was reached.';

  /// The result written for a call an earlier request left without one.
  static const unansweredToolResult =
      'No result was recorded for this tool call.';

  static const _unansweredWriteAttempts = 3;

  /// The sessions.
  final SessionService sessionService;

  @override
  final int order;

  /// When the log is compacted, or `null` for never.
  final CompactionTrigger? compactionTrigger;

  /// How it is compacted.
  final CompactionStrategy? compactionStrategy;

  /// Whether the compaction runs in the background (the call returns
  /// without waiting for it; one at a time for a session), instead of
  /// before the call returns.
  final bool asyncCompaction;

  /// Told about a compaction that runs in the background
  /// ([asyncCompaction]), so a platform that stops after a request keeps
  /// its instance until it ends. A failure of the compaction is logged
  /// and does not reach it.
  final BackgroundWorkTracker workTracker;

  /// Whether tools get the session id in their context.
  final bool sessionIdInToolContext;

  final _compacting = <String>{};

  @override
  String get name => 'SessionTurnAdvisor';

  /// Whether the session [sessionId] is being compacted in the background.
  bool isCompacting(String sessionId) => _compacting.contains(sessionId);

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async {
    final sessionId = await _open(request);
    final response = await chain.nextCall(
      _withSessionIdInToolContext(request, sessionId),
    );
    await _complete(sessionId, response.chatResponse);
    return response;
  }

  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => StreamLoop.run((loop) async {
    final sessionId = await _open(request);
    ChatResponse? unanswered;
    await loop.forEach(
      chain.nextStream(_withSessionIdInToolContext(request, sessionId)),
      (response) {
        if (_endsWithoutModel(response.chatResponse)) {
          unanswered = response.chatResponse;
        }
        loop.add(response);
      },
    );
    if (loop.cancelled) {
      return;
    }
    await _complete(sessionId, unanswered);
  });

  Future<String> _open(ChatClientRequest request) async {
    final sessionId = SessionContexts.sessionId(request.context);
    await sessionService.findOrCreate(
      SessionContexts.createRequest(sessionId, request.context),
    );
    await _answerUnansweredCalls(sessionId, request);
    return sessionId;
  }

  ChatClientRequest _withSessionIdInToolContext(
    ChatClientRequest request,
    String sessionId,
  ) {
    if (!sessionIdInToolContext) {
      return request;
    }
    final options = request.prompt.options;
    if (options != null &&
        options.toolContext.containsKey(
          SessionMemoryAdvisor.sessionIdContextKey,
        )) {
      return request;
    }
    final withId = ChatOptions(
      toolContext: {SessionMemoryAdvisor.sessionIdContextKey: sessionId},
    );
    return request.copyWith(
      prompt: request.prompt.copyWith(
        options: options?.mergedWith(withId) ?? withId,
      ),
    );
  }

  Future<void> _complete(String sessionId, ChatResponse? response) async {
    if (response != null && _endsWithoutModel(response)) {
      await _storeResults(sessionId, response);
    }
    await _compactIfTriggered(sessionId);
  }

  static bool _endsWithoutModel(ChatResponse? response) =>
      response != null &&
      response.results.any(
        (g) =>
            g.metadata.finishReason == ToolExecutionResult.finishReason ||
            g.metadata.finishReason ==
                ToolCallLimitExceededException.finishReason,
      );

  Future<void> _answerUnansweredCalls(
    String sessionId,
    ChatClientRequest request,
  ) async {
    try {
      for (var attempt = 0; attempt < _unansweredWriteAttempts; attempt++) {
        final version = await sessionService.getEventVersion(sessionId);
        final open = await _newestConversationEvent(sessionId);
        if (open == null || !open.hasToolCalls) {
          return;
        }
        final calls = (open.message as AssistantMessage).toolCalls;
        if (_answersAny(request, calls)) {
          return;
        }
        final answers = _answersOf(open, '-unanswered', [
          for (final _ in calls) unansweredToolResult,
        ]);
        if (await sessionService.appendEvents(sessionId, [answers], version)) {
          return;
        }
      }
      _log.warning(
        'Could not answer the unanswered tool calls of session $sessionId: '
        'the log kept changing',
      );
    } on Exception catch (error) {
      _log.warning(
        'Could not answer the unanswered tool calls of session $sessionId: '
        '$error',
      );
    }
  }

  static SessionEvent _answersOf(
    SessionEvent reply,
    String idSuffix,
    List<String> answers,
  ) {
    final calls = (reply.message as AssistantMessage).toolCalls;
    return SessionEvent(
      id: '${reply.id}$idSuffix',
      sessionId: reply.sessionId,
      message: ToolResponseMessage([
        for (final (i, call) in calls.indexed)
          ToolResultPart(id: call.id, name: call.name, result: answers[i]),
      ]),
    );
  }

  static bool _answersAny(
    ChatClientRequest request,
    List<ToolCallPart> calls,
  ) {
    final ids = {for (final call in calls) call.id};
    return request.prompt.messages
        .whereType<ToolResponseMessage>()
        .expand((results) => results.responses)
        .any((result) => ids.contains(result.id));
  }

  Future<void> _storeResults(String sessionId, ChatResponse response) async {
    try {
      final stored = await _newestConversationEvent(sessionId);
      if (stored == null || !stored.hasToolCalls) {
        return;
      }
      final calls = (stored.message as AssistantMessage).toolCalls.length;
      await sessionService.appendEvent(
        _answersOf(stored, '-results', _answers(response, calls)),
      );
    } on Exception catch (error) {
      _log.warning(
        'Could not store the tool results of session $sessionId: $error',
      );
    }
  }

  static List<String> _answers(ChatResponse response, int calls) {
    final answers = <String>[];
    for (final generation in response.results) {
      final metadata = generation.metadata;
      if (metadata.finishReason == ToolExecutionResult.finishReason) {
        answers.add(generation.output.text);
      } else if (metadata.finishReason ==
          ToolCallLimitExceededException.finishReason) {
        final ran =
            metadata.values[ToolCallLimitExceededException
                .metadataPartialToolResponses];
        if (ran is List<Object?>) {
          answers.addAll(ran.whereType<ToolResultPart>().map((r) => r.result));
        }
        answers.add(generation.output.text);
      }
    }
    while (answers.length < calls) {
      answers.add(notRunToolResult);
    }
    return answers.sublist(0, calls);
  }

  Future<void> _compactIfTriggered(String sessionId) async {
    final trigger = compactionTrigger;
    final strategy = compactionStrategy;
    if (trigger == null || strategy == null) {
      return;
    }
    if (!asyncCompaction) {
      await _compact(sessionId, trigger, strategy);
    } else if (_compacting.add(sessionId)) {
      workTracker.track(
        _compact(
          sessionId,
          trigger,
          strategy,
        ).whenComplete(() => _compacting.remove(sessionId)),
      );
    }
  }

  Future<void> _compact(
    String sessionId,
    CompactionTrigger trigger,
    CompactionStrategy strategy,
  ) async {
    try {
      await sessionService.compact(sessionId, trigger, strategy);
    } on Exception catch (error) {
      _log.warning(
        'Compaction failed for session $sessionId; the log is unchanged and '
        'compaction is tried again after the next turn: $error',
      );
    }
  }

  Future<SessionEvent?> _newestConversationEvent(String sessionId) async {
    final events = await sessionService.getEvents(
      sessionId,
      EventFilter.active().withWindow(EventWindow.last(1)),
    );
    for (final event in events.reversed) {
      if (event.hasMessage && event.messageType != MessageType.system) {
        return event;
      }
    }
    return null;
  }
}

/// A session's history as a prompt takes it: the system messages (the
/// stored system prompt, the summaries' synthetic ones) and the
/// conversation. A model's message whose earlier history changed (carried
/// over by a compaction, or kept by a window that cut older events) is
/// marked `AssistantMessage.historyChanged`, so a provider that binds its
/// reasoning to that history (Anthropic) leaves the reasoning out.
///
/// Spring AI (Java): `PromptHistory` (package-private).
final class _PromptHistory {
  _PromptHistory(this.system, this.conversation);

  factory _PromptHistory.of(
    List<SessionEvent> events,
    Message? systemPrompt, {
    bool windowCut = false,
  }) {
    final system = <Message>[?systemPrompt];
    final conversation = <Message>[];
    for (final event in events) {
      if (event.messageType != MessageType.system) {
        conversation.add(switch (event.message) {
          final AssistantMessage message
              when windowCut || event.isCarriedOver =>
            message.withHistoryChanged(),
          final message => message,
        });
      } else if (event.isSynthetic) {
        system.add(event.message);
      }
    }
    return _PromptHistory(system, conversation);
  }

  final List<Message> system;
  final List<Message> conversation;

  static SessionEvent? latestStoredSystemPrompt(List<SessionEvent> events) {
    for (final event in events.reversed) {
      if (!event.isSynthetic && event.messageType == MessageType.system) {
        return event;
      }
    }
    return null;
  }

  static Message? lastUserOrToolResponse(List<Message> messages) {
    for (final message in messages.reversed) {
      if (message is UserMessage || message is ToolResponseMessage) {
        return message;
      }
    }
    return null;
  }

  /// The prompt: the system messages (each text once) first, then the
  /// history the request does not have yet, then the request's messages.
  List<Message> prompt(List<Message> requestMessages, String sessionId) {
    final requestConversation = [
      for (final m in requestMessages)
        if (m is! SystemMessage) m,
    ];
    final missing = conversation.sublist(
      0,
      conversation.length - _overlap(conversation, requestConversation),
    );
    final prompt = [
      ...system,
      ..._withoutOrphanToolMessages(missing, requestConversation, sessionId),
      ...requestMessages,
    ];
    final seen = <String>{};
    final systemMessages = [
      for (final m in prompt)
        if (m is SystemMessage && m.text.trim().isNotEmpty && seen.add(m.text))
          m,
    ];
    return [
      ...systemMessages,
      for (final m in prompt)
        if (m is! SystemMessage) m,
    ];
  }

  static int _overlap(List<Message> history, List<Message> request) {
    if (request.length < 2) {
      return 0;
    }
    for (
      var k = history.length < request.length ? history.length : request.length;
      k > 0;
      k--
    ) {
      final offset = history.length - k;
      var i = 0;
      while (i < k && _sameContent(history[offset + i], request[i])) {
        i++;
      }
      if (i == k) {
        return k;
      }
    }
    return 0;
  }

  static bool _sameContent(Message a, Message b) {
    if (identical(a, b)) {
      return true;
    }
    if (a.messageType != b.messageType || a.text != b.text) {
      return false;
    }
    if (a is AssistantMessage &&
        b is AssistantMessage &&
        !_sameCalls(a.toolCalls, b.toolCalls)) {
      return false;
    }
    if (a is ToolResponseMessage &&
        b is ToolResponseMessage &&
        !_sameResults(a.responses, b.responses)) {
      return false;
    }
    if (a.media.isNotEmpty &&
        b.media.isNotEmpty &&
        !_sameMedia(a.media, b.media)) {
      return false;
    }
    return true;
  }

  static bool _sameCalls(List<ToolCallPart> a, List<ToolCallPart> b) =>
      a.length == b.length &&
      [
        for (var i = 0; i < a.length; i++)
          a[i].id == b[i].id &&
              a[i].name == b[i].name &&
              a[i].arguments == b[i].arguments,
      ].every((same) => same);

  static bool _sameResults(List<ToolResultPart> a, List<ToolResultPart> b) =>
      a.length == b.length &&
      [
        for (var i = 0; i < a.length; i++)
          a[i].id == b[i].id &&
              a[i].name == b[i].name &&
              a[i].result == b[i].result &&
              _sameMedia(a[i].media, b[i].media),
      ].every((same) => same);

  static bool _sameMedia(List<Media> a, List<Media> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      final (x, y) = (a[i], b[i]);
      if (x.mimeType != y.mimeType || x.uri != y.uri) {
        return false;
      }
      final (xb, yb) = (x.bytes, y.bytes);
      if ((xb == null) != (yb == null)) {
        return false;
      }
      if (xb != null && yb != null) {
        if (xb.length != yb.length) {
          return false;
        }
        for (var j = 0; j < xb.length; j++) {
          if (xb[j] != yb[j]) {
            return false;
          }
        }
      }
    }
    return true;
  }

  static List<Message> _withoutOrphanToolMessages(
    List<Message> history,
    List<Message> following,
    String sessionId,
  ) {
    if (!history.any(
      (m) =>
          m is ToolResponseMessage || (m is AssistantMessage && m.hasToolCalls),
    )) {
      return history;
    }
    final all = [...history, ...following];
    final keep = List.filled(history.length, true);
    for (var i = 0; i < history.length; i++) {
      final message = history[i];
      if (message is AssistantMessage && message.hasToolCalls) {
        final unanswered = {for (final call in message.toolCalls) call.id};
        for (var j = i + 1; j < all.length && unanswered.isNotEmpty; j++) {
          final next = all[j];
          if (next is! ToolResponseMessage) {
            break;
          }
          for (final result in next.responses) {
            unanswered.remove(result.id);
          }
        }
        keep[i] = unanswered.isEmpty;
      } else if (message is ToolResponseMessage) {
        var call = i - 1;
        while (call >= 0 && history[call] is ToolResponseMessage) {
          call--;
        }
        final previous = call >= 0 ? history[call] : null;
        keep[i] =
            previous is AssistantMessage &&
            keep[call] &&
            previous.hasToolCalls &&
            _answers(previous, message);
      }
    }
    final kept = [
      for (var i = 0; i < history.length; i++)
        if (keep[i]) history[i],
    ];
    if (kept.length < history.length) {
      _log.warning(
        'Dropped ${history.length - kept.length} tool message(s) without '
        'their counterpart from the prompt of session $sessionId; the log '
        'is unchanged',
      );
    }
    return kept;
  }

  static bool _answers(AssistantMessage call, ToolResponseMessage results) {
    final ids = {for (final c in call.toolCalls) c.id};
    return results.responses.every((r) => ids.contains(r.id));
  }
}
