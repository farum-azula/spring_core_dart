import 'package:spring_messaging_core/src/message/generic_message.dart';

/// Where messages are sent: a channel hands each to its subscribers (a
/// `SubscribableChannel`), or to whatever it stands for.
///
/// Spring (Java): `org.springframework.messaging.MessageChannel`. Spring's
/// `send` takes a timeout to block for; a Dart send never blocks, so here
/// it takes none.
abstract interface class MessageChannel() {
  /// Sends [message]; `false` when the channel did not take it (an
  /// interceptor stopped it). A failure of a subscriber that handles it in
  /// the call is thrown: a `MessagingException` as it is, anything else
  /// as the cause of a `MessageDeliveryException`.
  Future<bool> send(GenericMessage<Object?> message);
}
