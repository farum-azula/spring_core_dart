import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';

import 'notes.dart';

/// The Mini App's endpoints, under spring.telegram.mini-app.path (/api):
/// every request carries Telegram's init data, so the user is known and
/// never logs in; the notes are the same the bot keeps.
@RestController()
@RequestMapping('/api/notes')
class NotesController {
  NotesController(this.notes);

  final Notes notes;

  @GetMapping()
  List<Note> mine(@AuthenticationPrincipal() TelegramUser user) =>
      notes.of(user.id);

  @PostMapping()
  @ResponseStatus(HttpStatus.created)
  Note add(
    @RequestBody() @Valid() NewNote note,
    @AuthenticationPrincipal() TelegramUser user,
  ) => notes.add(user.id, note.text);

  // The id comes from the client: the note is looked up among the user's
  // own, never by its id alone.
  @PostMapping('/{id}/done')
  Note done(
    @PathVariable() int id,
    @AuthenticationPrincipal() TelegramUser user,
  ) {
    final note =
        notes.find(user.id, id) ??
        (throw ResponseStatusException(HttpStatus.notFound, 'No note $id'));
    return note..done = !note.done;
  }

  @DeleteMapping('/{id}')
  @ResponseStatus(HttpStatus.noContent)
  void delete(
    @PathVariable() int id,
    @AuthenticationPrincipal() TelegramUser user,
  ) => notes.of(user.id).removeWhere((note) => note.id == id);
}
