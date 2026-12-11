import 'package:ai_chat/src/generative_ui/functions/celsius.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The app's A2UI functions declared as beans. A surface calls one from a
/// component's property: `summary=fahrenheit(degrees=21)` in a
/// `WeatherCard` is drawn as `70 °F`, the renderer runs it, the model is
/// not asked again. (`Reservations.reservationOf` is the annotated form.)
@Configuration()
class FunctionBeans {
  /// A Celsius temperature in Fahrenheit, for the surfaces alone (the
  /// renderer is the only caller by default).
  @Bean()
  A2uiFunction<Celsius, String> fahrenheit() => A2uiFunction(
    'fahrenheit',
    (celsius) => '${(celsius.degrees * 9 / 5 + 32).round()} °F',
  );
}
