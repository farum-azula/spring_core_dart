import 'package:ai_chat/src/generative_ui/components/book_card.dart';
import 'package:ai_chat/src/generative_ui/components/book_edition.dart';
import 'package:ai_chat/src/generative_ui/functions/book_title.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The editions reserved from the books the model showed: the app's own
/// state, written by the `reserveEdition` action handler and read by the
/// editions' widgets. One reservation per title.
@ChangeNotifierComponent()
class Reservations {
  final _reserved = <String, String>{};

  /// The format reserved of each book, by the books' titles.
  Map<String, String> get reserved => Map.unmodifiable(_reserved);

  /// Reserves [edition] of [card], unless one of its title is reserved
  /// already.
  void reserve(BookCard card, BookEdition edition) =>
      _reserved.putIfAbsent(card.title, () => edition.format);

  /// The format reserved of a book, or `none`: an A2UI function the
  /// surfaces may call, and the model too (`callRendererFunction`), since
  /// the reservations are on the device and not in the conversation.
  @A2uiFunctionMapping(
    description: 'The format reserved of a book, or none',
    allowedCallers: AllowedCallers.rendererOrAgent,
  )
  String reservationOf(BookTitle book) => _reserved[book.title] ?? 'none';

  /// Forgets every reservation, for a new conversation.
  void clear() => _reserved.clear();
}
