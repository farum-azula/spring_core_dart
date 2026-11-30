import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The data of the weather card. The model writes it as a component of
/// the app's catalog: the class is the component's schema, its
/// descriptions and constraints told to the model, and its builder gets
/// this object, not JSON.
@Introspected()
@JsonClassDescription("A card with one city's weather")
class WeatherCard {
  /// The card.
  const WeatherCard({
    required this.city,
    required this.condition,
    required this.temperature,
    this.summary,
  });

  /// The city.
  @JsonPropertyDescription('The city')
  @NotBlank()
  final String city;

  /// The sky, in a word.
  @JsonPropertyDescription('One word: sunny, cloudy, rainy, snowy or stormy')
  @NotBlank()
  final String condition;

  /// The temperature in degrees Celsius.
  @JsonPropertyDescription('The temperature in degrees Celsius')
  @Min(-90)
  @Max(60)
  final int temperature;

  /// A sentence about the day.
  @JsonPropertyDescription('One short sentence about the day')
  final String? summary;
}
