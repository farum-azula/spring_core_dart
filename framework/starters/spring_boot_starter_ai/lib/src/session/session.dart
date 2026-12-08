import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/model/random_uuid.dart';

export 'package:spring_boot_starter_ai/src/model/random_uuid.dart'
    show randomUuid;

/// A conversation kept between calls: its [id], when it was made and when
/// it expires, and the application's [metadata] (who it is of, which agent).
/// Its messages and other events are in its log ([SessionEvent]s).
///
/// Spring AI (Java): `Session` (2.1; `id`, `createdAt`, `expiresAt`,
/// `metadata`).
final class Session {
  /// The session [id] (not empty), made at [createdAt] (now unless given).
  Session({
    required this.id,
    DateTime? createdAt,
    this.expiresAt,
    Map<String, Object?> metadata = const {},
  }) : createdAt = createdAt ?? DateTime.now().toUtc(),
       metadata = Map.unmodifiable(metadata) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
  }

  /// Its id.
  final String id;

  /// When it was made.
  final DateTime createdAt;

  /// When it expires, or `null` for never.
  final DateTime? expiresAt;

  /// The application's values: [SessionAttributes] and its own.
  final Map<String, Object?> metadata;

  @override
  String toString() => 'Session($id)';
}

/// The well-known [Session.metadata] keys.
///
/// Spring AI (Java): `SessionAttributes`.
abstract final class SessionAttributes {
  /// Who the session is of.
  static const principalName = 'principalName';

  /// The agent that talks in it.
  static const agentName = 'agentName';

  /// The agent's version.
  static const agentVersion = 'agentVersion';

  /// The agent's model.
  static const agentModel = 'agentModel';

  /// The principal of [session], or `null`.
  static String? principalNameOf(Session session) =>
      _text(session, principalName);

  /// The agent of [session], or `null`.
  static String? agentNameOf(Session session) => _text(session, agentName);

  /// The agent's version in [session], or `null`.
  static String? agentVersionOf(Session session) =>
      _text(session, agentVersion);

  /// The agent's model in [session], or `null`.
  static String? agentModelOf(Session session) => _text(session, agentModel);

  static String? _text(Session session, String key) =>
      switch (session.metadata[key]) {
        null => null,
        final value => '$value',
      };
}

/// What a new session is made of: its [id] (a new one when `null`), how
/// long it lives ([timeToLive], the service's default when `null`) and
/// its [metadata].
///
/// Spring AI (Java): `CreateSessionRequest`.
final class CreateSessionRequest {
  /// The request.
  CreateSessionRequest({
    this.id,
    this.timeToLive,
    Map<String, Object?> metadata = const {},
  }) : metadata = Map.unmodifiable(metadata);

  /// The session's id, or `null` for a new one.
  final String? id;

  /// How long it lives, or `null` for the service's default.
  final Duration? timeToLive;

  /// Its metadata.
  final Map<String, Object?> metadata;
}

/// A session of that id is there already.
///
/// Spring AI (Java): `SessionAlreadyExistsException`.
final class SessionAlreadyExistsException extends StateError {
  /// The session [sessionId] is there already.
  SessionAlreadyExistsException(this.sessionId)
    : super('Session already exists: $sessionId');

  /// The session's id.
  final String sessionId;
}

/// The kind of a [SessionEvent]: [message] and [compaction] are known; an
/// application may log its own (`TOOL_APPROVAL`, `HANDOFF`).
///
/// Spring AI (Java): `EventType` (a name of `[A-Z][A-Z0-9_.]*`, at most
/// 64 characters).
final class EventType {
  const EventType._(this.name);

  /// The type of [name]: capitals, digits, `_` and `.`, a capital first,
  /// at most [maxNameLength] characters.
  factory EventType.of(String name) {
    if (!_name.hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'must match ${_name.pattern}');
    }
    if (name.length > maxNameLength) {
      throw ArgumentError.value(
        name,
        'name',
        'is longer than $maxNameLength characters',
      );
    }
    return switch (name) {
      'MESSAGE' => message,
      'COMPACTION' => compaction,
      _ => EventType._(name),
    };
  }

  /// The longest name.
  static const maxNameLength = 64;

  static final _name = RegExp(r'^[A-Z][A-Z0-9_.]*$');

  /// A message of the conversation.
  static const message = EventType._('MESSAGE');

  /// Where the log was compacted: what stands in for the events before.
  static const compaction = EventType._('COMPACTION');

  /// Its name.
  final String name;

  /// Whether an event of this type may carry a message.
  bool get canCarryMessage => this == message;

  @override
  bool operator ==(Object other) => other is EventType && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => name;
}

