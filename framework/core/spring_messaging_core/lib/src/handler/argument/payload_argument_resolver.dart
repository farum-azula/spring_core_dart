import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/converter/message_converter.dart';
import 'package:spring_messaging_core/src/handler/argument/argument_conversion.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';

/// `@Payload()`, or any parameter no other resolver took: the payload as
/// the parameter's type. It is taken as it is when it already is of the
/// type, else read by the [messageConverter], else converted by the
/// [conversionService]; then checked by the [validator], when the
/// parameter has `@Valid()` or `@Validated(groups)`. Without a validator
/// such a parameter stops the start: a payload that was to be checked is
/// never taken unchecked.
///
/// A list (or another collection) the validator has no rules for is
/// checked element by element, a map value by value, and the first one
/// that breaks its rules is the one reported (`notes[1]`). A value the
/// validator has no rules for at all fails the message.
///
/// A `Stream<E>` parameter takes a stream payload element by element,
/// each read, converted and checked as an `E` as it comes (a failure is
/// the stream's error); any other payload is a stream of one. A `List<E>`
/// parameter of a stream payload waits for all its elements.
///
/// Spring (Java): `PayloadMethodArgumentResolver`.
final class PayloadArgumentResolver({
  ConversionService? conversionService,

  /// Reads the payload as the parameter's type first (JSON text as a
  /// class: `JsonMessageConverter`); `null`: none.
  final MessageConverter? messageConverter,

  /// Checks a `@Valid()` payload; `null`: a `@Valid()` parameter stops
  /// the start.
  final Validator? validator,
}) implements MessageArgumentResolver {
  /// Converts the payload to the parameter's type when the
  /// [messageConverter] does not read it; the shared default one, unless
  /// another is given.
  final ConversionService conversionService =
      conversionService ?? DefaultConversionService.sharedInstance;

  @override
  MessageArgument bind(
    IntrospectedParameter parameter,
    List<String> problems,
  ) {
    final validation = _validationOf(parameter);
    if (validation != null && validator == null) {
      problems.add(
        '$validation on parameter ${parameter.name} is checked by a '
        'validator, and its handler has none: declare a Validator bean (a '
        'MethodMessageHandler made by hand takes it as validator:)',
      );
    }
    final type = parameter.type;
    if (_isStream(type)) {
      return _streamArgument(parameter);
    }
    final payloadReader = _PayloadReader(
      this,
      parameter,
      'payload',
    );
    final elementReader = type is ListType<Object?>
        ? _PayloadReader(
            this,
            IntrospectedParameter(parameter.name, type: type.element),
            'element of the payload',
          )
        : null;
    return (message) {
      final payload = message.payload;
      if (payload is Stream<Object?> && !type.isInstance(payload)) {
        return _collect(
          payload,
          message,
          payloadReader,
          elementReader,
        );
      }
      return payloadReader.read(message);
    };
  }

  // A `Stream<E>` parameter: each element of a stream payload (or the one
  // value of any other) as an `E`.
  MessageArgument _streamArgument(IntrospectedParameter parameter) {
    final elementType = _elementTypeOf(parameter.type);
    final payloadReader = _PayloadReader(
      this,
      parameter,
      'payload',
    );
    final elementReader = _PayloadReader(
      this,
      IntrospectedParameter(
        parameter.name,
        type: elementType,
        annotations: parameter.annotations,
      ),
      'element of the payload',
    );
    return (message) {
      final payload = message.payload;
      if (payload == null) {
        return payloadReader.read(message);
      }
      final headers = message.headers;
      final elements = payload is Stream<Object?>
          ? payload
          : Stream<Object?>.value(payload);
      return elementType.capture(
        <E>() => elements.map<E>(
          (element) =>
              elementReader.read(GenericMessage(element, headers)) as E,
        ),
      );
    };
  }

  // A parameter that is no stream, of a stream payload: all the elements,
  // when the stream ends; those of a `List<E>` each as an `E`.
  static Future<Object?> _collect(
    Stream<Object?> payload,
    GenericMessage<Object?> message,
    _PayloadReader payloadReader,
    _PayloadReader? elementReader,
  ) async {
    final headers = message.headers;
    final elements = await payload.toList();
    final type = payloadReader._type;
    if (elementReader == null || type is! ListType<Object?>) {
      return payloadReader.read(GenericMessage(elements, headers));
    }
    final list = type.create([
      for (final element in elements)
        elementReader.read(GenericMessage(element, headers)),
    ]);
    return payloadReader.read(GenericMessage(list, headers));
  }

  // The annotation that asks for the payload of [parameter] to be
  // checked, as it is written; `null` when it has none.
  static String? _validationOf(IntrospectedParameter parameter) {
    for (final annotation in parameter.annotations) {
      if (annotation is Valid) {
        return '@Valid()';
      }
      if (annotation is Validated) {
        return '@Validated()';
      }
    }
    return null;
  }

  static bool _isStream(TypeInfo<Object?> type) =>
      type.type != Null &&
      type.capture(<X>() => <X>[] is List<Stream<Object?>?>);

  static TypeInfo<Object?> _elementTypeOf(TypeInfo<Object?> streamType) =>
      switch (streamType) {
        GenericType<Object?>(arguments: [final elementType, ...]) =>
          elementType,
        _ => const DynamicType(),
      };
}

