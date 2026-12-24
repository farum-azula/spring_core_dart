import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/messaging_exception.dart';

/// A value as one parameter takes it: as it is when it already is of the
/// parameter's type, else converted. A missing one, or one that converts
/// to nothing (blank text, to a number), is `null` for a parameter that
/// may go without (a nullable one, an optional named one), else a
/// [MessageHandlingException]. Made once for the parameter; `_valueName`
/// names the value in a failure (`header author`).
///
/// Text names a value of an enum by its JSON form or its name, as they
/// are written first, then whatever the case: no converter is registered
/// for it. An enum the conversion service has a converter for is left to
/// that converter.
final class ArgumentConversion(
  final IntrospectedParameter _parameter,
  final ConversionService _conversionService,
  final String _valueName,
) {
  final TypeInfo<Object?> _type = _parameter.type;

  final bool _requiresValue =
      !_parameter.type.nullable &&
      (!_parameter.isNamed || _parameter.isRequired);

  // The values of the parameter's enum by the text that names each, when
  // text is read as an enum here; made with the first value to convert.
  late final Map<String, Enum>? _enumValues = switch (_type) {
    final EnumType<Enum> type
        when !_conversionService.canConvertType<String>(type.type) =>
      _namesOf(type),
    _ => null,
  };

  /// Whether text is ever taken: as it is, as a value of an enum, or by a
  /// converter of the conversion service. A parameter that is always given
  /// text (a destination variable) and takes none fails every message.
  bool get takesText =>
      _type.isInstance('') ||
      _type is EnumType<Enum> ||
      _conversionService.canConvertType<String>(_type.type);

  /// [value], read from [message], as the parameter takes it.
  Object? convert(Object? value, GenericMessage<Object?> message) {
    if (value == null) {
      return _missing(message);
    }
    return _type.isInstance(value) ? value : convertPresent(value, message);
  }

  /// [value], which is not of the parameter's type, converted to it.
  Object? convertPresent(Object value, GenericMessage<Object?> message) {
    final enumValues = _enumValues;
    final Object? converted;
    try {
      converted = value is String && enumValues != null
          ? _enumValue(enumValues, value)
          : _conversionService.convertTo(value, _type.type);
    } on Object catch (error, stackTrace) {
      Error.throwWithStackTrace(
        MessageConversionException(
          'Cannot convert the $_valueName to $_type for parameter '
          '${_parameter.name}',
          failedMessage: message,
          cause: error,
        ),
        stackTrace,
      );
    }
    return converted ?? _missing(message);
  }

  // The value [text] names, `null` for blank text.
  Enum? _enumValue(Map<String, Enum> values, String text) {
    final name = text.trim();
    if (name.isEmpty) {
      return null;
    }
    return values[name] ??
        values[name.toLowerCase()] ??
        (throw FormatException('No value of ${_type.type} is named so', text));
  }

  // Each value of [type] by its name in lower case, its name and its JSON
  // form: what is written as it is wins over what differs in case.
  static Map<String, Enum> _namesOf(EnumType<Enum> type) => {
    for (final value in type.values) value.name.toLowerCase(): value,
    for (final value in type.values) value.name: value,
    for (final value in type.values) '${type.toJsonValue(value)}': value,
  };

  // What the parameter gets without a value: nothing, when it may go
  // without one.
  Null _missing(GenericMessage<Object?> message) => _requiresValue
      ? throw MessageHandlingException(
          'No $_valueName for parameter ${_parameter.name}',
          failedMessage: message,
        )
      : null;
}
