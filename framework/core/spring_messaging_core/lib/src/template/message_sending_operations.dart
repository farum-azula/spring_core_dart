import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/template/message_post_processor.dart';

/// Sends messages to destinations, by their names.
///
/// Spring (Java): `org.springframework.messaging.core.MessageSendingOperations`
/// with a `String` destination, as
/// `DestinationResolvingMessageSendingOperations` has it.
abstract interface class MessageSendingOperations() {
  /// Sends [message] to [destination].
  Future<void> send(String destination, GenericMessage<Object?> message);

  /// Sends [payload], converted to a message with [headers] (and passed
  /// through [postProcessor]), to [destination].
  Future<void> convertAndSend(
    String destination,
    Object? payload, {
    Map<String, Object?> headers = const {},
    MessagePostProcessor? postProcessor,
  });
}
