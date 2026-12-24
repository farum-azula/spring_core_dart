import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/converter/abstract_message_converter.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// JSON (`application/json`, `application/*+json`) through an
/// [ObjectMapper]: a payload (text, or its UTF-8 bytes) is read as the
/// target type, a value written as its JSON. A type the mapper does not
/// know (no `@Introspected()`) fails where the payload is read, as a
/// `MessageConversionException`.
///
/// ```dart
/// final converter = JsonMessageConverter(objectMapper);
/// final message = converter.toMessage(const Note('buy milk'));
/// message?.headers.contentType; // application/json
/// ```
///
/// Spring (Java): `JacksonJsonMessageConverter`, before Spring 7
/// `MappingJackson2MessageConverter`.
final class const JsonMessageConverter(
  /// Reads and writes the JSON.
  final ObjectMapper objectMapper, {
  super.strictContentTypeMatch,
  super.serializedPayloadType,
}) extends AbstractMessageConverter {
  this : super(const ['application/json', 'application/*+json']);

  @override
  bool supports(TypeInfo<Object?> type) => true;

  @override
  Object? convertFromInternal(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) {
    final text = AbstractMessageConverter.textOf(message.payload);
    if (text == null) {
      return null;
    }
    return objectMapper.readValue<Object?>(text, targetType);
  }

  @override
  Object? convertToInternal(Object? payload, Map<String, Object?> headers) =>
      serialize(objectMapper.writeValueAsString(payload));
}
