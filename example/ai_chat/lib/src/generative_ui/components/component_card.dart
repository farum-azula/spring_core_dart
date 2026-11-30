import 'package:material_ui/material_ui.dart';

/// The frame of a component on its own in a surface: a card at the
/// start of the conversation's column, no wider than a message.
class ComponentCard extends StatelessWidget {
  /// The card around [child].
  const ComponentCard({required this.child, super.key});

  /// The component's content.
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 6),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}
