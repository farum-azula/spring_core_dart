import 'dart:async';
import 'dart:math' as math;

import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_model.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/token_encoding.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/tokenizer.dart';

/// A compaction in a session's log: which events stand in for the log
/// before it ([pinnedEventIds], [summaryEventIds], [preservedEventIds],
/// in that order) and what it saved.
///
/// Spring AI (Java): `CompactionBoundary` (`project`, `newest`, `from`).
final class CompactionBoundary {
  /// The boundary [id].
  CompactionBoundary({
    required this.id,
    List<String> pinnedEventIds = const [],
    List<String> summaryEventIds = const [],
    List<String> preservedEventIds = const [],
    this.coveredEventCount = 0,
    this.tokensEstimatedSaved = 0,
    this.strategy = '',
  }) : pinnedEventIds = List.unmodifiable(pinnedEventIds),
       summaryEventIds = List.unmodifiable(summaryEventIds),
       preservedEventIds = List.unmodifiable(preservedEventIds);

  /// The boundary of a [EventType.compaction] [event].
  factory CompactionBoundary.from(SessionEvent event) {
    if (event.type != EventType.compaction) {
      throw ArgumentError(
        'Event ${event.id} is a ${event.type} event, not a COMPACTION event',
      );
    }
    final payload = event.payload;
    return CompactionBoundary(
      id: event.id,
      pinnedEventIds: _ids(payload[payloadPinned]),
      summaryEventIds: _ids(payload[payloadSummary]),
      preservedEventIds: _ids(payload[payloadPreserved]),
      coveredEventCount: _int(payload[payloadCoveredCount]),
      tokensEstimatedSaved: _int(payload[payloadTokensSaved]),
      strategy: '${payload[payloadStrategy] ?? ''}',
    );
  }

  /// The payload key of the pinned ids.
  static const payloadPinned = 'pinnedEventIds';

  /// The payload key of the summary's ids.
  static const payloadSummary = 'summaryEventIds';

  /// The payload key of the preserved ids.
  static const payloadPreserved = 'preservedEventIds';

  /// The payload key of how many events it covers.
  static const payloadCoveredCount = 'coveredEventCount';

  /// The payload key of the tokens it saved.
  static const payloadTokensSaved = 'tokensEstimatedSaved';

  /// The payload key of the strategy.
  static const payloadStrategy = 'strategy';

  /// The boundary event's id.
  final String id;

  /// The events kept as they were, first (a stored system prompt, a
  /// preamble).
  final List<String> pinnedEventIds;

  /// The summary's events.
  final List<String> summaryEventIds;

  /// The newest events, kept.
  final List<String> preservedEventIds;

  /// How many events the summary stands in for.
  final int coveredEventCount;

  /// The tokens it saved, estimated.
  final int tokensEstimatedSaved;

  /// The strategy's name.
  final String strategy;

  /// The boundary's payload.
  Map<String, Object?> toPayload() => {
    payloadPinned: pinnedEventIds,
    payloadSummary: summaryEventIds,
    payloadPreserved: preservedEventIds,
    payloadCoveredCount: coveredEventCount,
    payloadTokensSaved: tokensEstimatedSaved,
    payloadStrategy: strategy,
  };

  /// The newest boundary of [log], or `null`.
  static CompactionBoundary? newest(List<SessionEvent> log) {
    final index = _newestIndex(log);
    return index < 0 ? null : CompactionBoundary.from(log[index]);
  }

