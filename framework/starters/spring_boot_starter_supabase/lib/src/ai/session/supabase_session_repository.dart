import 'dart:convert';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show
        DataIntegrityViolationException,
        DuplicateKeyException,
        InvalidDataAccessResourceUsageException,
        OptimisticLockingFailureException;
import 'package:spring_boot_starter_supabase/src/data/postgrest_answers.dart';
import 'package:spring_boot_starter_supabase/src/http/supabase_http.dart';
import 'package:spring_boot_starter_supabase/src/supabase_credentials.dart';

/// Spring AI's sessions in two tables of the Supabase project, through its
/// REST API: `ai_sessions` (id, creation, expiry, metadata, and the
/// metadata as text in `attributes` for [findByMetadata]) and
/// `ai_session_events` (the log: each event with its session, version and
/// position, its id, and the columns of [SessionEventCodec], the JDBC
/// repository's).
///
/// The version of a log grows by one with every append: [appendEvent]
/// writes one event at the next version, [appendEvents] all of its events
/// at the version after [appendEvents]' `expectedVersion`, positions 0, 1,
/// ..., in one insert. The primary key `(session_id, version, position)`
/// lets one writer have a version: a second insert at it fails as a whole,
/// so [appendEvents] answers `false` with the log as the other writer left
/// it, and [appendEvent] takes the next version again (at most
/// [appendRetries] times, then an [OptimisticLockingFailureException]).
/// An event id is unique in all logs: a replay of one in its own log is
/// ignored, one of another log is refused.
///
/// [findByMetadata] asks the GIN index of `attributes` (`cs`, a JSON
/// containment); [findEvents] reads the log in order and lets
/// [EventFilter.apply] filter and window it. Every read that may be longer
/// than one answer of the REST API ([maxRows], `spring.supabase.db.max-rows`)
/// reads on. Every call is made as the service role (the tables are closed
/// to `anon` and `authenticated`), whoever is signed in.
///
/// The tables come from the application's migration, which
/// `dart run spring_boot_starter_supabase:migrations` writes; the running
/// application creates nothing.
///
/// ```dart
/// final sessions = SupabaseSessionRepository(
///   http: http,
///   credentials: credentials,
/// );
/// final service = DefaultSessionService(sessions);
/// ```
///
/// Spring AI (Java): `JdbcSessionRepository`, here over the REST API of
/// the project.
final class SupabaseSessionRepository extends SessionRepository {
  /// The repository over the REST API of [http], called as the service
  /// role of [credentials]; the tables in [schema] (the project's default
  /// unless given).
  SupabaseSessionRepository({
    required this.http,
    required this.credentials,
    this.schema,
    this.maxRows = 1000,
    this.appendRetries = 3,
    this.codec = const SessionEventCodec(),
  });

  /// The table of the sessions.
  static const sessionsTable = 'ai_sessions';

  /// The table of the events.
  static const eventsTable = 'ai_session_events';

  /// The key of a version: taken by another writer when an insert breaks
  /// it.
  static const versionKey = 'ai_session_events_version_key';

  /// The key of the event ids.
  static const eventIdKey = 'ai_session_events_event_id_key';

  /// The foreign key of the events to their session.
  static const sessionKey = 'ai_session_events_session_id_fkey';

  static const _sessionColumns = 'id,created_at,expires_at,metadata';

  static const _eventColumns =
      'session_id,event_id,event_type,message_type,message_content,payload,'
      'synthetic,metadata,occurred_at';

  /// The client of the project's REST API.
  final SupabaseHttp http;

  /// The credentials whose service role makes the calls.
  final SupabaseCredentials credentials;

  /// The schema of the tables; `null` for the project's default.
  final String? schema;

  /// The most rows of one answer of the REST API: an answer that long is
  /// read on.
  final int maxRows;

  /// How often [appendEvent] takes the next version again when another
  /// writer took the one it read.
  final int appendRetries;

  /// How an event is stored.
  final SessionEventCodec codec;

  @override
  Future<Session> save(Session session) async {
    for (var attempt = 0; ; attempt++) {
      if (await _insertSession(session) case final inserted?) {
        return inserted;
      }
      final rows = await _rows(
        HttpMethod.patch,
        sessionsTable,
        query: [MapEntry('id', 'eq.${session.id}')],
        json: {
          'expires_at': _instant(session.expiresAt),
          'metadata': _metadata(session.metadata),
          'attributes': _attributes(session.metadata),
        },
        prefer: 'return=representation',
      );
      if (rows.isNotEmpty) {
        return _session(rows.single);
      }
      if (attempt > 0) {
        throw OptimisticLockingFailureException(
          'The session ${session.id} was deleted while it was saved',
        );
      }
    }
  }

  @override
  Future<bool> saveIfAbsent(Session session) async =>
      await _insertSession(session) != null;

  // The session inserted, or null when one of its id is there.
  Future<Session?> _insertSession(Session session) async {
    final rows = await _rows(
      HttpMethod.post,
      sessionsTable,
      query: const [MapEntry('on_conflict', 'id')],
      json: [
        {
          'id': session.id,
          'created_at': _instant(session.createdAt),
          'expires_at': _instant(session.expiresAt),
          'metadata': _metadata(session.metadata),
          'attributes': _attributes(session.metadata),
        },
      ],
      prefer: 'resolution=ignore-duplicates,return=representation',
    );
    return rows.isEmpty ? null : _session(rows.single);
  }

