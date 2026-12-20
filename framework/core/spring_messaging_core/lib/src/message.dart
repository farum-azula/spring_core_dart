import 'package:spring_messaging_core/src/message_channel.dart';

/// A message: its [payload] and its [headers], as a handler method
/// receives it.
///
/// Spring (Java): `org.springframework.messaging.Message` and its
/// implementation `GenericMessage` (here one class, named so that it does
/// not clash with Telegram's `Message`).
base class GenericMessage<T> {
  /// [payload] with [headers].
  GenericMessage(this.payload, [Map<String, Object?> headers = const {}])
    : headers = MessageHeaders(headers);

  GenericMessage._(this.payload, this.headers);

  /// What the message carries.
  final T payload;

  /// What is known about it: its destination, its source, ...
  final MessageHeaders headers;

  /// This message with [values] added to its headers.
  GenericMessage<T> withHeaders(Map<String, Object?> values) =>
      GenericMessage._(payload, headers._with(values));

  @override
  String toString() => 'GenericMessage($payload, $headers)';
}

/// The message of a failure: its payload is the error, and
/// [originalMessage] the message whose handling failed. A channel sends it
/// to the `errorChannel` header of the failed message; a request's
/// `sendAndReceive` throws its error.
///
/// Spring (Java): `org.springframework.messaging.support.ErrorMessage`.
final class ErrorMessage extends GenericMessage<Object> {
  /// The message of `error`, the failure of [originalMessage].
  ErrorMessage(
    Object error, {
    this.originalMessage,
    Map<String, Object?> headers = const {},
  }) : super(error, headers);

  ErrorMessage._(super.payload, super.headers, this.originalMessage)
    : super._();

  /// The message whose handling failed, when known.
  final GenericMessage<Object?>? originalMessage;

  @override
  ErrorMessage withHeaders(Map<String, Object?> values) =>
      ErrorMessage._(payload, headers._with(values), originalMessage);

  @override
  String toString() => 'ErrorMessage($payload, $headers)';
}

/// The headers of a [GenericMessage]: a read-only map of names to values.
///
/// Spring (Java): `org.springframework.messaging.MessageHeaders`.
final class MessageHeaders {
  /// The headers [values].
  MessageHeaders(Map<String, Object?> values)
    : _values = Map.unmodifiable(values);

  /// The header of the destination a mapping matches (a `String`).
  static const String destination = 'destination';

  /// The header of the variables the matched destination pattern took
  /// (a `Map<String, String>`), read by `@DestinationVariable`.
  static const String destinationVariables = 'destinationVariables';

  /// The header of the channel a reply goes to (a `MessageChannel`): a
  /// request's, set by `sendAndReceive`; a handler with `@SendTo` answers
  /// there first.
  static const String replyChannel = 'replyChannel';

  /// The header of a request that takes its reply as a stream (`true`),
  /// set by `sendAndReceiveStream`: a handler with `@SendTo` answers on
  /// the [replyChannel] with each element of the `Stream` it returns as it
  /// comes, then a message with [replyComplete]; without it, a stream is
  /// answered with all its elements at once, as a `List`.
  static const String replyStream = 'replyStream';

  /// The header of the message that ends a stream of replies (`true`; the
  /// message has no payload).
  static const String replyComplete = 'replyComplete';

  /// The header of the channel the failure of the message's handling goes
  /// to, as an [ErrorMessage] (a `MessageChannel`).
  static const String errorChannel = 'errorChannel';

  /// The header of the payload's media type (a `String`:
  /// `application/json`), written and read by the message converters.
  static const String contentType = 'contentType';

  final Map<String, Object?> _values;

  /// The header [name], or `null`.
  Object? operator [](String name) => _values[name];

  /// Whether there is a header [name].
  bool containsKey(String name) => _values.containsKey(name);

  /// Every header.
  Map<String, Object?> get asMap => _values;

  /// The [destination] header.
  String? get destinationValue => _values[destination] as String?;

  /// The [replyChannel] header, when it is a channel.
  MessageChannel? get replyChannelValue => switch (_values[replyChannel]) {
    final MessageChannel channel => channel,
    _ => null,
  };

  /// Whether the [replyStream] header is set.
  bool get replyStreamValue => _values[replyStream] == true;

  /// Whether the [replyComplete] header is set.
  bool get replyCompleteValue => _values[replyComplete] == true;

  /// The [errorChannel] header, when it is a channel.
  MessageChannel? get errorChannelValue => switch (_values[errorChannel]) {
    final MessageChannel channel => channel,
    _ => null,
  };

  /// The [contentType] header.
  String? get contentTypeValue => _values[contentType] as String?;

  MessageHeaders _with(Map<String, Object?> values) =>
      MessageHeaders({..._values, ...values});

  @override
  String toString() => '$_values';
}
