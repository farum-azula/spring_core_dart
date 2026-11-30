import 'package:ai_chat/src/generative_ui/components/book_card.dart';
import 'package:ai_chat/src/generative_ui/components/book_edition.dart';
import 'package:ai_chat/src/generative_ui/reservations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// One edition of a book: its format and whether a copy is on the shelf,
/// a button until an edition of its book is reserved, then marked when it
/// is the one.
class BookEditionView extends SpringStatelessWidget<(Reservations,)> {
  /// The view of [edition] of [card]; a tap runs [onTap].
  const BookEditionView(
    this.edition, {
    required this.card,
    required this.onTap,
    super.key,
  });

  /// What the model wrote.
  final BookEdition edition;

  /// The book it is an edition of, or `null` when the model put it
  /// elsewhere.
  final BookCard? card;

  /// Runs the edition's `onReserve` action; `null` when it has none.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (reservations,) = beans;
    final reserved = reservations.reserved[card?.title];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: OutlinedButton.icon(
        onPressed: reserved == null ? onTap : null,
        icon: reserved == edition.format
            ? const Icon(Icons.bookmark_added_outlined)
            : null,
        label: Text(
          edition.available
              ? '${edition.format}, on the shelf'
              : edition.format,
        ),
      ),
    );
  }
}
