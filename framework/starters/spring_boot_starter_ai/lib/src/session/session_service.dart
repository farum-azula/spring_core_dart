import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/session/compaction.dart';
import 'package:spring_boot_starter_ai/src/session/event_filter.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart';
import 'package:spring_boot_starter_ai/src/session/session_repository.dart';

/// Sessions as an application uses them: made, found, their logs read,
/// appended to and compacted.
///
/// Spring AI (Java): `SessionService` (2.1; it replaces the deprecated
/// `ChatMemory`).
abstract class SessionService {
  /// A service.
  const SessionService();

  /// A new session of [request]; a [SessionAlreadyExistsException] when
  /// one of its id is there.
  Future<Session> create(CreateSessionRequest request);

  /// The session of [request]'s id (which it must have), made when it is
  /// not there.
  Future<Session> findOrCreate(CreateSessionRequest request) async {
    final id = request.id;
    if (id == null || id.trim().isEmpty) {
      throw ArgumentError('request must have an id');
    }
    if (await findById(id) case final session?) {
      return session;
    }
    try {
      return await create(request);
    } on SessionAlreadyExistsException {
      return await findById(id) ?? (throw SessionAlreadyExistsException(id));
    }
  }

  /// The session of [sessionId], or `null`.
  Future<Session?> findById(String sessionId);

  /// The sessions whose metadata [name] is [value].
  Future<List<Session>> findByMetadata(String name, String value);

  /// Removes the session of [sessionId].
  Future<void> delete(String sessionId);

  /// Removes the sessions that expired before [before]: how many.
  Future<int> deleteExpiredSessions(DateTime before);

  /// Appends [event] to its session's log.
  Future<void> appendEvent(SessionEvent event);

  /// Appends [message] to the log of [sessionId].
  Future<void> appendMessage(String sessionId, Message message) =>
      appendEvent(SessionEvent(sessionId: sessionId, message: message));

  /// Appends [events] when the log is still at [expectedVersion].
  Future<bool> appendEvents(
    String sessionId,
    List<SessionEvent> events,
    int expectedVersion,
  );

  /// The version of the log of [sessionId].
  Future<int> getEventVersion(String sessionId);

  /// The events of the log of [sessionId] that [filter] keeps (all unless
  /// given).
  Future<List<SessionEvent>> getEvents(
    String sessionId, [
    EventFilter? filter,
  ]);

  /// Every message of the log of [sessionId].
  Future<List<Message>> getMessages(String sessionId) async => [
    for (final event in await getEvents(sessionId))
      if (event.hasMessage) event.message,
  ];

  /// The messages of the active view: what the model is given.
  Future<List<Message>> getActiveMessages(String sessionId) async => [
    for (final event in await getEvents(sessionId, EventFilter.active()))
      event.message,
  ];

  /// The page of [query]'s matches in the log of [sessionId].
  Future<List<SessionEvent>> searchEvents(
    String sessionId,
    EventQuery query,
  ) async => query.apply(await getEvents(sessionId));

  /// Compacts the log of [sessionId] by [strategy] when [trigger] says so.
  Future<CompactionResult> compact(
    String sessionId,
    CompactionTrigger trigger,
    CompactionStrategy strategy,
  );
}

/// Wraps the auto-configured [SessionService]: auditing, encryption, a
/// cache. Each bean of this type wraps it in order.
///
/// Spring AI (Java): `SessionServiceDecorator`.
abstract interface class SessionServiceDecorator {
  /// [service] wrapped.
  SessionService decorate(SessionService service);
}

/// The service on a [SessionRepository]: sessions live [defaultTimeToLive]
/// unless asked; appending a system message is an [ArgumentError] unless
/// [allowSystemMessages] (a system prompt is configuration, given on
/// every request); a compaction that a write overtakes is redone on the
/// new events, at most [maxRebases] times.
///
/// Spring AI (Java): `DefaultSessionService` (`defaultTimeToLive` 60 days,
/// `allowSystemMessages` false).
final class DefaultSessionService extends SessionService {
  /// The service on [sessionRepository].
  const DefaultSessionService(
    this.sessionRepository, {
    this.defaultTimeToLive = const Duration(days: 60),
    this.allowSystemMessages = false,
  });

  /// How often a compaction is redone when the log changed under it.
  static const maxRebases = 2;

  /// Where the sessions are.
  final SessionRepository sessionRepository;

