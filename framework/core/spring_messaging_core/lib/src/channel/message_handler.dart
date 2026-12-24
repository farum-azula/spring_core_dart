import 'dart:async';

import 'package:spring_messaging_core/src/message/generic_message.dart';

/// Takes the messages of a channel it subscribed to.
///
/// `MethodMessageHandler` is one: subscribed to a channel, it hands each
/// message to the `@MessageMapping()` method of its destination.
///
/// Spring (Java): `org.springframework.messaging.MessageHandler`.
abstract interface class MessageHandler() {
  /// Handles [message]; what it throws is the failure of the delivery.
  FutureOr<void> handleMessage(GenericMessage<Object?> message);
}
