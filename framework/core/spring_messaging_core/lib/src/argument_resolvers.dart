import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler_contracts.dart';
import 'package:spring_messaging_core/src/message.dart';
import 'package:spring_messaging_core/src/message_converter.dart';
import 'package:spring_messaging_core/src/messaging_exception.dart';

/// The built-in argument resolvers of the messaging base, in the order
/// they are asked: the message, its headers, a header, a destination
/// variable, and last the payload (which takes any other parameter), read
/// by [messageConverter] when there is one.
List<MessageArgumentResolver> builtInMessageArgumentResolvers({
  ConversionService? conversionService,
  Validator? validator,
  MessageConverter? messageConverter,
}) {
  final conversion =
      conversionService ?? DefaultConversionService.sharedInstance;
  return [
    const MessageParameterResolver(),
    const HeadersParameterResolver(),
    HeaderParameterResolver(conversion),
    DestinationVariableResolver(conversion),
    PayloadParameterResolver(
      conversion,
      validator: validator,
      messageConverter: messageConverter,
    ),
  ];
}

A? _annotation<A>(IntrospectedParameter parameter) =>
    parameter.annotations.whereType<A>().firstOrNull;

const _element = 'element of the payload';

bool _isStream(TypeInfo<Object?> type) =>
    type.type != Null && type.capture(<X>() => <X>[] is List<Stream<Object?>?>);

// The element type of a `Stream<E>` (any value when it is not described).
TypeInfo<Object?> _elementOf(TypeInfo<Object?> type) => switch (type) {
  GenericType<Object?>(:final arguments) when arguments.isNotEmpty =>
    arguments.first,
  _ => const DynamicType(),
};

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
/// converted to the parameter's type (as it is when it already is one,
/// else read by the [messageConverter], else converted by [conversion]),
/// checked with `@Valid()` (or `@Validated(groups)`) when the parameter
/// asks.
///
/// A `Stream<E>` parameter takes a stream payload element by element, each
/// read, converted and checked as an `E` as it comes (a failure is the
/// stream's error); any other payload is a stream of one. A `List<E>`
/// parameter of a stream payload waits for all its elements.
final class PayloadParameterResolver implements MessageArgumentResolver {
  /// The resolver, reading with [messageConverter], converting with
  /// [conversion], checking with [validator] (none: `@Valid()` checks
  /// nothing).
  const PayloadParameterResolver(
    this.conversion, {
    this.validator,
    this.messageConverter,
  });

  /// Converts the payload to the parameter's type when the
  /// [messageConverter] does not read it.
  final ConversionService conversion;

  /// Reads the payload as the parameter's type first (JSON text as a
  /// class: `JsonMessageConverter`); `null`: none.
  final MessageConverter? messageConverter;

  /// Checks a `@Valid()` payload.
  final Validator? validator;

  @override
  bool supportsParameter(IntrospectedParameter parameter) => true;

  @override
  Object? resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  ) {
    final payload = message.payload;
    if (payload != null && _isStream(parameter.type)) {
      return _stream(parameter, message, payload);
    }
    if (payload is Stream<Object?> && !parameter.type.isInstance(payload)) {
      return _collected(parameter, message, payload);
    }
    return _resolve(parameter, message);
  }

  // A `Stream<E>` parameter: each element of a stream payload (or the one
  // value of another) as an `E`, read, converted and checked as it comes.
  Stream<Object?> _stream(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
    Object payload,
  ) {
    final element = _elementOf(parameter.type);
    final each = IntrospectedParameter(
      parameter.name,
      type: element,
      annotations: parameter.annotations,
    );
    final headers = message.headers.asMap;
    final source = payload is Stream<Object?>
        ? payload
        : Stream<Object?>.value(payload);
    return element.capture(
      <E>() => source.map<E>(
        (item) => _resolve(
          each,
          GenericMessage<Object?>(item, headers),
          what: _element,
        ) as E,
      ),
    );
  }

  // A `List<E>` parameter of a stream payload: all its elements, each as
  // an `E`, when the stream ends.
  Future<Object?> _collected(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
    Stream<Object?> payload,
  ) async {
    final items = await payload.toList();
    final headers = message.headers.asMap;
    final type = parameter.type;
    if (type is! ListType<Object?>) {
      return _resolve(parameter, GenericMessage<Object?>(items, headers));
    }
    final each = IntrospectedParameter(parameter.name, type: type.element);
    final list = type.create([
      for (final item in items)
        _resolve(
          each,
          GenericMessage<Object?>(item, headers),
          what: _element,
        ),
    ]);
    return _resolve(parameter, GenericMessage<Object?>(list, headers));
  }

  Object? _resolve(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message, {
    String what = 'payload',
  }) {
    final value = _required(
      _read(message, parameter) ??
          _converted(
            message.payload,
            parameter,
            conversion,
            message,
            'the $what',
          ),
      parameter,
      message,
      what,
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

  // The payload as the [messageConverter] reads it, when it is not of the
  // parameter's type already; `null` when there is no converter or it
  // does not read it.
  Object? _read(
    GenericMessage<Object?> message,
    IntrospectedParameter parameter,
  ) {
    final converter = messageConverter;
    if (converter == null ||
        message.payload == null ||
        parameter.type.isInstance(message.payload)) {
      return null;
    }
    try {
      return converter.fromMessage(message, parameter.type);
    } on Object catch (error) {
      throw MessageConversionException(
        'Cannot read the payload as ${parameter.type} for parameter '
        '${parameter.name}',
        failedMessage: message,
        cause: error,
      );
    }
  }
}
