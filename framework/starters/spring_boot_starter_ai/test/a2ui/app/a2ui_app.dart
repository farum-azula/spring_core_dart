// An application that answers with A2UI surfaces from a server: its
// components are schemas over introspected classes (the generator
// describes them in ../../spring_gen/a2ui/app/a2ui_app.spring.dart, from `dart run
// build_runner build`), the starter makes them its catalog, and a
// controller of its own streams the agent's reply as server-sent events.
import 'package:spring_boot_starter_ai/a2ui.dart';
import 'package:spring_boot_starter_ai/a2ui_agent.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

import '../../spring_gen/a2ui/app/a2ui_app.spring.dart';

/// One city's weather, with the days of its forecast.
@Introspected()
@JsonClassDescription("A card with one city's weather")
class WeatherCard {
  /// The card.
  const WeatherCard({
    required this.city,
    required this.temperature,
    this.forecast = const [],
  });

  /// The city.
  @JsonPropertyDescription('The name of the city')
  @NotBlank()
  final String city;

  /// The temperature now.
  @JsonPropertyDescription('The temperature in degrees Celsius')
  @Min(-90)
  @Max(60)
  final int temperature;

  /// The days of the forecast.
  @JsonPropertyDescription('The ids of its ForecastDay components')
  @Length(max: 7)
  final List<ForecastDay> forecast;
}

/// One day of a forecast, tapped for its details.
@Introspected()
class ForecastDay {
  /// The day.
  const ForecastDay({required this.day, required this.high, this.onDetails});

  /// The day's name.
  @JsonPropertyDescription('The name of the day')
  @NotBlank()
  final String day;

  /// The highest temperature of the day.
  final int high;

  /// What a tap on the day does.
  @A2uiAction()
  @JsonPropertyDescription('What a tap on the day does')
  final DayDetails? onDetails;
}

/// The context of asking for a day's details.
@Introspected()
class DayDetails {
  /// The context.
  const DayDetails({this.note});

  /// A note the model adds, a few words.
  @Length(max: 20)
  final String? note;
}

/// A note the user writes: bound two ways.
@Introspected()
class NoteField {
  /// The field.
  NoteField({required this.label, this.text = ''});

  /// The field's label.
  @NotBlank()
  final String label;

  /// What the user wrote.
  @A2uiBinding()
  @Length(max: 200)
  String text;
}

/// The arguments of the temperature felt in the wind.
@Introspected()
@JsonClassDescription('The temperature felt in the wind')
class WindChill {
  /// The arguments.
  const WindChill({required this.temperature, required this.wind});

  /// The temperature in degrees Celsius.
  @Min(-90)
  @Max(60)
  final int temperature;

  /// The wind in km/h.
  @Min(0)
  final int wind;
}

/// A tag whose field's name is no A2UI identifier (no bean: a catalog of
/// it fails).
@Introspected()
class PriceTag {
  /// The tag.
  const PriceTag({required this.amount$});

  /// The amount.
  final String amount$;
}

/// A note whose binding is final (no bean: a catalog of it fails).
@Introspected()
class FixedNote {
  /// The note.
  const FixedNote({required this.text});

  /// What the user wrote.
  @A2uiBinding()
  final String text;
}

/// A label renamed in JSON to a name that is no A2UI identifier (no bean:
/// a catalog of it fails).
@Introspected()
class DashedLabel {
  /// The label.
  const DashedLabel({required this.text});

  /// The label's text.
  @JsonProperty('display-label')
  final String text;
}

/// A day whose action's context is no introspected class (no bean: a
/// catalog of it fails).
@Introspected()
class BrokenDay {
  /// The day.
  const BrokenDay({this.onTap});

  /// What a tap does.
  @A2uiAction()
  final String? onTap;
}

/// The weather's components and function, as schemas: the server tells
/// the model of them, and a client draws them.
@Configuration()
class WeatherComponents {
  /// A city's card.
  @Bean()
  A2uiComponentSchema<WeatherCard> weatherCard() => const A2uiComponentSchema();

  /// A day of the forecast.
  @Bean()
  A2uiComponentSchema<ForecastDay> forecastDay() => const A2uiComponentSchema();

  /// A note.
  @Bean()
  A2uiComponentSchema<NoteField> noteField() =>
      const A2uiComponentSchema(description: 'A note the user writes');

  /// The wind chill, which a surface computes from its values.
  @Bean()
  A2uiFunction<WindChill, int> windChill() => A2uiFunction(
    'windChill',
    (chill) => chill.temperature - chill.wind ~/ 5,
  );
}

/// The application's endpoint of the agent: its path and its security are
/// the application's; the agent issues the conversations' ids. An
/// application with users passes the authenticated user's name as the
/// owner (`owner: authentication.name`), so a conversation is continued
/// by its user alone.
@RestController()
@RequestMapping('/assistant')
class AssistantController {
  /// The controller of the application's `A2uiAgent`.
  AssistantController(this._agent);

  final A2uiAgent _agent;

  /// The agent's reply to [message], as server-sent events.
  @PostMapping()
  EventStream<A2uiAgentEvent> reply(
    @RequestBody() A2uiClientMessage message,
  ) => _agent.reply(message);
}

@SpringBootApplication()
void main(List<String> args) => runApplication(args);
