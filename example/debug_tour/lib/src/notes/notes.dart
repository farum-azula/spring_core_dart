import 'package:debug_tour/src/notes/note.dart';
import 'package:debug_tour/src/notes/note_repository.dart';
import 'package:spring_boot_starter_flutter_signals/spring_boot_starter_flutter_signals.dart';

/// The notes as the screens show them: followed state, read again from
/// the repository after each change.
@Service()
class Notes {
  /// The notes of [repository].
  Notes(this.repository);

  /// Where the notes are kept.
  final NoteRepository repository;

  /// The notes read last.
  @Signal()
  List<Note> all = [];

  /// How many there are: a widget that shows it is built again only when
  /// it changes.
  @Computed()
  int get count => all.length;

  /// Reads the notes again.
  Future<void> load() async => all = await repository.findAll();

  /// Reads the notes once the application has started.
  @EventListener()
  Future<void> onReady(ApplicationReadyEvent event) => load();

  /// Saves a note of [text] and reads the notes again.
  Future<void> add(String text) async {
    await repository.save(Note(text: text));
    await load();
  }
}