  @override
  Future<Session?> findById(String sessionId) async {
    final rows = await _rows(
      HttpMethod.get,
      sessionsTable,
      query: [
        const MapEntry('select', _sessionColumns),
        MapEntry('id', 'eq.$sessionId'),
      ],
    );
    return rows.isEmpty ? null : _session(rows.single);
  }

  @override
  Future<List<Session>> findByMetadata(String name, String value) async {
    final rows = await _readAll(sessionsTable, [
      const MapEntry('select', _sessionColumns),
      MapEntry('attributes', 'cs.${jsonEncode({name: value})}'),
    ], order: 'created_at.asc,id.asc');
    return [
      for (final row in rows)
        if (_session(row) case final session
            when '${session.metadata[name]}' == value)
          session,
    ];
  }

  @override
  Future<void> delete(String sessionId) async {
    await _send(
      HttpMethod.delete,
      sessionsTable,
      query: [MapEntry('id', 'eq.$sessionId')],
      prefer: 'return=minimal',
    );
  }

  @override
  Future<int> deleteExpiredSessions(DateTime before) async {
    final response = await _send(
      HttpMethod.delete,
      sessionsTable,
      query: [MapEntry('expires_at', 'lt.${_instant(before)}')],
      prefer: 'count=exact,return=minimal',
    );
    return PostgrestAnswers.totalOf(response, sessionsTable);
  }

  @override
  Future<void> appendEvent(SessionEvent event) async {
    for (var attempt = 0; attempt <= appendRetries; attempt++) {
      final version = await getEventVersion(event.sessionId);
      try {
        await _insertEvents([_eventRow(event, version + 1, 0)]);
        return;
      } on DuplicateKeyException catch (error) {
        if ('$error'.contains(eventIdKey)) {
          final owner = await _ownerOf(event.id);
          if (owner == event.sessionId) {
            return;
          }
          throw StateError(
            'Event id ${event.id} is already in the log of session $owner',
          );
        }
        if (!'$error'.contains(versionKey)) {
          rethrow;
        }
      } on DataIntegrityViolationException catch (error) {
        _unknownSession(error, event.sessionId);
      }
    }
    throw OptimisticLockingFailureException(
      'Another writer took the next version of the log of session '
      '${event.sessionId} ${appendRetries + 1} times',
    );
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
    final ids = <String>{};
    for (final event in events) {
      if (event.sessionId != sessionId) {
        throw ArgumentError(
          'Event ${event.id} belongs to session ${event.sessionId}',
        );
      }
      if (!ids.add(event.id)) {
        throw ArgumentError('Event id ${event.id} is twice in the batch');
      }
    }
    final version = await getEventVersion(sessionId);
    if (version != expectedVersion) {
      if (version == 0 && await findById(sessionId) == null) {
        throw ArgumentError('Session not found: $sessionId');
      }
      return false;
    }
    try {
      await _insertEvents([
        for (final (position, event) in events.indexed)
          _eventRow(event, version + 1, position),
      ]);
      return true;
    } on DuplicateKeyException catch (error) {
      if ('$error'.contains(versionKey)) {
        return false;
      }
      throw ArgumentError(
        'An event id of the batch is already in a log of session $sessionId '
        'or another one: $error',
      );
    } on DataIntegrityViolationException catch (error) {
      _unknownSession(error, sessionId);
    }
  }

  @override
  Future<int> getEventVersion(String sessionId) async {
    final rows = await _rows(
      HttpMethod.get,
      eventsTable,
      query: [
        const MapEntry('select', 'version'),
        MapEntry('session_id', 'eq.$sessionId'),
        const MapEntry('order', 'version.desc'),
        const MapEntry('limit', '1'),
      ],
    );
    return rows.isEmpty ? 0 : _int(rows.single['version']);
  }

  @override
  Future<List<SessionEvent>> findEvents(
    String sessionId,
    EventFilter filter,
  ) async {
    final rows = await _readAll(eventsTable, [
      const MapEntry('select', _eventColumns),
      MapEntry('session_id', 'eq.$sessionId'),
    ], order: 'version.asc,position.asc');
    return filter.apply([for (final row in rows) _event(row)]);
  }

  Future<String?> _ownerOf(String eventId) async {
    final rows = await _rows(
      HttpMethod.get,
      eventsTable,
      query: [
        const MapEntry('select', 'session_id'),
        MapEntry('event_id', 'eq.$eventId'),
      ],
    );
    return rows.isEmpty ? null : '${rows.first['session_id']}';
  }

  Future<void> _insertEvents(List<Map<String, Object?>> rows) => _send(
    HttpMethod.post,
    eventsTable,
    json: rows,
    prefer: 'return=minimal',
  );

