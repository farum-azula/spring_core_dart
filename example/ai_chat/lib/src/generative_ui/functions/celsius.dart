import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The arguments of the `fahrenheit` function: a temperature in degrees
/// Celsius. The class is the function's schema for the model, as a
/// component's data class is the component's.
@Introspected()
@JsonClassDescription('A temperature in degrees Fahrenheit, as text')
class Celsius {
  /// The arguments.
  const Celsius({required this.degrees});

  /// The temperature in degrees Celsius.
  @JsonPropertyDescription('The temperature in degrees Celsius')
  @Min(-90)
  @Max(60)
  final num degrees;
}
