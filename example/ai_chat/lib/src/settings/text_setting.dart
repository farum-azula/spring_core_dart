import 'package:material_ui/material_ui.dart';

/// A text setting: a field that starts with [initial] and hands every
/// change to [onChanged].
class TextSetting extends StatefulWidget {
  /// The field of [label].
  const TextSetting({
    required this.label,
    required this.initial,
    required this.onChanged,
    this.maxLines = 1,
    super.key,
  });

  /// What it sets.
  final String label;

  /// The value when the field opens.
  final String initial;

  /// Gets the text after each change.
  final ValueChanged<String> onChanged;

  /// The lines the field shows.
  final int maxLines;

  @override
  State<TextSetting> createState() => _TextSettingState();
}

class _TextSettingState extends State<TextSetting> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    minLines: 1,
    maxLines: widget.maxLines,
    decoration: InputDecoration(
      labelText: widget.label,
      border: const OutlineInputBorder(),
    ),
    onChanged: widget.onChanged,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }
}
