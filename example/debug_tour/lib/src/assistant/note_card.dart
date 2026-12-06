import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The data of the component the model may answer with: the class is the
/// schema the model is told of.
@Introspected()
@JsonClassDescription('A card with one note')
class NoteCard {
  /// A card of [text].
  const NoteCard({required this.text});

  /// What the note says.
  @JsonPropertyDescription('The text of the note')
  @NotBlank()
  final String text;
}