  // The failure of an insert whose session is not there (its foreign
  // key), else [error] itself.
  static Never _unknownSession(
    DataIntegrityViolationException error,
    String sessionId,
  ) {
    if ('$error'.contains(sessionKey)) {
      throw ArgumentError('Session not found: $sessionId');
    }
    throw error;
  }

  // Every row of [table] that [query] selects, in [order], read on past
  // the rows of one answer.
  Future<List<Map<String, Object?>>> _readAll(
    String table,
    List<MapEntry<String, String>> query, {
    required String order,
  }) async {
    final rows = <Map<String, Object?>>[];
    while (true) {
      final page = await _rows(
        HttpMethod.get,
        table,
        query: [
          ...query,
          MapEntry('order', order),
          if (rows.isNotEmpty) MapEntry('offset', '${rows.length}'),
        ],
      );
      rows.addAll(page);
      if (maxRows <= 0 || page.length < maxRows) {
        return rows;
      }
    }
  }

  Future<List<Map<String, Object?>>> _rows(
    HttpMethod method,
    String table, {
    List<MapEntry<String, String>> query = const [],
    Object? json,
    String? prefer,
  }) async {
    final response = await _send(
      method,
      table,
      query: query,
      json: json,
      prefer: prefer,
    );
    if (response.bodyBytes.isEmpty) {
      return const [];
    }
    return PostgrestAnswers.rowsOf(response, table);
  }

  Future<HttpResponse> _send(
    HttpMethod method,
    String table, {
    List<MapEntry<String, String>> query = const [],
    Object? json,
    String? prefer,
  }) async {
    final reads = method == HttpMethod.get || method == HttpMethod.head;
    try {
      return PostgrestAnswers.checked(
        await credentials.asServiceRole(
          () => PostgrestAnswers.guard(
            () => http.send(
              SupabaseService.rest,
              method,
              '/$table',
              query: query,
              headers: {
                (reads ? 'Accept-Profile' : 'Content-Profile'): ?schema,
                'Prefer': ?prefer,
              },
              json: json,
            ),
          ),
        ),
        table,
      );
    } on InvalidDataAccessResourceUsageException catch (error) {
      throw StateError(
        'spring.ai.session.repository.supabase.enabled keeps the sessions '
        'in the tables $sessionsTable and $eventsTable of the project '
        '($error): write the migration with `dart run '
        'spring_boot_starter_supabase:migrations --output '
        'supabase/migrations` and apply it',
      );
    }
  }

  Map<String, Object?> _eventRow(
    SessionEvent event,
    int version,
    int position,
  ) {
    final encoded = codec.encode(event);
    return {
      'session_id': event.sessionId,
      'version': version,
      'position': position,
      'event_id': event.id,
      'event_type': encoded.type.name,
      'message_type': switch (encoded.messageType) {
        final type? => type.name.toUpperCase(),
        null => null,
      },
      'message_content': encoded.text,
      'payload': encoded.payload,
      'synthetic': event.isSynthetic,
      'metadata': _metadata(event.metadata),
      'occurred_at': _instant(event.timestamp),
    };
  }

  SessionEvent _event(Map<String, Object?> row) {
    final messageType = row['message_type'];
    final metadata = {...?_map(row['metadata'])};
    if (row['synthetic'] == true) {
      metadata[SessionEvent.metadataSynthetic] = true;
    }
    return codec.decode(
      EncodedEvent(
        switch (row['event_type']) {
          final String name => EventType.of(name),
          _ => EventType.message,
        },
        messageType is String
            ? MessageType.values.byName(messageType.toLowerCase())
            : null,
        row['message_content'] as String?,
        '${row['payload'] ?? ''}',
      ),
      id: '${row['event_id']}',
      sessionId: '${row['session_id']}',
      timestamp: _time(row['occurred_at'])!,
      metadata: metadata,
    );
  }

  Session _session(Map<String, Object?> row) => Session(
    id: '${row['id']}',
    createdAt: _time(row['created_at']),
    expiresAt: _time(row['expires_at']),
    metadata: _map(row['metadata']) ?? const {},
  );

  // The metadata as JSON, checked by the codec (a value that is no JSON
  // is a StateError).
  Object? _metadata(Map<String, Object?> metadata) =>
      jsonDecode(codec.toJson(metadata));

  // The metadata values as text, which findByMetadata compares; a value
  // that is null is not indexed.
  static Map<String, String> _attributes(Map<String, Object?> metadata) => {
    for (final MapEntry(:key, :value) in metadata.entries)
      if (value != null) key: '$value',
  };

  static String? _instant(DateTime? time) => time?.toUtc().toIso8601String();

  static DateTime? _time(Object? value) => switch (value) {
    final String text => DateTime.parse(text).toUtc(),
    _ => null,
  };

  static Map<String, Object?>? _map(Object? value) => switch (value) {
    final Map<String, Object?> map => map,
    final String text when text.isNotEmpty => switch (jsonDecode(text)) {
      final Map<String, Object?> map => map,
      _ => null,
    },
    _ => null,
  };

  static int _int(Object? value) => switch (value) {
    final int value => value,
    final num value => value.toInt(),
    _ => int.parse('$value'),
  };

  @override
  String toString() => 'SupabaseSessionRepository($sessionsTable)';
}