  /// The active view of [log]: what its newest boundary keeps (pinned,
  /// summary, preserved), then every event after the boundary. The pinned
  /// and preserved events are marked [SessionEvent.metadataCarriedOver]
  /// in the view (the log keeps them as they are): what came before them
  /// changed, so a provider's reasoning bound to it must not be sent back
  /// with them.
  static List<SessionEvent> project(List<SessionEvent> log) {
    final index = _newestIndex(log);
    if (index < 0) {
      return List.of(log);
    }
    final boundary = CompactionBoundary.from(log[index]);
    final byId = <String, SessionEvent>{};
    for (final event in log) {
      byId.putIfAbsent(event.id, () => event);
    }
    final placed = <String>{};
    final view = <SessionEvent>[];
    for (final (ids, carriedOver) in [
      (boundary.pinnedEventIds, true),
      (boundary.summaryEventIds, false),
      (boundary.preservedEventIds, true),
    ]) {
      for (final id in ids) {
        if (byId[id] case final event? when placed.add(id)) {
          view.add(carriedOver ? event.carriedOver() : event);
        }
      }
    }
    for (final event in log.skip(index + 1)) {
      if (placed.add(event.id)) {
        view.add(event);
      }
    }
    return List.unmodifiable(view);
  }

  static int _newestIndex(List<SessionEvent> log) =>
      log.lastIndexWhere((e) => e.type == EventType.compaction);

  static List<String> _ids(Object? value) => switch (value) {
    final List<Object?> list => [
      for (final item in list)
        if (item != null) '$item',
    ],
    _ => const [],
  };

  static int _int(Object? value) => switch (value) {
    final num number => number.toInt(),
    _ => 0,
  };
}

/// What a trigger and a strategy are given: the [session], its active
/// view ([events]) and how many turns it has.
///
/// Spring AI (Java): `CompactionRequest`.
final class CompactionRequest {
  /// The request.
  CompactionRequest(
    this.session,
    List<SessionEvent> events,
    this.currentTurnCount,
  ) : events = List.unmodifiable(events);

  /// The request of [session]'s active view [events], its turns counted.
  factory CompactionRequest.of(Session session, List<SessionEvent> events) =>
      CompactionRequest(
        session,
        events,
        events.where((e) => !e.isSynthetic && e.isTurnStart).length,
      );

  /// The session.
  final Session session;

  /// Its active view.
  final List<SessionEvent> events;

  /// Its turns: the users' messages.
  final int currentTurnCount;
}

/// What a strategy did: the events its [summary] stands in for
/// ([coveredEvents]), those kept first ([pinnedEvents]) and last
/// ([preservedEvents]).
///
/// Spring AI (Java): `CompactionResult` (`unchanged()`, `toEvents`).
final class CompactionResult {
  /// The result; each event in one list only, a [summary] only with
  /// covered events.
  CompactionResult({
    List<SessionEvent> coveredEvents = const [],
    List<SessionEvent> pinnedEvents = const [],
    List<SessionEvent> preservedEvents = const [],
    List<Message> summary = const [],
    this.tokensEstimatedSaved = 0,
    this.strategy = '',
  }) : coveredEvents = List.unmodifiable(coveredEvents),
       pinnedEvents = List.unmodifiable(pinnedEvents),
       preservedEvents = List.unmodifiable(preservedEvents),
       summary = List.unmodifiable(summary) {
    if (summary.isNotEmpty && coveredEvents.isEmpty) {
      throw ArgumentError('a summary needs covered events to stand in for');
    }
    final ids = <String>{};
    for (final event in [
      ...coveredEvents,
      ...pinnedEvents,
      ...preservedEvents,
    ]) {
      if (!ids.add(event.id)) {
        throw ArgumentError(
          'Event ${event.id} is covered, pinned or preserved, not two of them',
        );
      }
    }
  }

  /// Nothing changed.
  static final unchanged = CompactionResult();

  /// The events the summary stands in for.
  final List<SessionEvent> coveredEvents;

  /// The events kept first.
  final List<SessionEvent> pinnedEvents;

  /// The events kept last.
  final List<SessionEvent> preservedEvents;

  /// The messages that stand in for [coveredEvents].
  final List<Message> summary;

  /// The tokens saved, estimated.
  final int tokensEstimatedSaved;

  /// The strategy's name.
  final String strategy;

  /// Whether nothing changed.
  bool get isUnchanged => coveredEvents.isEmpty;

  /// How many events are covered.
  int get coveredEventCount => coveredEvents.length;

