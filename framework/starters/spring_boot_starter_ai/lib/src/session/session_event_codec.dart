import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show SpringLog;
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/session/session.dart';

/// A [SessionEvent] as a store keeps it: its [type], the [messageType] and
/// [text] of its message (when it carries one; the text is a field of its
/// own so a store can search it), and the JSON [payload].
///
/// Spring AI (Java): `SessionEventCodec.EncodedEvent`.
final class EncodedEvent {
  /// The encoded event.
  const EncodedEvent(this.type, this.messageType, this.text, this.payload);

  /// The event's type.
  final EventType type;

  /// Its message's type, or `null` when it carries none.
  final MessageType? messageType;

  /// Its message's text, or `null` when it carries none.
  final String? text;

  /// The JSON payload: the message's parts, metadata and the event's own
  /// payload for an event with a message, else the event's payload. Never
  /// `null`.
  final String payload;
}

/// Turns a [SessionEvent] into what a store keeps ([EncodedEvent]) and
/// back, for every repository that stores events as columns or fields.
///
/// The payload of an event with a message is its ordered parts (`text`,
/// `reasoning`, `tool_call`, `tool_result`, `media` with its bytes in
/// base64, `unknown`, as Spring AI names them), its metadata and the
/// event's own payload, so files, tool calls, tool results (their text,
/// and their `content` parts when they hold files) and signed reasoning
/// survive a round trip. Any other event's payload is its own.
/// [toJson] and [fromJsonMap] write and read the metadata of sessions and
/// events.
///
/// Spring AI (Java): `SessionEventCodec`.
final class SessionEventCodec {
  /// The codec.
  const SessionEventCodec();

  static const _log = SpringLog('spring.ai.session');

  /// The stored form of [event]. Throws a [StateError] when the payload of
  /// an event without a message is not JSON.
  EncodedEvent encode(SessionEvent event) {
    if (!event.hasMessage) {
      return EncodedEvent(event.type, null, null, toJson(event.payload));
    }
    final message = event.message;
    return EncodedEvent(
      event.type,
      message.messageType,
      message.text,
      _messageBody(message, event.payload),
    );
  }

  /// The event of [encoded] with its [id], [sessionId], [timestamp] and
  /// [metadata]. A payload that cannot be read is logged and taken as
  /// empty, so a damaged row still gives an event.
  SessionEvent decode(
    EncodedEvent encoded, {
    required String id,
    required String sessionId,
    required DateTime timestamp,
    Map<String, Object?> metadata = const {},
  }) {
    final messageType = encoded.messageType;
    if (!encoded.type.canCarryMessage || messageType == null) {
      return SessionEvent(
        id: id,
        sessionId: sessionId,
        timestamp: timestamp,
        type: encoded.type,
        payload: fromJsonMap(encoded.payload),
        metadata: metadata,
      );
    }
    final body = _parse(encoded.payload);
    return SessionEvent(
      id: id,
      sessionId: sessionId,
      timestamp: timestamp,
      type: encoded.type,
      message: _message(messageType, encoded.text ?? '', body),
      payload: _map(body['payload']),
      metadata: metadata,
    );
  }

  /// [value] (a metadata map) as JSON. Throws a [StateError] for a value
  /// that is not JSON.
  String toJson(Object? value) {
    try {
      return jsonEncode(value);
    } on JsonUnsupportedObjectError catch (error) {
      throw StateError('Failed to serialize value to JSON: $error');
    }
  }

  /// The JSON object [json] as a map; blank or damaged JSON is an empty
  /// map (logged).
  Map<String, Object?> fromJsonMap(String json) {
    if (json.trim().isEmpty) {
      return const {};
    }
    try {
      return _map(jsonDecode(json));
    } on FormatException catch (error) {
      _log.warning(
        'Failed to deserialize JSON object; returning empty map',
        error: error,
      );
      return const {};
    }
  }

  // The parts and metadata of a message: metadata a model attached may
  // not be JSON, and then the parts are stored without it.
  String _messageBody(Message message, Map<String, Object?> payload) {
    final parts = [for (final part in message.parts) _part(part)];
    try {
      return jsonEncode({
        'parts': parts,
        'metadata': message.metadata,
        'payload': payload,
      });
    } on JsonUnsupportedObjectError catch (error) {
      _log.warning(
        'Message metadata is not JSON-serializable; storing the message '
        'without it',
        error: error,
      );
      return toJson({
        'parts': parts,
        'metadata': const <String, Object?>{},
        'payload': payload,
      });
    }
  }

  Map<String, Object?> _parse(String json) {
    if (json.trim().isEmpty) {
      return const {};
    }
    try {
      return _map(jsonDecode(json));
    } on FormatException catch (error) {
      _log.warning(
        'Failed to deserialize message parts from JSON; returning the text '
        'only',
        error: error,
      );
      return const {};
    }
  }

