import 'dart:collection';

import 'package:spring_messaging_core/src/channel/message_channel.dart';

/// The headers of a message: a map of names to values that cannot be
/// changed, with a getter for each header the core itself reads. A getter
/// reads a header of another type than its own as none. The map is what
/// cannot be changed: a list given as a value stays the caller's.
///
/// ```dart
/// final headers = MessageHeaders({
///   MessageHeaders.destinationHeader: 'notes/add',
/// });
/// headers.destination; // notes/add
/// ```
///
/// Spring (Java): `org.springframework.messaging.MessageHeaders`. Spring's
/// gives every message an `id` and a `timestamp`; here a message has only
/// the headers it was given, so making one costs no UUID and no clock read.
final class MessageHeaders._(super.map)
    extends UnmodifiableMapView<String, Object?> {
  /// The headers of [headers]: [headers] itself when it already is a
  /// `MessageHeaders`, else a copy of it.
  factory(Map<String, Object?> headers) => switch (headers) {
    MessageHeaders() => headers,
    _ when headers.isEmpty => none,
    _ => MessageHeaders._(Map.of(headers)),
  };

  /// No headers.
  static final MessageHeaders none = MessageHeaders._(const {});

  /// The header of the destination a mapping matches (a `String`).
  static const String destinationHeader = 'destination';

  /// The header of the variables the matched destination pattern took
  /// (a `Map<String, String>`), read by `@DestinationVariable()`.
  static const String destinationVariablesHeader = 'destinationVariables';

  /// The header of the channel a reply goes to (a [MessageChannel]): a
  /// request's, set by `sendAndReceive`; a handler with `@SendTo()`
  /// answers there first.
  static const String replyChannelHeader = 'replyChannel';

  /// The header of a request that takes its reply as a stream (`true`),
  /// set by `sendAndReceiveStream`: a handler with `@SendTo()` answers on
  /// the reply channel with each element of the `Stream` it returns as it
  /// comes, then with a message that has [endsReplyStreamHeader]; without
  /// it, a stream is answered with all its elements at once, as a `List`.
  static const String expectsReplyStreamHeader = 'replyStream';

  /// The header of the message that ends a stream of replies (`true`; the
  /// message has no payload).
  static const String endsReplyStreamHeader = 'replyComplete';

  /// The header of the channel the failure of the message's handling goes
  /// to, as an `ErrorMessage` (a [MessageChannel]).
  static const String errorChannelHeader = 'errorChannel';

  /// The header of the payload's MIME type (a `String`:
  /// `application/json`), written and read by the message converters.
  static const String contentTypeHeader = 'contentType';

  static const Map<String, String> _noVariables = {};

  /// The [destinationHeader], when it is a `String`; read once, since a
  /// handler asks for it for every route it tries.
  late final String? destination = switch (this[destinationHeader]) {
    final String destination => destination,
    _ => null,
  };

  /// The [destinationVariablesHeader]; empty without one.
  Map<String, String> get destinationVariables =>
      switch (this[destinationVariablesHeader]) {
        final Map<String, String> variables => variables,
        _ => _noVariables,
      };

  /// The [replyChannelHeader], when it is a channel.
  MessageChannel? get replyChannel => switch (this[replyChannelHeader]) {
    final MessageChannel channel => channel,
    _ => null,
  };

  /// Whether the message asks for its reply as a stream: its
  /// [expectsReplyStreamHeader] is `true`.
  bool get expectsReplyStream => this[expectsReplyStreamHeader] == true;

  /// Whether the message ends a stream of replies: its
  /// [endsReplyStreamHeader] is `true`.
  bool get endsReplyStream => this[endsReplyStreamHeader] == true;

  /// The [errorChannelHeader], when it is a channel.
  MessageChannel? get errorChannel => switch (this[errorChannelHeader]) {
    final MessageChannel channel => channel,
    _ => null,
  };

  /// The [contentTypeHeader], when it is a `String`.
  String? get contentType => switch (this[contentTypeHeader]) {
    final String contentType => contentType,
    _ => null,
  };

  /// These headers with [headers] added to them, or put in their place;
  /// a header given as `null` is taken away.
  MessageHeaders withHeaders(Map<String, Object?> headers) {
    if (headers.isEmpty) {
      return this;
    }
    final merged = {...this};
    for (final MapEntry(key: name, :value) in headers.entries) {
      if (value == null) {
        merged.remove(name);
      } else {
        merged[name] = value;
      }
    }
    return MessageHeaders._(merged);
  }
}
