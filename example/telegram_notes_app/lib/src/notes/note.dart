/// A note of the user, as the server sends it.
final class Note {
  Note(this.id, this.text, this.done);

  final int id;
  final String text;
  final bool done;
}

/// A note to add.
final class NewNote {
  NewNote(this.text);

  final String text;
}