  /// This result with [since] (events written while it was made) kept
  /// last too.
  CompactionResult withPreserved(List<SessionEvent> since) => since.isEmpty
      ? this
      : CompactionResult(
          coveredEvents: coveredEvents,
          pinnedEvents: pinnedEvents,
          preservedEvents: [...preservedEvents, ...since],
          summary: summary,
          tokensEstimatedSaved: tokensEstimatedSaved,
          strategy: strategy,
        );

  /// The events that record it in the log of [sessionId]: the boundary,
  /// then the summary's messages (synthetic, of the boundary).
  List<SessionEvent> toEvents(String sessionId) {
    if (isUnchanged) {
      return const [];
    }
    final boundaryId = randomUuid();
    final now = DateTime.now().toUtc();
    final summaryEvents = [
      for (final message in summary)
        SessionEvent(
          sessionId: sessionId,
          timestamp: now,
          message: message,
          metadata: {
            SessionEvent.metadataSynthetic: true,
            SessionEvent.metadataCompactionSource: strategy,
            SessionEvent.metadataCompactionId: boundaryId,
          },
        ),
    ];
    final boundary = CompactionBoundary(
      id: boundaryId,
      pinnedEventIds: [for (final e in pinnedEvents) e.id],
      summaryEventIds: [for (final e in summaryEvents) e.id],
      preservedEventIds: [for (final e in preservedEvents) e.id],
      coveredEventCount: coveredEventCount,
      tokensEstimatedSaved: tokensEstimatedSaved,
      strategy: strategy,
    );
    return [
      SessionEvent(
        id: boundaryId,
        sessionId: sessionId,
        timestamp: now,
        type: EventType.compaction,
        payload: boundary.toPayload(),
        metadata: {SessionEvent.metadataCompactionSource: strategy},
      ),
      ...summaryEvents,
    ];
  }
}

/// When a session's log is compacted.
///
/// Spring AI (Java): `CompactionTrigger`.
abstract interface class CompactionTrigger {
  /// Whether [request]'s session is compacted now.
  FutureOr<bool> shouldCompact(CompactionRequest request);
}

/// How a session's log is compacted.
///
/// Spring AI (Java): `CompactionStrategy`.
abstract interface class CompactionStrategy {
  /// The compaction of [request]'s view.
  Future<CompactionResult> compact(CompactionRequest request);
}

/// Writes the messages that stand in for compacted events.
///
/// Spring AI (Java): `CompactionSummarizer`.
abstract interface class CompactionSummarizer {
  /// The summary of [request]; empty when it could not write one.
  Future<List<Message>> summarize(SummaryRequest request);
}

/// What a summarizer is given: the [session], the summary before
/// ([priorSummary]), the events to summarize ([covered]) and those kept
/// after ([preserved]).
///
/// Spring AI (Java): `SummaryRequest`.
final class SummaryRequest {
  /// The request; [covered] is not empty.
  SummaryRequest(
    this.session, {
    required List<SessionEvent> covered,
    List<SessionEvent> priorSummary = const [],
    List<SessionEvent> preserved = const [],
  }) : covered = List.unmodifiable(covered),
       priorSummary = List.unmodifiable(priorSummary),
       preserved = List.unmodifiable(preserved) {
    if (covered.isEmpty) {
      throw ArgumentError('covered must not be empty');
    }
  }

  /// The session.
  final Session session;

  /// The summary before.
  final List<SessionEvent> priorSummary;

  /// The events to summarize.
  final List<SessionEvent> covered;

  /// The events kept after them.
  final List<SessionEvent> preserved;
}

/// Which events a [WindowCompactionStrategy] keeps: the last few, the
/// last turns, or as many as a token budget holds.
///
/// Spring AI (Java): `CompactionWindow` (`lastEvents`, `lastTurns`,
/// `tokenBudget`).
sealed class CompactionWindow {
  const CompactionWindow(this.size);

  /// The last [n] events.
  const factory CompactionWindow.lastEvents(int n) = _LastEvents;

  /// The last [n] turns.
  const factory CompactionWindow.lastTurns(int n) = _LastTurns;

