import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/argument/argument_conversion.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';

/// `@Header('name')`: the header, converted to the parameter's type.
///
/// Spring (Java): `HeaderMethodArgumentResolver`.
final class HeaderArgumentResolver([ConversionService? conversionService])
    implements MessageArgumentResolver {
  /// Converts a header to the parameter's type; the shared default one,
  /// unless another is given.
  final ConversionService conversionService =
      conversionService ?? DefaultConversionService.sharedInstance;

  @override
  MessageArgument? bind(
    IntrospectedParameter parameter,
    List<String> problems,
  ) {
    final name = parameter.annotations.whereType<Header>().firstOrNull?.name;
    if (name == null) {
      return null;
    }
    final conversion = ArgumentConversion(
      parameter,
      conversionService,
      'header $name',
    );
    return (message) => conversion.convert(message.headers[name], message);
  }
}
