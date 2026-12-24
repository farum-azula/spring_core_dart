// An ordinary application on a SQLite file: a migration, a repository, a
// transactional service. Nothing in it knows of a browser; the tests beside
// it start it in one, compiled with dart2js and with dart2wasm.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

import '../../../spring_gen/sqlite/web/app/notes_app.spring.dart';

@Table('notes')
class Note {
  const Note({required this.title, required this.writtenAt, this.id});

  @Id()
  final int? id;

  final String title;

  final DateTime writtenAt;
}

abstract interface class NoteRepository
    implements ListCrudRepository<Note, int> {
  Future<List<Note>> findByTitleStartingWithOrderByTitle(String prefix);
}

@Service()
class Notebook {
  const Notebook(this._notes, this._jdbc);

  final NoteRepository _notes;

  final JdbcClient _jdbc;

  @Transactional()
  Future<void> writeAll(List<String> titles) async {
    for (final title in titles) {
      await _notes.save(Note(title: title, writtenAt: DateTime.utc(2026)));
    }
  }

  Future<List<String>> titles(String prefix) async {
    final notes = await _notes.findByTitleStartingWithOrderByTitle(prefix);
    return [for (final note in notes) note.title];
  }

  Future<int> count() =>
      _jdbc.sql('SELECT count(*) FROM notes').query<int>().single();
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  await runApplicationAsync(args);
}