/// One entry of a session's log: a message, a compaction, or an
/// application's own event, with its [payload] and [metadata].
///
/// Spring AI (Java): `SessionEvent` (`METADATA_SYNTHETIC`,
/// `METADATA_COMPACTION_SOURCE`, `METADATA_COMPACTION_ID`).
final class SessionEvent {
  /// The event of [sessionId]: a [message] for [EventType.message] (the
  /// type unless given), none for a type that cannot carry one.
  SessionEvent({
    required this.sessionId,
    String? id,
    DateTime? timestamp,
    this.type = EventType.message,
    Message? message,
    Map<String, Object?> payload = const {},
    Map<String, Object?> metadata = const {},
  }) : id = id ?? randomUuid(),
       timestamp = timestamp ?? DateTime.now().toUtc(),
       _message = message,
       payload = Map.unmodifiable(payload),
       metadata = Map.unmodifiable(metadata) {
    if (this.id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (sessionId.trim().isEmpty) {
      throw ArgumentError.value(sessionId, 'sessionId', 'must not be empty');
    }
    if (type == EventType.message && message == null) {
      throw ArgumentError('A MESSAGE event needs a message');
    }
    if (!type.canCarryMessage && message != null) {
      throw ArgumentError('A $type event must not carry a message');
    }
  }

  /// The metadata key that marks an event the framework wrote (a summary),
  /// not the conversation.
  static const metadataSynthetic = 'synthetic';

  /// The metadata key of the strategy that wrote a compaction's events.
  static const metadataCompactionSource = 'compactionSource';

  /// The metadata key of the compaction a summary event belongs to.
  static const metadataCompactionId = 'compactionId';

  /// The metadata key that marks, in an active view, an event the newest
  /// compaction carried over (pinned or preserved): the events before it
  /// were replaced or left out after it was written. Never stored.
  static const metadataCarriedOver = 'carriedOver';

  /// Its id, unique in the session's log.
  final String id;

  /// The session's id.
  final String sessionId;

  /// When it happened.
  final DateTime timestamp;

  /// Its type.
  final EventType type;

  final Message? _message;

  /// The type's data (a compaction's boundary, an application's values).
  final Map<String, Object?> payload;

  /// Values about it: [metadataSynthetic], [metadataCompactionSource],
  /// [metadataCompactionId], [metadataCarriedOver] or the application's.
  final Map<String, Object?> metadata;

  /// Whether it carries a message.
  bool get hasMessage => _message != null;

  /// Its message; a [StateError] for an event without one.
  Message get message =>
      _message ??
      (throw StateError(
        'Event $id is a $type event and carries no message',
      ));

  /// Its message's type.
  MessageType get messageType => message.messageType;

  /// Whether the framework wrote it (a summary), not the conversation.
  bool get isSynthetic =>
      '${metadata[metadataSynthetic]}'.toLowerCase() == 'true';

  /// Whether a compaction carried it over ([metadataCarriedOver]): what
  /// came before it changed after it was written.
  bool get isCarriedOver => metadata[metadataCarriedOver] == true;

  /// This event (the same id) marked [metadataCarriedOver].
  SessionEvent carriedOver() => isCarriedOver
      ? this
      : SessionEvent(
          id: id,
          sessionId: sessionId,
          timestamp: timestamp,
          type: type,
          message: _message,
          payload: payload,
          metadata: {...metadata, metadataCarriedOver: true},
        );

  /// Whether it starts a turn: a user's message.
  bool get isTurnStart => type == EventType.message && _message is UserMessage;

  /// Whether its message asks for tool calls.
  bool get hasToolCalls => switch (_message) {
    final AssistantMessage assistant => assistant.hasToolCalls,
    _ => false,
  };

  @override
  bool operator ==(Object other) =>
      other is SessionEvent && other.id == id && other.sessionId == sessionId;

  @override
  int get hashCode => Object.hash(id, sessionId);

  @override
  String toString() => 'SessionEvent($id, $type)';
}
