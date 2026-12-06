import 'package:debug_tour/src/notes/note.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

/// The notes on SQLite: the generator writes the implementation.
abstract interface class NoteRepository
    implements ListCrudRepository<Note, int> {
  /// The notes whose text contains [text], in any case.
  Future<List<Note>> findByTextContainingIgnoreCase(String text);
}