  /// How long a session lives unless asked.
  final Duration defaultTimeToLive;

  /// Whether system messages may be stored.
  final bool allowSystemMessages;

  @override
  Future<Session> create(CreateSessionRequest request) async {
    final now = DateTime.now().toUtc();
    final id = request.id;
    final session = Session(
      id: id == null || id.trim().isEmpty ? randomUuid() : id,
      createdAt: now,
      expiresAt: now.add(request.timeToLive ?? defaultTimeToLive),
      metadata: request.metadata,
    );
    if (!await sessionRepository.saveIfAbsent(session)) {
      throw SessionAlreadyExistsException(session.id);
    }
    return session;
  }

  @override
  Future<Session?> findById(String sessionId) =>
      sessionRepository.findById(sessionId);

  @override
  Future<List<Session>> findByMetadata(String name, String value) =>
      sessionRepository.findByMetadata(name, value);

  @override
  Future<void> delete(String sessionId) => sessionRepository.delete(sessionId);

  @override
  Future<int> deleteExpiredSessions(DateTime before) =>
      sessionRepository.deleteExpiredSessions(before);

  @override
  Future<void> appendEvent(SessionEvent event) {
    _checkSystemMessage(event);
    return sessionRepository.appendEvent(event);
  }

  @override
  Future<bool> appendEvents(
    String sessionId,
    List<SessionEvent> events,
    int expectedVersion,
  ) {
    if (events.isEmpty) {
      throw ArgumentError('events must not be empty');
    }
    events.forEach(_checkSystemMessage);
    return sessionRepository.appendEvents(sessionId, events, expectedVersion);
  }

  @override
  Future<int> getEventVersion(String sessionId) =>
      sessionRepository.getEventVersion(sessionId);

  @override
  Future<List<SessionEvent>> getEvents(
    String sessionId, [
    EventFilter? filter,
  ]) => sessionRepository.findEvents(sessionId, filter ?? EventFilter.all());

  @override
  Future<List<SessionEvent>> searchEvents(
    String sessionId,
    EventQuery query,
  ) => sessionRepository.searchEvents(sessionId, query);

  void _checkSystemMessage(SessionEvent event) {
    if (!allowSystemMessages &&
        event.hasMessage &&
        event.messageType == MessageType.system) {
      throw ArgumentError(
        'Storing a SystemMessage in session ${event.sessionId} is disabled. '
        'System prompts are configuration: give them on every request '
        '(ChatClientBuilder.defaultSystem or system()) and keep '
        'per-session settings in Session.metadata. To store system '
        'messages anyway, set spring.ai.session.allow-system-messages: '
        'true or DefaultSessionService(allowSystemMessages: true).',
      );
    }
  }

  @override
  Future<CompactionResult> compact(
    String sessionId,
    CompactionTrigger trigger,
    CompactionStrategy strategy,
  ) async {
    final session =
        await sessionRepository.findById(sessionId) ??
        (throw ArgumentError('Session not found: $sessionId'));
    var version = await sessionRepository.getEventVersion(session.id);
    final boundary = await _newestBoundaryId(session.id);
    final view = await sessionRepository.findEvents(
      session.id,
      EventFilter.active(),
    );
    final request = CompactionRequest.of(session, view);
    if (!await trigger.shouldCompact(request)) {
      return CompactionResult.unchanged;
    }
    var result = await strategy.compact(request);
    if (result.isUnchanged) {
      return result;
    }
    final seen = {for (final event in view) event.id};
    for (var rebases = 0; ; rebases++) {
      if (await sessionRepository.appendEvents(
        session.id,
        result.toEvents(session.id),
        version,
      )) {
        return result;
      }
      if (rebases == maxRebases) {
        return CompactionResult.unchanged;
      }
      version = await sessionRepository.getEventVersion(session.id);
      if (boundary != await _newestBoundaryId(session.id)) {
        return CompactionResult.unchanged;
      }
      final since = [
        for (final event in await sessionRepository.findEvents(
          session.id,
          EventFilter.active(),
        ))
          if (seen.add(event.id)) event,
      ];
      result = result.withPreserved(since);
    }
  }

  Future<String?> _newestBoundaryId(String sessionId) async {
    final boundaries = await sessionRepository.findEvents(
      sessionId,
      EventFilter(
        eventTypes: {EventType.compaction},
        window: EventWindow.last(1),
      ),
    );
    return boundaries.lastOrNull?.id;
  }
}