// The payload as one parameter takes it, made once for the parameter.
final class _PayloadReader(
  PayloadArgumentResolver resolver,
  final IntrospectedParameter _parameter,
  String valueName,
) {
  final TypeInfo<Object?> _type = _parameter.type;

  final MessageConverter? _messageConverter = resolver.messageConverter;

  final ArgumentConversion _conversion = ArgumentConversion(
    _parameter,
    resolver.conversionService,
    valueName,
  );

  final Validator? _validator =
      PayloadArgumentResolver._validationOf(_parameter) == null
      ? null
      : resolver.validator;

  final List<Type> _validationGroups =
      _parameter.annotations.whereType<Validated>().firstOrNull?.value ??
      const [];

  Object? read(GenericMessage<Object?> message) {
    final payload = message.payload;
    final value = payload == null || _type.isInstance(payload)
        ? _conversion.convert(payload, message)
        : _readWithConverter(message) ??
              _conversion.convertPresent(payload, message);
    final validator = _validator;
    if (value != null && validator != null) {
      _validate(
        value,
        _parameter.name,
        validator,
        message,
      );
    }
    return value;
  }

  Object? _readWithConverter(GenericMessage<Object?> message) {
    try {
      return _messageConverter?.fromMessage(message, _type);
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(
        MessageConversionException(
          'Cannot read the payload as $_type for parameter '
          '${_parameter.name}',
          failedMessage: message,
          cause: error,
        ),
        stackTrace,
      );
    }
  }

  // Checks [value], named [name] in what it breaks. A collection is
  // looked into only when the validator has no rules for it as a whole.
  void _validate(
    Object value,
    String name,
    Validator validator,
    GenericMessage<Object?> message,
  ) {
    if (validator.supports(value)) {
      _validateSupported(
        value,
        name,
        validator,
        message,
      );
      return;
    }
    switch (value) {
      case Map<Object?, Object?>():
        for (final MapEntry(:key, value: element) in value.entries) {
          if (element != null) {
            _validate(
              element,
              '$name[$key]',
              validator,
              message,
            );
          }
        }
      case Iterable<Object?>():
        var index = 0;
        for (final element in value) {
          if (element != null) {
            _validate(
              element,
              '$name[$index]',
              validator,
              message,
            );
          }
          index++;
        }
      default:
        throw MessageHandlingException(
          'Parameter ${_parameter.name} is to be checked, and '
          '${validator.runtimeType} has no rules for a ${value.runtimeType}',
          failedMessage: message,
        );
    }
  }

  void _validateSupported(
    Object value,
    String name,
    Validator validator,
    GenericMessage<Object?> message,
  ) {
    final bindingResult = BeanPropertyBindingResult(value, name);
    if (_validationGroups.isNotEmpty && validator is SmartValidator) {
      validator.validateWithGroups(
        value,
        bindingResult,
        _validationGroups,
      );
    } else {
      validator.validate(value, bindingResult);
    }
    if (bindingResult.hasErrors) {
      throw MessageArgumentNotValidException(
        bindingResult,
        failedMessage: message,
      );
    }
  }
}
