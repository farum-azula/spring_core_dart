import 'package:spring_boot_starter_ai/src/session/event_filter.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart';

/// Where sessions and their logs are kept: in memory, a database, a
/// store of the application's own.
///
/// A log only grows: events are appended, never changed; a compaction
/// appends a boundary that says what stands in for the events before it.
/// [appendEvents] appends only when the log is still at the version the
/// caller read, so two writers never interleave a compaction.
///
/// Spring AI (Java): `SessionRepository` (2.1).
abstract class SessionRepository {
  /// A repository.
  const SessionRepository();

  /// Stores [session] (its expiry and metadata over a stored one's; the
  /// stored one's log and creation time kept).
  Future<Session> save(Session session);

  /// Stores [session] unless one of its id is there: whether it did.
  Future<bool> saveIfAbsent(Session session);

  /// The session of [sessionId], or `null`.
  Future<Session?> findById(String sessionId);

  /// The sessions whose metadata [name] is [value], oldest first. A
  /// repository may find only the metadata it indexes: the JDBC one, the
  /// principal and `spring.ai.session.repository.jdbc.indexed-attributes`
  /// (another name finds none); the in-memory one, every name.
  Future<List<Session>> findByMetadata(String name, String value);

  /// Removes the session of [sessionId] with its log.
  Future<void> delete(String sessionId);

  /// Removes the sessions that expired before [before]: how many.
  Future<int> deleteExpiredSessions(DateTime before);

  /// Appends [event] to its session's log (once: an id already there is
  /// not appended again).
  Future<void> appendEvent(SessionEvent event);

  /// Appends [events] to the log of [sessionId] when its version is still
  /// [expectedVersion]: whether it did.
  Future<bool> appendEvents(
    String sessionId,
    List<SessionEvent> events,
    int expectedVersion,
  );

  /// The version of the log of [sessionId]: one more with every append.
  Future<int> getEventVersion(String sessionId);

  /// The events of the log of [sessionId] that [filter] keeps, oldest
  /// first.
  Future<List<SessionEvent>> findEvents(String sessionId, EventFilter filter);

  /// The page of [query]'s matches in the log of [sessionId]; a database
  /// may search itself instead of reading the whole log.
  Future<List<SessionEvent>> searchEvents(
    String sessionId,
    EventQuery query,
  ) async => query.apply(await findEvents(sessionId, EventFilter.all()));
}

/// Sessions in memory: for tests and one process; they go with it.
///
/// Spring AI (Java): `InMemorySessionRepository`.
final class InMemorySessionRepository extends SessionRepository {
  /// An empty repository.
  InMemorySessionRepository();

  final _sessions = <String, _SessionData>{};

  @override
  Future<Session> save(Session session) async {
    final existing = _sessions[session.id];
    final saved = existing == null
        ? session
        : Session(
            id: session.id,
            createdAt: existing.session.createdAt,
            expiresAt: session.expiresAt,
            metadata: session.metadata,
          );
    _sessions[session.id] = _SessionData(
      saved,
      existing?.events ?? const [],
      existing?.version ?? 0,
    );
    return saved;
  }

  @override
  Future<bool> saveIfAbsent(Session session) async {
    if (_sessions.containsKey(session.id)) {
      return false;
    }
    _sessions[session.id] = _SessionData(session, const [], 0);
    return true;
  }

  @override
  Future<Session?> findById(String sessionId) async =>
      _sessions[sessionId]?.session;

  @override
  Future<List<Session>> findByMetadata(String name, String value) async => [
    for (final data in _sessions.values)
      if (data.session.metadata.containsKey(name) &&
          '${data.session.metadata[name]}' == value)
        data.session,
  ]..sort(_byCreation);

  static int _byCreation(Session a, Session b) {
    final byTime = a.createdAt.compareTo(b.createdAt);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  }

  @override
  Future<int> deleteExpiredSessions(DateTime before) async {
    final count = _sessions.length;
    _sessions.removeWhere(
      (_, data) => data.session.expiresAt?.isBefore(before) ?? false,
    );
    return count - _sessions.length;
  }

  @override
  Future<void> delete(String sessionId) async => _sessions.remove(sessionId);

  @override
  Future<void> appendEvent(SessionEvent event) async {
    final data = _require(event.sessionId);
    if (data.events.any((e) => e.id == event.id)) {
      return;
    }
    _sessions[event.sessionId] = data.withEvents([...data.events, event]);
  }

  @override
  Future<bool> appendEvents(
    String sessionId,
    List<SessionEvent> events,
    int expectedVersion,
  ) async {
    if (events.isEmpty) {
      throw ArgumentError('events must not be empty');
    }
    final data = _require(sessionId);
    if (data.version != expectedVersion) {
      return false;
    }
    final ids = {for (final e in data.events) e.id};
    for (final event in events) {
      if (event.sessionId != sessionId) {
        throw ArgumentError(
          'Event ${event.id} belongs to session ${event.sessionId}',
        );
      }
      if (!ids.add(event.id)) {
        throw ArgumentError(
          'Event id ${event.id} is already in the log of session $sessionId',
        );
      }
    }
    _sessions[sessionId] = data.withEvents([...data.events, ...events]);
    return true;
  }

  @override
  Future<int> getEventVersion(String sessionId) async =>
      _sessions[sessionId]?.version ?? 0;

  @override
  Future<List<SessionEvent>> findEvents(
    String sessionId,
    EventFilter filter,
  ) async => switch (_sessions[sessionId]) {
    null => const [],
    final data => filter.apply(data.events),
  };

  _SessionData _require(String sessionId) =>
      _sessions[sessionId] ??
      (throw ArgumentError('Session not found: $sessionId'));
}

final class _SessionData {
  const _SessionData(this.session, this.events, this.version);

  final Session session;
  final List<SessionEvent> events;
  final int version;

  _SessionData withEvents(List<SessionEvent> events) =>
      _SessionData(session, List.unmodifiable(events), version + 1);
}