  /// As many of the newest events as [maxTokens] hold.
  const factory CompactionWindow.tokenBudget(int maxTokens) = _TokenBudget;

  /// Its size: events, turns or tokens.
  final int size;
}

final class _LastEvents extends CompactionWindow {
  const _LastEvents(super.size);
}

final class _LastTurns extends CompactionWindow {
  const _LastTurns(super.size);
}

final class _TokenBudget extends CompactionWindow {
  const _TokenBudget(super.size);
}

/// Compacts when one of [triggers] says so.
///
/// Spring AI (Java): `CompositeCompactionTrigger.anyOf`.
final class CompositeCompactionTrigger implements CompactionTrigger {
  /// The trigger of any of [triggers] (not empty).
  CompositeCompactionTrigger.anyOf(List<CompactionTrigger> triggers)
    : triggers = List.unmodifiable(triggers) {
    if (triggers.isEmpty) {
      throw ArgumentError('triggers must not be empty');
    }
  }

  /// The triggers.
  final List<CompactionTrigger> triggers;

  @override
  Future<bool> shouldCompact(CompactionRequest request) async {
    for (final trigger in triggers) {
      if (await trigger.shouldCompact(request)) {
        return true;
      }
    }
    return false;
  }
}

/// Compacts once a session has more than [maxTurns] turns.
///
/// Spring AI (Java): `TurnCountTrigger`.
final class TurnCountTrigger implements CompactionTrigger {
  /// The trigger of [maxTurns] (more than 0).
  TurnCountTrigger(this.maxTurns) {
    if (maxTurns <= 0) {
      throw ArgumentError.value(maxTurns, 'maxTurns', 'must be above 0');
    }
  }

  /// The most turns before a compaction.
  final int maxTurns;

  @override
  bool shouldCompact(CompactionRequest request) =>
      request.currentTurnCount > maxTurns;
}

/// Compacts once the view is [threshold] tokens, counted by
/// [tokenCountEstimator] (stored system prompts but the newest left out):
/// OpenAI's `cl100k_base` unless another is given.
///
/// The encoding's data (about 1 MB) is in the build only of an
/// application that leaves the estimator out: give the
/// `TokenCountEstimator` bean (`spring.ai.tokenizer.encoding`) or another
/// to keep it out.
///
/// Spring AI (Java): `TokenCountTrigger` (jtokkit's `CL100K_BASE` unless
/// given).
final class TokenCountTrigger implements CompactionTrigger {
  /// The trigger of [threshold] tokens (more than 0), counted by
  /// [tokenCountEstimator] (`cl100k_base`'s unless given).
  TokenCountTrigger(this.threshold, [TokenCountEstimator? tokenCountEstimator])
    : tokenCountEstimator =
          tokenCountEstimator ??
          TokenizerTokenCountEstimator(TokenEncoding.cl100kBase) {
    if (threshold <= 0) {
      throw ArgumentError.value(threshold, 'threshold', 'must be above 0');
    }
  }

  /// The tokens that start a compaction.
  final int threshold;

  /// What counts them.
  final TokenCountEstimator tokenCountEstimator;

  @override
  bool shouldCompact(CompactionRequest request) {
    final pinned = WindowCompactionStrategy.latestStoredSystem(request.events);
    var tokens = 0;
    for (final event in request.events) {
      if (!WindowCompactionStrategy.isStoredSystem(event) ||
          pinned.contains(event)) {
        tokens += tokenCountEstimator.estimate(EventText.of(event));
      }
    }
    return tokens >= threshold;
  }
}

/// An event or a message as one line a summarizer or a counter reads:
/// `User: Which notes mention Paris?`, an assistant's text with
/// `[tool calls: findNotes({"query":"Paris"})]` after it (or
/// `Assistant [tool calls: findNotes({"query":"Paris"})]` without text),
/// `Tool [responses: findNotes -> 2 notes]`.
///
/// Spring AI (Java): `EventText`.
abstract final class EventText {
  /// [event]'s line; empty for an event without a message.
  static String of(SessionEvent event) =>
      event.hasMessage ? ofMessage(event.message) : '';

