// The `constant` and `defaultValue` texts of a `@PropertyMapping`,
// converted while the build runs: a number, a flag, an enum value or a
// duration becomes a Dart literal, a date or a URI a static field parsed
// once, and a text no rule knows fails the build instead of the first
// call. A type the built-in rules do not know goes through a mapping
// method from `String`, as any other value.
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart';
// The build checks the texts with the runtime's own parsers.
import 'package:spring_core_dart/context.dart' show DecimalPattern;
import 'package:spring_core_dart/mapping.dart';
import 'package:spring_core_dart_generator/src/core/builder/closest_name.dart';
import 'package:spring_core_dart_generator/src/mapping/mapped_types.dart';
import 'package:spring_core_dart_generator/src/mapping/mapper_scope.dart';
import 'package:spring_core_dart_generator/src/mapping/mapping_model.dart';
import 'package:spring_core_dart_generator/src/mapping/value_conversions.dart';

/// The value of the text [text] (a `constant` or `defaultValue`, named
/// [attribute]) for the type [target]; [request] gives the conversion from
/// `String` for the types the rules here do not know. Throws a
/// [MappingProblem] for a text the type cannot hold.
ValueCode constantValue(
  MapperScope scope,
  String text,
  DartType target, {
  required String attribute,
  required ConversionRequest Function(DartType source, DartType target) request,
  String? dateFormat,
  String? numberFormat,
}) {
  final type = scope.nonNull(target);
  Never refuse(String reason) => throw MappingProblem(
    "$attribute '$text' cannot be a ${show(type)}: $reason.",
  );
  T parsed<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException catch (error) {
      refuse(error.message);
    } on ArgumentError catch (error) {
      refuse('${error.message}');
    }
  }

  if (type.isDartCoreString || type.isDartCoreObject || type is DynamicType) {
    return (code) => code.emission.string(text);
  }
  if (type.isDartCoreInt || type.isDartCoreDouble || type.isDartCoreNum) {
    final value = numberFormat != null
        ? parsed(() => DecimalPattern(numberFormat).parse(text))
        : type.isDartCoreInt
        ? parsed(() => MappingConversions.parseInt(text))
        : parsed(() => num.parse(text.trim()));
    if (type.isDartCoreInt && value is! int) {
      if (value == value.truncate()) {
        return (code) => literalNum(value.toInt());
      }
      refuse('it has a fraction');
    }
    if (type.isDartCoreDouble) {
      return (code) => literalNum(value.toDouble());
    }
    return (code) => literalNum(value);
  }
  if (type.isDartCoreBool) {
    final value = parsed(() => MappingConversions.parseBool(text));
    return (code) => literalBool(value);
  }
  if (type case InterfaceType(:final EnumElement element)) {
    final names = [
      for (final constant in element.constants) ?constant.name,
    ];
    final wanted = text.trim();
    final name =
        names.where((n) => n == wanted).firstOrNull ??
        names.where((n) => _lenient(n) == _lenient(wanted)).firstOrNull;
    if (name == null) {
      final closest = closestName(wanted, names);
      refuse(
        '${element.displayName} has no such value'
        '${closest == null ? '' : "; did you mean '$closest'?"}'
        ' Values: ${names.join(', ')}',
      );
    }
    return (code) => code.type(type).property(name);
  }
  if (type case InterfaceType(:final element) when element.library.isInSdk) {
    switch (element.name) {
      case 'Duration':
        final value = parsed(() => MappingConversions.parseDuration(text));
        return (code) => code.type(type).constInstance([], {
          'microseconds': literalNum(value.inMicroseconds),
        });
      case 'BigInt':
        parsed(() => BigInt.parse(text.trim()));
        return _parsedOnce(scope, type, 'BigInt', text.trim());
      case 'Uri':
        parsed(() => Uri.parse(text.trim()));
        return _parsedOnce(scope, type, 'Uri', text.trim());
      case 'DateTime':
        final value = dateFormat != null
            ? parsed(() => MappingDateFormat(dateFormat).parse(text))
            : parsed(() => DateTime.parse(text.trim()));
        return _parsedOnce(scope, type, 'DateTime', value.toIso8601String());
    }
  }
  final convert = const ValueConversions().find(
    request(scope.typeProvider.stringType, type),
  );
  if (convert == null) {
    refuse(
      'no conversion from String to ${show(type)}. Declare a method '
      '`${show(type)} map(String value)` in the mapper (or in a mapper of '
      'uses:), or use an expression',
    );
  }
  return (code) => convert(code, code.emission.string(text));
}

// A static field holding `Type.parse(text)`, parsed once.
ValueCode _parsedOnce(
  MapperScope scope,
  InterfaceType type,
  String name,
  String text,
) {
  final field = scope.staticField(
    '${_decapitalize(name)}Constant',
    (code) => code.type(type),
    (code) =>
        code.type(type).property('parse').call([code.emission.string(text)]),
  );
  return (code) => refer(field);
}

String _lenient(String name) =>
    name.replaceAll(RegExp('[-_ ]'), '').toLowerCase();

String _decapitalize(String name) =>
    '${name[0].toLowerCase()}${name.substring(1)}';
