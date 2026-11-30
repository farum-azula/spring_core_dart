import 'package:ai_chat/src/generative_ui/components/component_card.dart';
import 'package:ai_chat/src/generative_ui/components/weather_card.dart';
import 'package:material_ui/material_ui.dart';

/// The weather card: the sky's icon, the city, the temperature and the
/// model's sentence.
class WeatherCardView extends StatelessWidget {
  /// The view of [card].
  const WeatherCardView(this.card, {super.key});

  /// What the model wrote.
  final WeatherCard card;

  static const _icons = {
    'sunny': Icons.wb_sunny_outlined,
    'cloudy': Icons.cloud_outlined,
    'rainy': Icons.umbrella_outlined,
    'snowy': Icons.ac_unit,
    'stormy': Icons.thunderstorm_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ComponentCard(
      child: Row(
        children: [
          Icon(
            _icons[card.condition.trim().toLowerCase()] ?? Icons.cloud_outlined,
            size: 48,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(card.city, style: text.titleLarge),
                Text(
                  '${card.temperature} °C, ${card.condition}',
                  style: text.headlineSmall,
                ),
                if (card.summary case final summary?) Text(summary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
