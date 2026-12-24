import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/template/message_post_processor.dart';

/// Sends a request and waits for its reply, or for its stream of replies.
///
/// Spring (Java):
/// `org.springframework.messaging.core.MessageRequestReplyOperations`,
/// which has no stream of replies.
abstract interface class MessageRequestReplyOperations() {
  /// Sends [request] to [destination] and returns its reply; `null` when
  /// none came in time.
  Future<GenericMessage<Object?>?> sendAndReceive(
    String destination,
    GenericMessage<Object?> request,
  );

  /// Sends [request], converted to a message with [headers] (and passed
  /// through [postProcessor]), to [destination], and returns the payload
  /// of the reply as [targetType] (`T` by default); `null` when no reply
  /// came in time, or when it has no payload.
  Future<T?> convertSendAndReceive<T>(
    String destination,
    Object? request, {
    TypeInfo<T>? targetType,
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  });

  /// Sends [request] to [destination] when the stream is listened to, and
  /// returns its replies as they come: the elements of the `Stream` its
  /// handler returns (a single value is a stream of one). The stream ends
  /// with the handler's and fails with its failure. Cancelling it stops
  /// the handler's stream at its next element: the reply is not taken,
  /// which is how the handler learns that nobody listens.
  Stream<GenericMessage<Object?>> sendAndReceiveStream(
    String destination,
    GenericMessage<Object?> request,
  );

  /// As [sendAndReceiveStream], of [request] converted to a message with
  /// [headers] (and passed through [postProcessor]): the payloads of the
  /// replies as [targetType] (`T` by default).
  Stream<T> convertSendAndReceiveStream<T>(
    String destination,
    Object? request, {
    TypeInfo<T>? targetType,
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  });
}
