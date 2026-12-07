import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ClassType, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/session/compaction.dart';
import 'package:spring_boot_starter_ai/src/session/event_filter.dart';
import 'package:spring_boot_starter_ai/src/session/jdbc/jdbc_session_repository_dialect.dart';
import 'package:spring_boot_starter_ai/src/session/jdbc/jdbc_session_repository_schema_initializer.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart';
import 'package:spring_boot_starter_ai/src/session/session_event_codec.dart';
import 'package:spring_boot_starter_ai/src/session/session_repository.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show
        DataSource,
        DataSourceTransactionManager,
        DuplicateKeyException,
        JdbcRow,
        JdbcTemplate,
        PlatformTransactionManager,
        TransactionTemplate;

/// The [SessionRepository] on a SQL database, PostgreSQL or SQLite:
/// `AI_SESSION` (id, expiry, metadata JSON, event version),
/// `AI_SESSION_INDEX` (the indexed metadata attributes, one row each) and
/// `AI_SESSION_EVENT` (the log, ordered by the database's `seq`).
///
/// On every save the metadata entries whose keys are [indexedAttributes]
/// (the principal always) are copied into `AI_SESSION_INDEX`, on the first
/// [maxIndexedValueLength] characters of the value, and [findByMetadata]
/// is one query over that table, the whole value checked on the sessions
/// it returns. An event is stored in the columns [SessionEventCodec]
/// gives: the event type, the message type, the message's text (a column
/// of its own, which a search reads) and a JSON payload.
///
/// `event_version` grows with every [appendEvent] that appends and every
/// [appendEvents] that succeeds, which claims the version (an `UPDATE`
/// whose `WHERE` names the version it expects) before it inserts.
/// [appendEvent] looks the event's id up under that row's lock before it
/// inserts, so a replay does nothing instead of failing on the key. A read
/// of the active view selects the newest `COMPACTION` row, reads the rows
/// it names and every row from it on, and lets [EventFilter.apply] order,
/// filter and window them. Every change runs in a transaction of the data
/// source's manager.
///
/// ```dart
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
/// import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
///     show DataSource;
///
/// @Configuration()
/// class SessionStore {
///   @Bean()
///   SessionRepository sessionRepository(DataSource dataSource) =>
///       JdbcSessionRepository(
///         dataSource,
///         indexedAttributes: {SessionAttributes.agentName},
///       );
/// }
/// ```
///
/// Spring AI (Java): `JdbcSessionRepository` (its builder's `dataSource`,
/// `jdbcTemplate`, `dialect`, `transactionManager`, `indexedAttributes`).
final class JdbcSessionRepository extends SessionRepository {
  /// The repository on [dataSource], through [jdbcTemplate] and
  /// [transactionManager] (new ones on [dataSource] unless given), with
  /// the statements of [dialect] (the database's unless given). Before its
  /// first statement it waits for [schemaInitializer], when given.
  JdbcSessionRepository(
    this.dataSource, {
    JdbcTemplate? jdbcTemplate,
    PlatformTransactionManager? transactionManager,
    JdbcSessionRepositoryDialect? dialect,
    Set<String> indexedAttributes = const {},
    this.codec = const SessionEventCodec(),
    this.schemaInitializer,
  }) : _jdbc = jdbcTemplate ?? JdbcTemplate(dataSource),
       _transactions = TransactionTemplate(
         transactionManager ?? DataSourceTransactionManager(dataSource),
       ),
       dialect = dialect ?? JdbcSessionRepositoryDialect.from(dataSource),
       indexedAttributes = Set.unmodifiable({
         ...defaultIndexedAttributes,
         ...indexedAttributes,
       });

  /// The metadata keys every repository indexes: the principal.
  static const Set<String> defaultIndexedAttributes = {
    SessionAttributes.principalName,
  };

  /// The characters of a metadata value an index row holds; values that
  /// share them are told apart by [findByMetadata] on the whole value.
  static const maxIndexedValueLength = 512;

  /// The most ids bound to one `IN` list; longer lists are split.
  static const maxInListSize = 1000;

  static const _log = SpringLog('spring.ai.session.jdbc');

  static const _selectSessionColumns =
      'SELECT s.id, s.created_at, s.expires_at, s.metadata, s.event_version '
      'FROM AI_SESSION s';

  static const _selectSessionById = '$_selectSessionColumns WHERE s.id = ?';

  static const _selectSessionsByIndex =
      '$_selectSessionColumns '
      'JOIN AI_SESSION_INDEX i ON i.session_id = s.id '
      'WHERE i.attr_name = ? AND i.attr_value = ? ORDER BY s.created_at, s.id';

