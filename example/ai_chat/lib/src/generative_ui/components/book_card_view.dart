import 'package:ai_chat/src/generative_ui/components/book_card.dart';
import 'package:ai_chat/src/generative_ui/components/component_card.dart';
import 'package:ai_chat/src/generative_ui/reservations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// A book: its title, its author, its editions (built by the catalog from
/// their own components) and, once one is reserved, which.
class BookCardView extends SpringStatelessWidget<(Reservations,)> {
  /// The view of [card] with the widgets of its [editions].
  const BookCardView(this.card, {required this.editions, super.key});

  /// What the model wrote.
  final BookCard card;

  /// The editions' widgets, in order.
  final List<Widget> editions;

  @override
  Widget build(BuildContext context) {
    final (reservations,) = beans;
    final reserved = reservations.reserved[card.title];
    final text = Theme.of(context).textTheme;
    return ComponentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(card.title, style: text.titleMedium),
          Text(card.author, style: text.bodyMedium),
          const SizedBox(height: 8),
          ...editions,
          if (reserved != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Reserved: $reserved.'),
            ),
        ],
      ),
    );
  }
}
