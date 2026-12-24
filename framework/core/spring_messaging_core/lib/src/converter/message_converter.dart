import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// Turns a message's payload into the type a handler takes, and a value
/// into a message: what `@Payload()` parameters, `convertAndSend` and
/// `@SendTo()` replies go through.
///
/// Spring (Java): `org.springframework.messaging.converter.MessageConverter`.
abstract interface class MessageConverter() {
  /// The payload of [message] as [targetType]; `null` when this converter
  /// cannot make one (the next one is asked).
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  );

  /// A message of [payload] with [headers] (a content type added when the
  /// converter writes one); `null` when this converter cannot make one.
  GenericMessage<Object?>? toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  });
}