  static const _deleteSessionIndex =
      'DELETE FROM AI_SESSION_INDEX WHERE session_id = ?';

  static const _insertSessionIndex =
      'INSERT INTO AI_SESSION_INDEX (session_id, attr_name, attr_value) '
      'VALUES (?, ?, ?)';

  static const _selectExpiredSessionIds =
      'SELECT id FROM AI_SESSION WHERE expires_at IS NOT NULL '
      'AND expires_at < ?';

  static const _deleteExpiredSession =
      'DELETE FROM AI_SESSION WHERE id = ? AND expires_at IS NOT NULL '
      'AND expires_at < ?';

  static const _decrementEventVersion =
      'UPDATE AI_SESSION SET event_version = event_version - 1 WHERE id = ?';

  static const _deleteSession = 'DELETE FROM AI_SESSION WHERE id = ?';

  static const _insertEvent =
      'INSERT INTO AI_SESSION_EVENT (id, session_id, timestamp, event_type, '
      'message_type, message_content, payload, synthetic, metadata) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)';

  static const _incrementEventVersion =
      'UPDATE AI_SESSION SET event_version = event_version + 1 WHERE id = ?';

  static const _casIncrementEventVersion =
      'UPDATE AI_SESSION SET event_version = event_version + 1 '
      'WHERE id = ? AND event_version = ?';

  static const _getEventVersion =
      'SELECT event_version FROM AI_SESSION WHERE id = ?';

  static const _selectEventSessionId =
      'SELECT session_id FROM AI_SESSION_EVENT WHERE id = ?';

  static const _selectNewestBoundary =
      'SELECT e.seq, e.payload FROM AI_SESSION_EVENT e '
      'WHERE e.session_id = ? AND e.event_type = ? ORDER BY e.seq DESC ';

  static const _selectEventsBase =
      'SELECT e.id, e.session_id, e.timestamp, e.event_type, e.message_type, '
      'e.message_content, e.payload, e.synthetic, e.metadata, e.seq '
      'FROM AI_SESSION_EVENT e WHERE e.session_id = ? ';

  /// The database.
  final DataSource dataSource;

  /// The database's statements.
  final JdbcSessionRepositoryDialect dialect;

  /// The metadata keys indexed for [findByMetadata].
  final Set<String> indexedAttributes;

  /// How events and metadata are stored.
  final SessionEventCodec codec;

  /// What creates the tables first, or `null`.
  final JdbcSessionRepositorySchemaInitializer? schemaInitializer;

  final JdbcTemplate _jdbc;
  final TransactionTemplate _transactions;

  Future<void> _ready() async {
    await schemaInitializer?.ready;
  }

  // ------------------------------------------------------------ sessions

  @override
  Future<Session> save(Session session) async {
    await _ready();
    await _transactions.executeWithoutResult((_) async {
      await _jdbc.update(dialect.upsertSessionSql, _sessionRow(session));
      await _jdbc.update(_deleteSessionIndex, [session.id]);
      await _insertIndexRows(session);
    });
    return await findById(session.id) ??
        (throw StateError('Session vanished after save: ${session.id}'));
  }

  @override
  Future<bool> saveIfAbsent(Session session) async {
    await _ready();
    return await _transactions.execute((_) async {
      try {
        final inserted = await _jdbc.update(
          dialect.insertSessionIfAbsentSql,
          _sessionRow(session),
        );
        if (inserted != 1) {
          return false;
        }
      } on DuplicateKeyException {
        return false;
      }
      await _insertIndexRows(session);
      return true;
    });
  }

  List<Object?> _sessionRow(Session session) => [
    session.id,
    dialect.instant(session.createdAt),
    switch (session.expiresAt) {
      final expires? => dialect.instant(expires),
      null => null,
    },
    codec.toJson(session.metadata),
  ];

  Future<void> _insertIndexRows(Session session) async {
    for (final name in indexedAttributes) {
      if (session.metadata[name] case final value?) {
        await _jdbc.update(_insertSessionIndex, [
          session.id,
          name,
          _indexValue('$value'),
        ]);
      }
    }
  }

  static String _indexValue(String value) {
    if (value.length <= maxIndexedValueLength) {
      return value;
    }
    final last = value.codeUnitAt(maxIndexedValueLength - 1);
    final highSurrogate = last >= 0xD800 && last <= 0xDBFF;
    return value.substring(
      0,
      highSurrogate ? maxIndexedValueLength - 1 : maxIndexedValueLength,
    );
  }

