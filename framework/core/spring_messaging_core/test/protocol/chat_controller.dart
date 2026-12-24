import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'chat_command.dart';
import 'chatter.dart';

/// Chat commands, and a plain mapping beside them.
@Controller()
class ChatController() {
  @ChatCommand('hello')
  String hello(Chatter chatter) => 'Hello, ${chatter.name}!';

  @ChatCommand('closed')
  String closed() => throw StateError('closed');

  @ChatCommand('unsupported')
  String unsupported() => throw UnsupportedError('no drafts');

  @SendTo()
  @ChatCommand('whisper')
  String whisper() => 'only to you';

  @ChatCommand('topic')
  String topic(@Header('topic') String topic, String speaker) =>
      '$topic, says $speaker';

  @MessageMapping('chat/log')
  void log(String line) {}
}
