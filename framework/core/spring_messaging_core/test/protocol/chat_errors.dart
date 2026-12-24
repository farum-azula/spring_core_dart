import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'chat_controller_advice.dart';

/// What the chat says of a failure; its results are a chat handler's to
/// handle, and no other's.
@ChatControllerAdvice()
class ChatErrors() {
  @MessageExceptionHandler()
  String closed(StateError error) => 'The chat is ${error.message}';
}
