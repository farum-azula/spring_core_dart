import 'package:spring_messaging_core/src/message/message_headers.dart';

/// A message: a [payload] with [headers], as a handler method receives it.
/// The `headers` given are copied, unless they already are
/// [MessageHeaders].
///
/// ```dart
/// final message = GenericMessage('buy milk', {
///   MessageHeaders.destinationHeader: 'notes/add',
/// });
/// ```
///
/// A protocol's own kind of message extends it, and overrides
/// [withHeaders] to stay of its kind (as `ErrorMessage` does): the
/// template adds the destination that way, and a handler the variables of
/// its route.
///
/// Spring (Java): `org.springframework.messaging.Message` and its
/// implementation `GenericMessage`. Here they are one class, under the
/// implementation's name: a chat protocol has a `Message` of its own.
base class GenericMessage<T>(
  /// What the message carries.
  final T payload, [
  Map<String, Object?> headers = const {},
]) {
  /// What is known about the message: its destination, the channel of
  /// its reply, whatever its protocol adds.
  final MessageHeaders headers = MessageHeaders(headers);

  /// This message with [headers] added to its own, or put in their place;
  /// a header given as `null` is taken away. A subclass that does not
  /// override it comes back as a plain `GenericMessage`.
  ///
  /// Spring (Java):
  /// `MessageBuilder.fromMessage(message).copyHeaders(headers).build()`.
  GenericMessage<T> withHeaders(Map<String, Object?> headers) =>
      GenericMessage(payload, this.headers.withHeaders(headers));

  @override
  String toString() => 'GenericMessage($payload, $headers)';
}
