import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/converter/message_converter.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// The first of its converters that converts: a payload's reader, a
/// value's writer.
///
/// ```dart
/// final converter = CompositeMessageConverter([
///   const StringMessageConverter(),
///   JsonMessageConverter(objectMapper),
/// ]);
/// ```
///
/// Spring (Java):
/// `org.springframework.messaging.converter.CompositeMessageConverter`.
final class CompositeMessageConverter(List<MessageConverter> converters)
    implements MessageConverter {
  /// The converters, asked in order.
  final List<MessageConverter> converters = List.unmodifiable(converters);

  @override
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) {
    for (final converter in converters) {
      final payload = converter.fromMessage(message, targetType);
      if (payload != null) {
        return payload;
      }
    }
    return null;
  }

  @override
  GenericMessage<Object?>? toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  }) {
    for (final converter in converters) {
      final message = converter.toMessage(payload, headers: headers);
      if (message != null) {
        return message;
      }
    }
    return null;
  }
}