  /// [message]'s line.
  static String ofMessage(Message message) {
    final role = switch (message.messageType) {
      MessageType.user => 'User',
      MessageType.assistant => 'Assistant',
      MessageType.system => 'System',
      MessageType.tool => 'Tool',
    };
    if (message case final AssistantMessage assistant
        when assistant.hasToolCalls) {
      final calls = [
        for (final call in assistant.toolCalls)
          '${call.name}(${call.arguments})',
      ].join(', ');
      return assistant.text.trim().isNotEmpty
          ? '$role: ${assistant.text} [tool calls: $calls]'
          : '$role [tool calls: $calls]';
    }
    if (message case final ToolResponseMessage results) {
      final responses = [
        for (final response in results.responses)
          '${response.name} -> ${response.result}',
      ].join(', ');
      return '$role [responses: $responses]';
    }
    return '$role: ${message.text}';
  }
}

/// Keeps the newest events by [window] (the last 20 unless given) and
/// covers the older ones, cut at a turn's start; a stored system prompt
/// and the messages before the first turn stay pinned. With a
/// [summarizer] the covered events are replaced by its summary;
/// without, they are only left out of the view (the earlier summary
/// stays pinned).
///
/// [tokenCountEstimator] counts for a token budget and the tokens saved:
/// OpenAI's `cl100k_base` unless another is given (its data, about 1 MB,
/// is in the build only of an application that leaves the estimator
/// out).
///
/// ```dart
/// WindowCompactionStrategy lastTenTurns(ChatModel chatModel) =>
///     WindowCompactionStrategy(
///       window: const CompactionWindow.lastTurns(10),
///       summarizer: ChatModelSummarizer(chatModel),
///     );
/// ```
///
/// Spring AI (Java): `WindowCompactionStrategy` (`lastEvents(20)`,
/// `lastTurns`, `tokenBudget`, a summarizer; jtokkit's `CL100K_BASE`
/// unless given).
final class WindowCompactionStrategy implements CompactionStrategy {
  /// The strategy.
  WindowCompactionStrategy({
    this.window = defaultWindow,
    TokenCountEstimator? tokenCountEstimator,
    this.summarizer,
  }) : tokenCountEstimator =
           tokenCountEstimator ??
           TokenizerTokenCountEstimator(TokenEncoding.cl100kBase);

  /// The last 20 events.
  static const defaultWindow = CompactionWindow.lastEvents(20);

  /// The strategy's name in the log.
  static const strategyName = 'window';

  /// What is kept.
  final CompactionWindow window;

  /// What counts tokens.
  final TokenCountEstimator tokenCountEstimator;

  /// What writes the summary, or `null` for none.
  final CompactionSummarizer? summarizer;

  int _tokens(SessionEvent event) =>
      tokenCountEstimator.estimate(EventText.of(event));

  @override
  Future<CompactionResult> compact(CompactionRequest request) async {
    final view = request.events;
    final pinnedSystem = latestStoredSystem(view);
    final priorSummary = [
      for (final e in view)
        if (e.isSynthetic) e,
    ];
    final conversation = [
      for (final e in view)
        if (!e.isSynthetic && !isStoredSystem(e)) e,
    ];
    var firstTurn = 0;
    while (firstTurn < conversation.length &&
        !conversation[firstTurn].isTurnStart) {
      firstTurn++;
    }
    final preamble = conversation.sublist(0, firstTurn);
    final turns = conversation.sublist(firstTurn);
    if (turns.isEmpty) {
      return CompactionResult.unchanged;
    }
    final pinned = [
      ...pinnedSystem,
      ...preamble,
      if (summarizer == null) ...priorSummary,
    ];
    final rawCut = _rawCut(turns, pinned);
    if (rawCut <= 0) {
      return CompactionResult.unchanged;
    }
    var cut = _snapToTurnStart(turns, rawCut);
    if (cut == turns.length) {
      cut = _lastTurnStart(turns);
    }
    if (cut == 0) {
      return CompactionResult.unchanged;
    }
    final covered = turns.sublist(0, cut);
    final preserved = turns.sublist(cut);
    var summary = const <Message>[];
    var summaryTokens = 0;
    if (summarizer case final summarizer?) {
      summary = await summarizer.summarize(
        SummaryRequest(
          request.session,
          covered: covered,
          priorSummary: priorSummary,
          preserved: preserved,
        ),
      );
      if (summary.isEmpty) {
        return CompactionResult.unchanged;
      }
      for (final message in summary) {
        summaryTokens += tokenCountEstimator.estimate(
          EventText.ofMessage(message),
        );
      }
    }
    return _result(view, pinned, preserved.first, summary, summaryTokens);
  }