  @override
  Future<Session?> findById(String sessionId) async {
    await _ready();
    final sessions = await _jdbc.query(_selectSessionById, [
      sessionId,
    ], _session);
    return sessions.firstOrNull;
  }

  @override
  Future<List<Session>> findByMetadata(String name, String value) async {
    await _ready();
    final candidates = await _jdbc.query(_selectSessionsByIndex, [
      name,
      _indexValue(value),
    ], _session);
    return [
      for (final session in candidates)
        if ('${session.metadata[name]}' == value) session,
    ];
  }

  @override
  Future<int> deleteExpiredSessions(DateTime before) async {
    await _ready();
    final cutoff = dialect.instant(before);
    var deleted = 0;
    for (final id in await _jdbc.queryForList<String>(
      _selectExpiredSessionIds,
      [cutoff],
    )) {
      deleted += await _jdbc.update(_deleteExpiredSession, [id, cutoff]);
    }
    return deleted;
  }

  @override
  Future<void> delete(String sessionId) async {
    await _ready();
    await _jdbc.update(_deleteSession, [sessionId]);
  }

  // ----------------------------------------------------------- the log

  @override
  Future<void> appendEvent(SessionEvent event) async {
    await _ready();
    final sessionId = event.sessionId;
    try {
      await _transactions.executeWithoutResult((_) async {
        // The version first: the UPDATE locks the session's row, so the
        // event's seq comes after every append of the session in flight.
        if (await _jdbc.update(_incrementEventVersion, [sessionId]) == 0) {
          throw ArgumentError('Session not found: $sessionId');
        }
        final owner = await _jdbc.queryForList<String>(
          _selectEventSessionId,
          [event.id],
        );
        if (owner.isNotEmpty) {
          if (owner.first != sessionId) {
            throw _usedByAnother(event.id);
          }
          await _jdbc.update(_decrementEventVersion, [sessionId]);
          _log.debug(
            'appendEvent: event ${event.id} already exists for session '
            '$sessionId; idempotent replay',
          );
          return;
        }
        await _jdbc.update(_insertEvent, _eventRow(event));
      });
    } on DuplicateKeyException {
      final owner = await _jdbc.queryForList<String>(_selectEventSessionId, [
        event.id,
      ]);
      if (owner.isNotEmpty && owner.first != sessionId) {
        throw _usedByAnother(event.id);
      }
      rethrow;
    }
  }

  static StateError _usedByAnother(String eventId) => StateError(
    "Event id '$eventId' is already used by another session; event ids "
    'must be unique across sessions',
  );

  @override
  Future<bool> appendEvents(
    String sessionId,
    List<SessionEvent> events,
    int expectedVersion,
  ) async {
    if (events.isEmpty) {
      throw ArgumentError('events must not be empty');
    }
    final batchIds = <String>{};
    for (final event in events) {
      if (event.sessionId != sessionId) {
        throw ArgumentError(
          "Event '${event.id}' belongs to session '${event.sessionId}'",
        );
      }
      if (!batchIds.add(event.id)) {
        throw ArgumentError(
          "Event id '${event.id}' appears twice in the batch",
        );
      }
    }
    await _ready();
    return await _transactions.execute((_) async {
      final claimed = await _jdbc.update(_casIncrementEventVersion, [
        sessionId,
        expectedVersion,
      ]);
      if (claimed == 0) {
        final version = await _jdbc.queryForList<int>(_getEventVersion, [
          sessionId,
        ]);
        if (version.isEmpty) {
          throw ArgumentError('Session not found: $sessionId');
        }
        return false;
      }
      for (final ids in _chunks([for (final event in events) event.id])) {
        final taken = await _jdbc.queryForList<String>(
          'SELECT id FROM AI_SESSION_EVENT WHERE id IN '
          '(${_placeholders(ids.length)})',
          ids,
        );
        if (taken.isNotEmpty) {
          throw ArgumentError(
            "Event id '${taken.first}' is already in the log",
          );
        }
      }
      await _jdbc.batchUpdate(_insertEvent, [
        for (final event in events) _eventRow(event),
      ]);
      return true;
    });
  }

  @override
  Future<int> getEventVersion(String sessionId) async {
    await _ready();
    final version = await _jdbc.queryForList<int>(_getEventVersion, [
      sessionId,
    ]);
    return version.firstOrNull ?? 0;
  }

