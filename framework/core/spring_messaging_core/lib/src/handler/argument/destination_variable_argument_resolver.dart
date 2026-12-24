import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/argument/argument_conversion.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';

/// `@DestinationVariable()`: a variable of the matched destination,
/// converted to the parameter's type. A variable is text, so a parameter
/// of a type nothing makes of text stops the start.
///
/// Spring (Java): `DestinationVariableMethodArgumentResolver`.
final class DestinationVariableArgumentResolver([
  ConversionService? conversionService,
]) implements MessageArgumentResolver {
  /// Converts a variable to the parameter's type; the shared default
  /// one, unless another is given.
  final ConversionService conversionService =
      conversionService ?? DefaultConversionService.sharedInstance;

  @override
  MessageArgument? bind(
    IntrospectedParameter parameter,
    List<String> problems,
  ) {
    final annotation = parameter.annotations
        .whereType<DestinationVariable>()
        .firstOrNull;
    if (annotation == null) {
      return null;
    }
    final name = annotation.name ?? parameter.name;
    final conversion = ArgumentConversion(
      parameter,
      conversionService,
      'destination variable {$name}',
    );
    if (!conversion.takesText) {
      problems.add(
        '@DestinationVariable() parameter ${parameter.name} is a '
        '${parameter.type}, and a variable of a destination is text that '
        'nothing converts to it: take a String, a number, a bool, an enum, '
        'or register a converter from String with the ConversionService',
      );
    }
    return (message) =>
        conversion.convert(message.headers.destinationVariables[name], message);
  }
}
