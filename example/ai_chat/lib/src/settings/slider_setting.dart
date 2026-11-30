import 'package:material_ui/material_ui.dart';

/// A number setting: its label and value above a slider.
class SliderSetting extends StatelessWidget {
  /// The slider of [value] from [min] to [max] in [divisions] steps.
  const SliderSetting({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    this.fractionDigits = 2,
    super.key,
  });

  /// What it sets.
  final String label;

  /// The value now.
  final double value;

  /// The smallest value.
  final double min;

  /// The largest value.
  final double max;

  /// How many steps there are from [min] to [max].
  final int divisions;

  /// The digits shown after the point.
  final int fractionDigits;

  /// Gets each value the user slides to.
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label: ${value.toStringAsFixed(fractionDigits)}'),
      Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: divisions,
        label: value.toStringAsFixed(fractionDigits),
        onChanged: onChanged,
      ),
    ],
  );
}
