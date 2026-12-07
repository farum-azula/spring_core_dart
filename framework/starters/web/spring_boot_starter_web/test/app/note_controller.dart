// An HTTP service interface served by the controller implementing it, as
// Spring MVC serves @HttpExchange interfaces: the routes come from the
// interface, the controller's overrides add their own annotations.
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

class Note {
  Note({required this.id, required this.text, this.done = false});

  final int id;
  final String text;
  final bool done;
}

class NewNote {
  NewNote({required this.text});

  @NotBlank()
  final String text;
}

@HttpExchange.of(url: '/api/notes', accept: [MediaType.applicationJson])
abstract interface class NoteApi {
  @GetExchange()
  List<Note> notes({@RequestParam('done') bool? done});

  @GetExchange('/{id}')
  Note find(@PathVariable() int id);

  @PostExchange.of(contentType: MediaType.applicationJson)
  Note add(@RequestBody() NewNote note);

  @PostExchange('/{id}/done')
  Note markDone(@PathVariable('id') int id);

  @DeleteExchange('/{id}')
  void remove(@PathVariable() int id);
}

@RestController()
class NoteController implements NoteApi {
  final _notes = <int, Note>{1: Note(id: 1, text: 'first')};

  @override
  List<Note> notes({bool? done}) => [
    for (final note in _notes.values)
      if (done == null || note.done == done) note,
  ];

  @override
  Note find(int id) =>
      _notes[id] ??
      (throw ResponseStatusException(HttpStatus.notFound, 'No note $id'));

  @override
  @ResponseStatus(HttpStatus.created)
  Note add(@Valid() NewNote note) {
    final id = _notes.length + 1;
    return _notes[id] = Note(id: id, text: note.text);
  }

  @override
  @RateLimiter('1/1m', name: 'notes-done', key: 'ip')
  Note markDone(int id) {
    final note = find(id);
    return _notes[id] = Note(id: id, text: note.text, done: true);
  }

  @override
  @ResponseStatus(HttpStatus.noContent)
  void remove(int id) => _notes.remove(id);
}
