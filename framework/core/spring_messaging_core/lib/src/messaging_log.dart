import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// The log of the messaging core, `spring.messaging`: the channels, the
/// template and the handler write to it.
const SpringLog messagingLog = SpringLog('spring.messaging');

/// [message] as a log line or the text of a failure names it: where it
/// goes and what kind of payload it carries. Never the payload or the
/// headers themselves, which are the sender's and may be private.
String describeMessage(GenericMessage<Object?> message) {
  final destination = message.headers.destination;
  final payload = message.payload.runtimeType;
  return destination == null
      ? 'a message ($payload)'
      : 'a message to $destination ($payload)';
}
