import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import '../app/note.dart';
import '../protocol/chat_command.dart';
import '../protocol/chatter.dart';
import 'limited.dart';

/// Every handler is a mistake the build cannot see, by itself or together
/// with the one before it.
@Controller()
class BrokenController() {
  @MessageMapping('broken/same')
  void sound() {}

  @MessageMapping('broken/same')
  void same() {}

  @MessageMapping('broken/notes/{id}/tags')
  void tagsOf() {}

  @MessageMapping('broken/notes/{note}/tags')
  void tagsOfTheSame() {}

  @MessageMapping('broken/result')
  String result() => 'nowhere to go';

  @SendTo(['broken/board'])
  @MessageMapping('broken/send-to')
  String sendTo() => 'nothing to send through';

  @MessageMapping('broken/first')
  @MessageMapping('broken/second')
  void twice() {}

  @ChatCommand('hello')
  void command() {}

  @Limited(0)
  @MessageMapping('broken/limited')
  void limited() {}

  @MessageMapping('broken/who')
  void who(Chatter? chatter) {}

  @MessageMapping('broken/unchecked')
  void unchecked(@Valid() Note note) {}

  @MessageMapping('broken/notes/{note}')
  void variable(@DestinationVariable() Note note) {}

  @MessageExceptionHandler<StateError>()
  void mismatch(String text) {}

  @MessageExceptionHandler()
  void nameless(Chatter chatter) {}

  @MessageExceptionHandler()
  void noteThrown(Note thrown) {}

  @MessageExceptionHandler()
  void noteThrownAgain(Note thrown) {}
}
