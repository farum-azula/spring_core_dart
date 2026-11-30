import 'package:ai_chat/src/generative_ui/components/component_card.dart';
import 'package:ai_chat/src/generative_ui/components/rating.dart';
import 'package:material_ui/material_ui.dart';

/// A star rating: a tap on a star sets the stars, the button sends them.
class RatingView extends StatelessWidget {
  /// The view of [rating]; [onStars] gets the stars tapped, [onSend]
  /// runs the send action.
  const RatingView(
    this.rating, {
    required this.onStars,
    required this.onSend,
    super.key,
  });

  /// What the model wrote, with the stars the user gave.
  final Rating rating;

  /// Writes the stars tapped.
  final void Function(int stars) onStars;

  /// Runs the rating's `onSend` action; `null` when it has none.
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) => ComponentCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rating.label, style: Theme.of(context).textTheme.titleMedium),
        Row(
          children: [
            for (var star = 1; star <= 5; star++)
              IconButton(
                tooltip: '$star of 5',
                onPressed: () => onStars(star),
                icon: Icon(
                  star <= rating.stars ? Icons.star : Icons.star_border,
                ),
              ),
            const Spacer(),
            FilledButton.tonal(onPressed: onSend, child: const Text('Send')),
          ],
        ),
      ],
    ),
  );
}