  @override
  Future<List<SessionEvent>> findEvents(
    String sessionId,
    EventFilter filter,
  ) async {
    await _ready();
    return filter.activeView
        ? await _findActiveView(sessionId, filter)
        : await _findFiltered(sessionId, filter);
  }

  // The rows the newest boundary names (pinned, summary, preserved) and
  // every row from the boundary on, in log order; [EventFilter.apply]
  // projects them into the view's order, filters and windows them.
  Future<List<SessionEvent>> _findActiveView(
    String sessionId,
    EventFilter filter,
  ) async {
    final boundaries = await _jdbc.queryForMaps(
      '$_selectNewestBoundary${dialect.limitClause}',
      [sessionId, EventType.compaction.name, 1],
    );
    final sql = StringBuffer(_selectEventsBase);
    final params = <Object?>[sessionId];
    var named = const <List<String>>[];
    var boundarySeq = 0;
    if (boundaries.firstOrNull case final boundary?) {
      boundarySeq = _int(boundary['seq']);
      final payload = codec.fromJsonMap('${boundary['payload']}');
      named = _chunks([
        ...{
          for (final key in [
            CompactionBoundary.payloadPinned,
            CompactionBoundary.payloadSummary,
            CompactionBoundary.payloadPreserved,
          ])
            if (payload[key] case final List<Object?> ids)
              for (final id in ids) '$id',
        },
      ]);
      sql.write('AND (e.seq >= ? ');
      params.add(boundarySeq);
      if (named.isNotEmpty) {
        sql.write('OR e.id IN (${_placeholders(named.first.length)}) ');
        params.addAll(named.first);
      }
      sql.write(') ');
    }
    sql.write('ORDER BY e.seq');
    final rows = await _jdbc.query('$sql', params, _sequenced);
    if (named.length > 1) {
      for (final ids in named.skip(1)) {
        rows.addAll(
          await _jdbc.query(
            '${_selectEventsBase}AND e.seq < ? '
            'AND e.id IN (${_placeholders(ids.length)})',
            [sessionId, boundarySeq, ...ids],
            _sequenced,
          ),
        );
      }
      rows.sort((a, b) => a.$1.compareTo(b.$1));
    }
    return filter.apply([for (final (_, event) in rows) event]);
  }

  /// The page of [query]'s matches, searched by the database: a predicate
  /// for each keyword on the message's text, the limit of the page and
  /// those before it.
  @override
  Future<List<SessionEvent>> searchEvents(
    String sessionId,
    EventQuery query,
  ) async {
    await _ready();
    final sql = StringBuffer(_selectEventsBase)
      ..write('AND e.event_type = ? AND e.synthetic = ? ');
    final params = <Object?>[sessionId, EventType.message.name, false];
    if (query.messageTypes case final types?) {
      sql.write('AND e.message_type IN (${_placeholders(types.length)}) ');
      params.addAll(types.map(_messageTypeName));
    }
    if (query.since case final since?) {
      sql.write('AND e.timestamp >= ? ');
      params.add(dialect.instant(since));
    }
    final operator = query.matchMode == MatchMode.all ? ' AND ' : ' OR ';
    sql
      ..write('AND (')
      ..write(
        List.filled(query.keywords.length, dialect.keywordPredicate).join(
          operator,
        ),
      )
      ..write(') ORDER BY e.seq ${dialect.limitClause}');
    params
      ..addAll(query.keywords.map(dialect.toKeywordParameter))
      ..add(query.limit);
    return query.pageOf(await _jdbc.query('$sql', params, _event));
  }

  // The filter as one query: its criteria as WHERE clauses, a last window
  // as ORDER BY seq DESC and the limit, turned back to log order and
  // moved back to its turn's start with one more query.
  Future<List<SessionEvent>> _findFiltered(
    String sessionId,
    EventFilter filter,
  ) async {
    final sql = StringBuffer(_selectEventsBase);
    final params = <Object?>[sessionId];
    _appendCriteria(sql, params, filter, 'e');
    final window = filter.window;
    if (window is LastEvents) {
      sql.write('ORDER BY e.seq DESC ${dialect.limitClause}');
      params.add(window.n);
    } else {
      sql.write('ORDER BY e.seq');
    }
    final events = await _jdbc.query('$sql', params, _event);
    if (window is! LastEvents) {
      return List.unmodifiable(events);
    }
    return List.unmodifiable(
      await _extendToTurnStart(sessionId, filter, window, events.reversed),
    );
  }

