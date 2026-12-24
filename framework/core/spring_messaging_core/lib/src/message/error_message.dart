import 'package:spring_messaging_core/src/message/generic_message.dart';

/// The message of a failure: its payload is the `error`. A channel sends
/// it to the error channel of the message whose handling failed; a
/// request's `sendAndReceive` throws its error, with [stackTrace].
///
/// Spring (Java): `org.springframework.messaging.support.ErrorMessage`.
/// A Java `Throwable` carries its stack trace; a Dart error does not, so
/// here the message carries it.
final class ErrorMessage(
  Object error, {

  /// The message whose handling failed, when known.
  final GenericMessage<Object?>? originalMessage,

  /// Where the error was thrown, when known.
  final StackTrace? stackTrace,
  Map<String, Object?> headers = const {},
}) extends GenericMessage<Object> {
  this : super(error, headers);

  @override
  ErrorMessage withHeaders(Map<String, Object?> headers) => ErrorMessage(
    payload,
    originalMessage: originalMessage,
    stackTrace: stackTrace,
    headers: this.headers.withHeaders(headers),
  );

  @override
  String toString() => 'ErrorMessage($payload, $headers)';
}
