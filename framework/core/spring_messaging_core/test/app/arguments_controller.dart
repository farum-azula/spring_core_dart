import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'note.dart';
import 'priority.dart';
import 'signed.dart';

/// The parameters `ArgumentsTest` asks about; each handler answers with
/// what it was given.
@SendTo()
@Controller()
class ArgumentsController() {
  @MessageMapping('arguments/payload')
  String payload(@Payload() int count) => 'count $count';

  @MessageMapping('arguments/unannotated')
  String unannotated(Note note) => 'note ${note.text} by ${note.author}';

  @MessageMapping('arguments/header')
  String header(@Header('author') String writer) => 'by $writer';

  @MessageMapping('arguments/optional-headers')
  String optionalHeaders(
    @Header('author') String? author, {
    @Header('page') int page = 1,
  }) => 'by $author, page $page';

  @MessageMapping('arguments/headers')
  String headers(@Headers() MessageHeaders headers) =>
      'by ${headers['author']} to ${headers.destination}';

  @MessageMapping('arguments/message')
  String message(GenericMessage<Note> message) =>
      'note ${message.payload.text} to ${message.headers.destination}';

  @MessageMapping('arguments/error')
  String error(ErrorMessage message) => 'error: ${message.payload}';

  @MessageMapping('arguments/notes/{id}')
  String variable(@DestinationVariable('id') int noteId) => 'note $noteId';

  @MessageMapping('arguments/priorities/{priority}')
  String priority(@DestinationVariable() Priority priority) =>
      'priority ${priority.name}';

  @MessageMapping('arguments/valid')
  String valid(@Valid() Note note) => 'valid ${note.text}';

  @MessageMapping('arguments/valid-notes')
  String validNotes(@Valid() List<Note> notes) => 'valid ${notes.length}';

  @MessageMapping('arguments/signed')
  String signed(@Validated([Signed]) Note note) => 'signed by ${note.author}';
}
