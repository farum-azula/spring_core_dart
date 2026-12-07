import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';

/// A note of a user.
final class Note {
  Note(this.id, this.text);

  final int id;
  final String text;
  bool done = false;
}

/// A note to add, as the Mini App sends it.
final class NewNote {
  NewNote(this.text);

  @NotBlank()
  final String text;
}

/// The notes of every user, in memory.
@Service()
class Notes {
  final _byUser = <int, List<Note>>{};
  var _next = 1;

  List<Note> of(int user) => _byUser[user] ??= [];

  Note add(int user, String text) {
    final note = Note(_next++, text);
    of(user).add(note);
    return note;
  }

  Note? find(int user, int id) =>
      of(user).where((note) => note.id == id).firstOrNull;

  int get count => _byUser.values.fold(0, (sum, list) => sum + list.length);
}