  static Map<String, Object?> _map(Object? value) => switch (value) {
    final Map<Object?, Object?> map => {
      for (final MapEntry(:key, :value) in map.entries) '$key': value,
    },
    _ => const {},
  };

  static Map<String, Object?> _part(MessagePart part) => switch (part) {
    TextPart(:final text) => {'type': 'text', 'text': text},
    ReasoningPart(:final text, :final payload) => {
      'type': 'reasoning',
      'text': text,
      'payload': ?_payload(payload),
    },
    ToolCallPart() => {
      'type': 'tool_call',
      'id': part.id,
      'name': part.name,
      'arguments': part.arguments,
      if (part.partial) 'partial': true,
      'index': ?part.index,
      'payload': ?_payload(part.payload),
    },
    ToolResultPart() => {
      'type': 'tool_result',
      'id': part.id,
      'name': part.name,
      'result': part.result,
      'isError': part.isError,
      if (part.hasMedia)
        'content': [for (final item in part.content) _part(item)],
      'payload': ?_payload(part.payload),
      if (part.attributes.isNotEmpty) 'attributes': part.attributes,
    },
    MediaPart(:final media) => {
      'type': 'media',
      'mimeType': media.mimeType,
      'uri': ?media.uri?.toString(),
      'data': ?switch (media.bytes) {
        final bytes? => base64Encode(bytes),
        null => null,
      },
      'name': ?media.name,
      'id': ?media.id,
    },
    UnknownPart(:final type, :final payload) => {
      'type': 'unknown',
      'partType': type,
      'payload': _payload(payload),
    },
  };

  static Map<String, Object?>? _payload(OpaquePayload? payload) =>
      payload == null
      ? null
      : {'provider': payload.provider, 'value': payload.value};

  static OpaquePayload? _opaque(Object? value) => switch (value) {
    {'provider': final String provider} && final Map<Object?, Object?> map =>
      OpaquePayload(provider, map['value']),
    _ => null,
  };

  static MessagePart? _partOf(Map<String, Object?> json) {
    String text(String key) => '${json[key] ?? ''}';
    return switch (json['type']) {
      'text' => TextPart(text('text')),
      'reasoning' => ReasoningPart(
        text('text'),
        payload: _opaque(json['payload']),
      ),
      'tool_call' => ToolCallPart(
        id: text('id'),
        name: text('name'),
        arguments: text('arguments'),
        partial: json['partial'] == true,
        index: switch (json['index']) {
          final int index => index,
          _ => null,
        },
        payload: _opaque(json['payload']),
      ),
      'tool_result' => ToolResultPart(
        id: text('id'),
        name: text('name'),
        result: text('result'),
        content: switch (json['content']) {
          final List<Object?> content => [
            for (final item in content) ?_partOf(_map(item)),
          ],
          _ => null,
        },
        isError: json['isError'] == true,
        payload: _opaque(json['payload']),
        attributes: {
          for (final MapEntry(:key, :value) in _map(json['attributes']).entries)
            if (value is String) key: value,
        },
      ),
      'media' => _media(json),
      'unknown' => switch (_opaque(json['payload'])) {
        final payload? => UnknownPart(text('partType'), payload),
        null => null,
      },
      _ => null,
    };
  }

  static MediaPart? _media(Map<String, Object?> json) {
    final mimeType = '${json['mimeType'] ?? ''}';
    final name = switch (json['name']) {
      final String name => name,
      _ => null,
    };
    final id = switch (json['id']) {
      final String id => id,
      _ => null,
    };
    return switch ((json['data'], json['uri'])) {
      (final String data, _) => MediaPart(
        Media.bytes(mimeType, base64Decode(data), name: name, id: id),
      ),
      (_, final String uri) => MediaPart(
        Media.uri(mimeType, Uri.parse(uri), name: name, id: id),
      ),
      _ => null,
    };
  }

  // The message of [type] from its parts; a system message, and one whose
  // parts are missing (a damaged payload), from its text.
  static Message _message(
    MessageType type,
    String text,
    Map<String, Object?> body,
  ) {
    final parts = [
      for (final json in switch (body['parts']) {
        final List<Object?> list => list,
        _ => const <Object?>[],
      })
        ?_partOf(_map(json)),
    ];
    final metadata = _map(body['metadata']);
    return switch (type) {
      MessageType.user =>
        parts.isEmpty
            ? UserMessage(text, metadata: metadata)
            : UserMessage.parts(parts, metadata: metadata),
      MessageType.assistant =>
        parts.isEmpty
            ? AssistantMessage.text(text, metadata: metadata)
            : AssistantMessage(parts, metadata: metadata),
      MessageType.tool => ToolResponseMessage([
        ...parts.whereType<ToolResultPart>(),
      ], metadata: metadata),
      MessageType.system => SystemMessage(text, metadata: metadata),
    };
  }
}