  int _rawCut(List<SessionEvent> turns, List<SessionEvent> pinned) {
    final size = window.size;
    switch (window) {
      case _LastEvents():
        return math.max(0, turns.length - size);
      case _LastTurns():
        var seen = 0;
        for (var i = turns.length - 1; i >= 0; i--) {
          if (turns[i].isTurnStart && ++seen == size) {
            return i;
          }
        }
        return 0;
      case _TokenBudget():
        final remaining = size - pinned.fold(0, (sum, e) => sum + _tokens(e));
        var used = 0;
        var cut = turns.length;
        for (var i = turns.length - 1; i >= 0; i--) {
          final cost = _tokens(turns[i]);
          if (used + cost > remaining) {
            break;
          }
          used += cost;
          cut = i;
        }
        return cut;
    }
  }

  static int _snapToTurnStart(List<SessionEvent> turns, int index) {
    var i = index;
    while (i < turns.length && !turns[i].isTurnStart) {
      i++;
    }
    return i;
  }

  static int _lastTurnStart(List<SessionEvent> turns) {
    final last = turns.lastIndexWhere((e) => e.isTurnStart);
    return last < 0 ? 0 : last;
  }

  CompactionResult _result(
    List<SessionEvent> view,
    List<SessionEvent> pinned,
    SessionEvent firstPreserved,
    List<Message> summary,
    int summaryTokens,
  ) {
    final pinnedSet = pinned.toSet();
    final preservedFrom = view.indexOf(firstPreserved);
    final covered = <SessionEvent>[];
    final preserved = <SessionEvent>[];
    for (final (i, event) in view.indexed) {
      if (pinnedSet.contains(event)) {
        continue;
      }
      (i < preservedFrom || isStoredSystem(event) ? covered : preserved).add(
        event,
      );
    }
    if (covered.isEmpty) {
      return CompactionResult.unchanged;
    }
    final saved = covered.fold(0, (sum, e) => sum + _tokens(e)) - summaryTokens;
    return CompactionResult(
      coveredEvents: covered,
      pinnedEvents: pinned,
      preservedEvents: preserved,
      summary: summary,
      tokensEstimatedSaved: math.max(0, saved),
      strategy: strategyName,
    );
  }

  /// Whether [event] is a system prompt the conversation stored (not a
  /// summary).
  static bool isStoredSystem(SessionEvent event) =>
      event.hasMessage &&
      !event.isSynthetic &&
      event.messageType == MessageType.system;

  /// The newest stored system prompt of [view], or none.
  static List<SessionEvent> latestStoredSystem(List<SessionEvent> view) {
    for (final event in view.reversed) {
      if (isStoredSystem(event)) {
        return [event];
      }
    }
    return const [];
  }
}

