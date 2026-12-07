import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_telegram/src/messaging/annotations.dart';
import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';
import 'package:spring_boot_starter_telegram/src/messaging/messaging_exception.dart';

/// The built-in argument resolvers of the messaging base, in the order
/// they are asked: the message, its headers, a header, a destination
/// variable, and last the payload (which takes any other parameter).
List<MessageArgumentResolver> builtInMessageArgumentResolvers({
  ConversionService? conversionService,
  Validator? validator,
}) {
  final conversion =
      conversionService ?? DefaultConversionService.sharedInstance;
  return [
    const MessageParameterResolver(),
    const HeadersParameterResolver(),
    HeaderParameterResolver(conversion),
    DestinationVariableResolver(conversion),
    PayloadParameterResolver(conversion, validator: validator),
  ];
}

A? _annotation<A>(IntrospectedParameter parameter) =>
    parameter.annotations.whereType<A>().firstOrNull;

// [value] as [parameter]'s type: as it is when it already is one, else
// through [conversion].
Object? _converted(
  Object? value,
  IntrospectedParameter parameter,
  ConversionService conversion,
  GenericMessage<Object?> message,
  String what,
) {
  if (value == null || parameter.type.isInstance(value)) {
    return value;
  }
  try {
    return conversion.convertTo(value, parameter.type.type);
  } on Object catch (error) {
    throw MessageConversionException(
      'Cannot convert $what to ${parameter.type} for parameter '
      '${parameter.name}',
      failedMessage: message,
      cause: error,
    );
  }
}

Object? _required(
  Object? value,
  IntrospectedParameter parameter,
  GenericMessage<Object?> message,
  String what,
) {
  if (value == null && !parameter.type.nullable && parameter.symbol == null) {
    throw MessageConversionException(
      'No $what for parameter ${parameter.name}',
      failedMessage: message,
    );
  }
  return value;
}

/// A `GenericMessage` parameter: the message itself.
final class MessageParameterResolver implements MessageArgumentResolver {
  /// The resolver.
  const MessageParameterResolver();

  @override
  bool supportsParameter(IntrospectedParameter parameter) =>
      parameter.type.type == GenericMessage ||
      parameter.type.capture(<T>() => <T>[] is List<GenericMessage<Object?>>);

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) => message;
}

/// `@Headers()` or a `MessageHeaders` parameter: every header (a `Map`
/// parameter takes them as a map).
final class HeadersParameterResolver implements MessageArgumentResolver {
  /// The resolver.
  const HeadersParameterResolver();

  @override
  bool supportsParameter(IntrospectedParameter parameter) =>
      parameter.type.type == MessageHeaders ||
      _annotation<Headers>(parameter) != null;

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) => parameter.type.type == MessageHeaders
      ? message.headers
      : message.headers.asMap;
}

/// `@Header('name')`: the header, converted to the parameter's type.
final class HeaderParameterResolver implements MessageArgumentResolver {
  /// The resolver, converting with [conversion].
  const HeaderParameterResolver(this.conversion);

  /// Converts a header to the parameter's type.
  final ConversionService conversion;

  @override
  bool supportsParameter(IntrospectedParameter parameter) =>
      _annotation<Header>(parameter) != null;

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) {
    final name = _annotation<Header>(parameter)!.name;
    return _required(
      _converted(
        message.headers[name],
        parameter,
        conversion,
        message,
        'the header $name',
      ),
      parameter,
      message,
      'header $name',
    );
  }
}

/// `@DestinationVariable()`: a variable of the matched destination,
/// converted to the parameter's type.
final class DestinationVariableResolver implements MessageArgumentResolver {
  /// The resolver, converting with [conversion].
  const DestinationVariableResolver(this.conversion);

  /// Converts a variable to the parameter's type.
  final ConversionService conversion;

  @override
  bool supportsParameter(IntrospectedParameter parameter) =>
      _annotation<DestinationVariable>(parameter) != null;

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) {
    final name =
        _annotation<DestinationVariable>(parameter)!.name ?? parameter.name;
    final variables =
        message.headers[MessageHeaders.destinationVariables]
            as Map<String, String>? ??
        const {};
    return _required(
      _converted(
        variables[name],
        parameter,
        conversion,
        message,
        'the destination variable {$name}',
      ),
      parameter,
      message,
      'destination variable {$name}',
    );
  }
}

/// `@Payload()`, or any parameter no other resolver took: the payload,
/// converted to the parameter's type, checked with `@Valid()` (or
/// `@Validated(groups)`) when the parameter asks.
final class PayloadParameterResolver implements MessageArgumentResolver {
  /// The resolver, converting with [conversion], checking with
  /// [validator] (none: `@Valid()` checks nothing).
  const PayloadParameterResolver(this.conversion, {this.validator});

  /// Converts the payload to the parameter's type.
  final ConversionService conversion;

  /// Checks a `@Valid()` payload.
  final Validator? validator;

  @override
  bool supportsParameter(IntrospectedParameter parameter) => true;

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) {
    final value = _required(
      _converted(
        message.payload,
        parameter,
        conversion,
        message,
        'the payload',
      ),
      parameter,
      message,
      'payload',
    );
    final validates =
        _annotation<Valid>(parameter) != null ||
        _annotation<Validated>(parameter) != null;
    final validator = this.validator;
    if (value != null && validates && validator != null) {
      final result = BeanPropertyBindingResult(value, parameter.name);
      final groups = _annotation<Validated>(parameter)?.value ?? const <Type>[];
      if (groups.isNotEmpty && validator is SmartValidator) {
        validator.validateWithGroups(value, result, groups);
      } else {
        validator.validate(value, result);
      }
      if (result.hasErrors) {
        throw MessageArgumentNotValidException(result, failedMessage: message);
      }
    }
    return value;
  }
}
