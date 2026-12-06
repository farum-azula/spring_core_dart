import 'package:debug_tour/src/assistant/note_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The components the model may use, as beans: the starter's `a2uiCatalog`
/// bean gathers them.
@Configuration()
class NoteComponents {
  /// A [NoteCard] drawn as a card.
  @Bean()
  A2uiComponent<NoteCard> noteCard() => A2uiComponent(
    (card, ui) => Card(child: ListTile(title: Text(card.text))),
  );
}
