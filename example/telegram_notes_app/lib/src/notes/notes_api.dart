import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';
import 'package:telegram_notes_app/src/notes/note.dart';

/// The notes endpoints of the bot's server: no base URL, so the calls go
/// to the page's origin (the server that served the app), with Telegram's
/// init data.
@HttpExchange.of(url: '/api/notes')
abstract interface class NotesApi {
  @GetExchange()
  Future<List<Note>> mine();

  @PostExchange()
  Future<Note> add(@RequestBody() NewNote note);

  @PostExchange('/{id}/done')
  Future<Note> done(@PathVariable() int id);

  @DeleteExchange('/{id}')
  Future<void> delete(@PathVariable() int id);
}