/// A summary written by [chatModel]: the covered events (and the summary
/// before, and the first [overlapSize] events kept, for continuity) in
/// one prompt; the answer stands in as two messages, the user's
/// [shadowPrompt] and the model's summary. A failed or empty answer
/// leaves the log as it is ([onSummarizationFailure] is told).
///
/// Spring AI (Java): `ChatModelSummarizer` (`overlapSize` 2, its system
/// and shadow prompts).
final class ChatModelSummarizer implements CompactionSummarizer {
  /// The summarizer asking [chatModel].
  ChatModelSummarizer(
    this.chatModel, {
    this.chatOptions,
    this.overlapSize = defaultOverlapSize,
    this.systemPrompt = defaultSystemPrompt,
    this.shadowPrompt = defaultShadowPrompt,
    this.eventFormatter = EventText.of,
    this.onSummarizationFailure,
  }) {
    if (overlapSize < 0) {
      throw ArgumentError.value(overlapSize, 'overlapSize', 'must be >= 0');
    }
  }

  /// The events kept after the summary that the model sees too.
  static const defaultOverlapSize = 2;

  /// The user's message before the summary.
  static const defaultShadowPrompt =
      'Summarize the conversation we had so far.';

  /// Spring AI's system prompt.
  static const defaultSystemPrompt =
      'You are a conversation summarizer. Your task is to create a concise '
      'summary of the conversation history provided. The summary will '
      'replace the original events in the context window and must preserve '
      'all key information needed to continue the conversation coherently.\n'
      '\n'
      'Guidelines:\n'
      '- Preserve key facts, decisions, user preferences, and important '
      'outcomes.\n'
      '- Note any unresolved questions or pending actions.\n'
      '- Write in third-person narrative ("The user asked...", "The '
      'assistant explained...").\n'
      '- Be concise but complete. Omit filler and repetition.\n'
      '- If a prior summary is provided, incorporate it naturally — do not '
      'repeat it verbatim.\n';

  static const _log = SpringLog('spring.ai.session');

  /// The model.
  final ChatModel chatModel;

  /// Its options, or `null` for its defaults.
  final ChatOptions? chatOptions;

  /// How many kept events the model sees.
  final int overlapSize;

  /// The system prompt.
  final String systemPrompt;

  /// The user's message before the summary.
  final String shadowPrompt;

  /// How an event is written in the prompt.
  final String Function(SessionEvent event) eventFormatter;

  /// Told when no summary came.
  final void Function(SummaryRequest request)? onSummarizationFailure;

  @override
  Future<List<Message>> summarize(SummaryRequest request) async {
    final overlap = request.preserved.take(overlapSize).toList();
    String? summary;
    try {
      final response = await chatModel.call(
        Prompt([
          SystemMessage(systemPrompt),
          UserMessage(_prompt(request.priorSummary, request.covered, overlap)),
        ], options: chatOptions),
      );
      summary = response.result?.output.text;
    } on Exception catch (error) {
      _log.warning(
        'The summary call failed for session ${request.session.id}; '
        'the view is unchanged: $error',
      );
      return _declined(request);
    }
    if (summary == null || summary.trim().isEmpty) {
      _log.warning(
        'The model returned a blank summary for session '
        '${request.session.id}; the view is unchanged',
      );
      return _declined(request);
    }
    return [UserMessage(shadowPrompt), AssistantMessage.text(summary)];
  }

  List<Message> _declined(SummaryRequest request) {
    onSummarizationFailure?.call(request);
    return const [];
  }

  String _prompt(
    List<SessionEvent> priorSummary,
    List<SessionEvent> covered,
    List<SessionEvent> overlap,
  ) {
    final prompt = StringBuffer();
    if (priorSummary.isNotEmpty) {
      prompt.writeln('=== PRIOR SUMMARY ===');
      for (final event in priorSummary) {
        if (event.hasMessage && event.messageType != MessageType.user) {
          prompt.writeln(event.message.text);
        }
      }
      prompt.writeln();
    }
    prompt.writeln('=== CONVERSATION TO SUMMARIZE ===');
    for (final event in covered) {
      prompt.writeln(eventFormatter(event));
    }
    if (overlap.isNotEmpty) {
      prompt
        ..writeln()
        ..writeln(
          '=== UPCOMING CONTEXT (do not summarize — for continuity only) ===',
        );
      for (final event in overlap) {
        prompt.writeln(eventFormatter(event));
      }
    }
    prompt.write('\nPlease write the summary now:');
    return '$prompt';
  }
}
