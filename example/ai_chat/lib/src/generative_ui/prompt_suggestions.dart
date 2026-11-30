import 'package:material_ui/material_ui.dart';

/// What to ask in the generative UI mode, one chip per component of the
/// catalog; a tap sends it.
class PromptSuggestions extends StatelessWidget {
  /// The chips; [onSend] gets the one tapped.
  const PromptSuggestions({required this.onSend, super.key});

  /// Sends a suggestion.
  final void Function(String text) onSend;

  static const _suggestions = [
    'What is the weather in Paris?',
    'List the steps to brew green tea.',
    'Recommend a book about the sea.',
    'Ask me to rate this app.',
  ];

  @override
  Widget build(BuildContext context) => Center(
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final suggestion in _suggestions)
          ActionChip(
            label: Text(suggestion),
            onPressed: () => onSend(suggestion),
          ),
      ],
    ),
  );
}
