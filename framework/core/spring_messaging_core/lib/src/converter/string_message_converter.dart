import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/converter/abstract_message_converter.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// Text (`text/plain`): a `String` payload, or bytes read as UTF-8.
///
/// Spring (Java):
/// `org.springframework.messaging.converter.StringMessageConverter`.
final class const StringMessageConverter({
  super.strictContentTypeMatch,
  super.serializedPayloadType,
}) extends AbstractMessageConverter {
  this : super(const ['text/plain']);

  @override
  bool supports(TypeInfo<Object?> type) => type.type == String;

  @override
  Object? convertFromInternal(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) => AbstractMessageConverter.textOf(message.payload);

  @override
  Object? convertToInternal(Object? payload, Map<String, Object?> headers) =>
      payload is String ? serialize(payload) : null;
}
