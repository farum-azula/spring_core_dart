import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/converter/message_converter.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/argument/payload_argument_resolver.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/message_headers.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';

/// A `GenericMessage` parameter: the message itself. A
/// `GenericMessage<T>` parameter takes it with its payload as a `T`: the
/// message as it is when it already is one, else one made of the payload
/// read as a `T` (by the message converter, else by the conversion
/// service), with the same headers.
///
/// Spring (Java): `MessageMethodArgumentResolver`.
final class GenericMessageArgumentResolver({
  ConversionService? conversionService,
  MessageConverter? messageConverter,
}) implements MessageArgumentResolver {
  final PayloadArgumentResolver _payloadArgumentResolver =
      PayloadArgumentResolver(
        conversionService: conversionService,
        messageConverter: messageConverter,
      );

  @override
  MessageArgument? bind(
    IntrospectedParameter parameter,
    List<String> problems,
  ) {
    final type = parameter.type;
    if (!type.capture(<X>() => <X>[] is List<GenericMessage<Object?>?>)) {
      return null;
    }
    if (type.capture(<X>() => <GenericMessage<Object?>>[] is List<X>)) {
      return _messageItself;
    }
    final payloadType = _payloadTypeOf(type);
    if (payloadType == null) {
      return (message) => type.isInstance(message)
          ? message
          : throw MessageHandlingException(
              'The message (${message.runtimeType}) is not the $type of '
              'parameter ${parameter.name}',
              failedMessage: message,
            );
    }
    final payloadArgument = _payloadArgumentResolver.bind(
      IntrospectedParameter(parameter.name, type: payloadType),
      problems,
    );
    return (message) {
      if (type.isInstance(message)) {
        return message;
      }
      final headers = message.headers;
      final payload = payloadArgument(message);
      return payload is Future<Object?>
          ? payload.then(
              (value) => _typedMessage(
                payloadType,
                value,
                headers,
              ),
            )
          : _typedMessage(
              payloadType,
              payload,
              headers,
            );
    };
  }

  static Object? _messageItself(GenericMessage<Object?> message) => message;

  // The `T` of a parameter declared as `GenericMessage<T>` itself; `null`
  // for one declared as a subclass, which cannot be made of a payload.
  static TypeInfo<Object?>? _payloadTypeOf(TypeInfo<Object?> type) =>
      switch (type) {
        GenericType<Object?>(arguments: [final payloadType])
            when payloadType.capture(
              <T>() => type.type == GenericMessage<T>,
            ) =>
          payloadType,
        _ => null,
      };

  static GenericMessage<Object?> _typedMessage(
    TypeInfo<Object?> payloadType,
    Object? payload,
    MessageHeaders headers,
  ) => payloadType.capture(<T>() => GenericMessage<T>(payload as T, headers));
}
