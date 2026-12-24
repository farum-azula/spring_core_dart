import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'journal.dart';
import 'note.dart';

/// What `GenericMessagingTemplateTest` sends to.
@Controller()
class TemplateController(final Journal _journal) {
  @SendTo()
  @MessageMapping('template/echo')
  GenericMessage<Object?> echo(GenericMessage<Object?> message) => message;

  @SendTo()
  @MessageMapping('template/shout')
  Note shout(Note note) => Note(note.text.toUpperCase(), author: note.author);

  @SendTo()
  @MessageMapping('template/first')
  GenericMessage<Note> first() => GenericMessage(const Note('milk'));

  @SendTo()
  @MessageMapping('template/malformed')
  GenericMessage<String> malformed() => GenericMessage('{"text": ', const {
    MessageHeaders.contentTypeHeader: 'application/json',
  });

  @SendTo()
  @MessageMapping('template/fail')
  String fail() => throw StateError('closed');

  @MessageMapping('template/journal')
  void journal(String text, @Headers() MessageHeaders headers) => _journal
      .entries
      .add('$text by ${headers['author']}, page ${headers['page']}');

  @MessageMapping('inbox')
  void inbox(String text) => _journal.entries.add('inbox: $text');
}
