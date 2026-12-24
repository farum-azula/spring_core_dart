import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/converter/message_converter.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// The payload as it is, or converted to the target type by a
/// [ConversionService] (`'42'` to `42`); the shared default one, unless
/// another is given.
///
/// Spring (Java):
/// `org.springframework.messaging.converter.GenericMessageConverter`.
final class GenericMessageConverter([ConversionService? conversionService])
    implements MessageConverter {
  /// Converts what is not of the target type already.
  final ConversionService conversionService =
      conversionService ?? DefaultConversionService.sharedInstance;

  @override
  Object? fromMessage(
    GenericMessage<Object?> message,
    TypeInfo<Object?> targetType,
  ) {
    final payload = message.payload;
    if (targetType.isInstance(payload)) {
      return payload;
    }
    if (payload == null ||
        !conversionService.canConvert(payload, targetType.type)) {
      return null;
    }
    return conversionService.convertTo(payload, targetType.type);
  }

  @override
  GenericMessage<Object?> toMessage(
    Object? payload, {
    Map<String, Object?> headers = const {},
  }) => GenericMessage(payload, headers);
}
