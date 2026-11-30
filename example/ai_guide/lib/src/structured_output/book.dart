import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// A book as the model describes it.
@Introspected()
@JsonClassDescription('A published book')
class Book {
  const Book({
    required this.title,
    required this.author,
    required this.year,
    required this.genres,
  });

  @JsonPropertyDescription('The title, as printed on the cover')
  final String title;

  @JsonPropertyDescription("The author's full name")
  final String author;

  @JsonPropertyDescription('The year of the first edition')
  final int year;

  @JsonPropertyDescription('One to three genres, in lower case')
  @Length(min: 1, max: 3)
  final List<String> genres;

  @override
  String toString() => '$title by $author ($year), $genres';
}
