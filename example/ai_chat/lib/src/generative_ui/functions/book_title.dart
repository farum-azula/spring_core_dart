import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The arguments of the `reservationOf` function: a book's title.
@Introspected()
class BookTitle {
  /// The arguments.
  const BookTitle({required this.title});

  /// The title of the book, as its BookCard shows it.
  @JsonPropertyDescription('The title of the book, as its BookCard shows it')
  @NotBlank()
  final String title;
}