  // The rest of the turn a last window cut into, so that it starts at a
  // user's message; asked only when it can matter: the window is full,
  // its oldest event starts no turn, and the filter lets users' messages
  // through.
  Future<List<SessionEvent>> _extendToTurnStart(
    String sessionId,
    EventFilter filter,
    LastEvents window,
    Iterable<SessionEvent> newestLast,
  ) async {
    final events = newestLast.toList();
    final usersHidden =
        !(filter.messageTypes?.contains(MessageType.user) ?? true) ||
        !(filter.eventTypes?.contains(EventType.message) ?? true);
    if (events.length < window.n || events.first.isTurnStart || usersHidden) {
      return events;
    }
    final first = events.first.id;
    final sql = StringBuffer(_selectEventsBase);
    final params = <Object?>[sessionId];
    _appendCriteria(sql, params, filter, 'e');
    sql
      ..write(
        'AND e.seq < (SELECT w.seq FROM AI_SESSION_EVENT w '
        'WHERE w.id = ? AND w.session_id = ?) ',
      )
      ..write(
        'AND e.seq >= (SELECT MAX(u.seq) FROM AI_SESSION_EVENT u '
        'WHERE u.session_id = ? AND u.event_type = ? AND u.message_type = ? ',
      )
      ..write(
        'AND u.seq < (SELECT w.seq FROM AI_SESSION_EVENT w '
        'WHERE w.id = ? AND w.session_id = ?) ',
      );
    params.addAll([
      first,
      sessionId,
      sessionId,
      EventType.message.name,
      _messageTypeName(MessageType.user),
      first,
      sessionId,
    ]);
    _appendCriteria(sql, params, filter, 'u');
    sql.write(') ORDER BY e.seq');
    final head = await _jdbc.query('$sql', params, _event);
    return head.isEmpty ? events : [...head, ...events];
  }

  static void _appendCriteria(
    StringBuffer sql,
    List<Object?> params,
    EventFilter filter,
    String alias,
  ) {
    if (filter.eventTypes case final types?) {
      sql.write(
        'AND $alias.event_type IN (${_placeholders(types.length)}) ',
      );
      params.addAll(types.map((type) => type.name));
    }
    if (filter.messageTypes case final types?) {
      sql.write(
        'AND $alias.message_type IN (${_placeholders(types.length)}) ',
      );
      params.addAll(types.map(_messageTypeName));
    }
    if (filter.excludeSynthetic) {
      sql.write('AND $alias.synthetic = ? ');
      params.add(false);
    }
  }

  // ------------------------------------------------------------- rows

  List<Object?> _eventRow(SessionEvent event) {
    final encoded = codec.encode(event);
    return [
      event.id,
      event.sessionId,
      dialect.instant(event.timestamp),
      encoded.type.name,
      switch (encoded.messageType) {
        final type? => _messageTypeName(type),
        null => null,
      },
      encoded.text,
      encoded.payload,
      event.isSynthetic,
      codec.toJson(event.metadata),
    ];
  }

  Session _session(JdbcRow row) => Session(
    id: '${row['id']}',
    createdAt: _instant(row['created_at']),
    expiresAt: switch (row['expires_at']) {
      null => null,
      final value => _instant(value),
    },
    metadata: codec.fromJsonMap('${row['metadata']}'),
  );

  (int, SessionEvent) _sequenced(JdbcRow row) => (
    _int(row['seq']),
    _event(row),
  );

  SessionEvent _event(JdbcRow row) {
    final messageType = row['message_type'];
    final metadata = {...codec.fromJsonMap('${row['metadata']}')};
    if (_bool(row['synthetic'])) {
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
      id: '${row['id']}',
      sessionId: '${row['session_id']}',
      timestamp: _instant(row['timestamp']),
      metadata: metadata,
    );
  }

  DateTime _instant(Object? value) => switch (dataSource.dialect.fromDatabase(
    value,
    const ClassType<DateTime>(),
  )) {
    final DateTime instant => instant.toUtc(),
    final other => throw StateError('Not an instant: $other'),
  };

  bool _bool(Object? value) =>
      dataSource.dialect.fromDatabase(value, const ClassType<bool>()) == true;

  static int _int(Object? value) => switch (value) {
    final int value => value,
    final num value => value.toInt(),
    _ => int.parse('$value'),
  };

  static String _messageTypeName(MessageType type) => type.name.toUpperCase();

  static List<List<String>> _chunks(List<String> ids) => [
    for (var from = 0; from < ids.length; from += maxInListSize)
      ids.sublist(
        from,
        from + maxInListSize < ids.length ? from + maxInListSize : ids.length,
      ),
  ];

  static String _placeholders(int n) => List.filled(n, '?').join(',');
}
