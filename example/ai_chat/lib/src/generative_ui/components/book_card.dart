import 'package:ai_chat/src/generative_ui/components/book_edition.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The data of a book. Its editions are components of their own
/// (`List<BookEdition>`, A2UI's `ChildList`): the model gives their ids,
/// the builder gets their data.
@Introspected()
@JsonClassDescription(
  'A book the library has, with the editions a reader can reserve',
)
class BookCard {
  /// The card.
  const BookCard({
    required this.title,
    required this.author,
    required this.editions,
  });

  /// The title of the book.
  @JsonPropertyDescription('The title of the book')
  @NotBlank()
  final String title;

  /// Who wrote it.
  @JsonPropertyDescription('The author of the book')
  @NotBlank()
  final String author;

  /// The editions a reader can reserve.
  @JsonPropertyDescription('The ids of its BookEdition components')
  @Length(min: 2, max: 4)
  final List<BookEdition> editions;
}
