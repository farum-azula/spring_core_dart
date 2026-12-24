import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/converter/message_converter.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// The payload as it is: read when it already is of the target type,
/// written unchanged.
///
/// Spring (Java):
/// `org.springframework.messaging.converter.SimpleMessageConverter`.
final class const SimpleMessageConverter() implements MessageConverter {
  @override
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) => targetType.isInstance(message.payload) ? message.payload : null;

  @override
  GenericMessage<Object?> toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  }) => GenericMessage(payload, headers);
}
