import 'package:spring_messaging_core/spring_messaging_core.dart';

/// Says the `String` a chat handler returns: keeps it in [said].
final class ChatReplies() implements MessageReturnValueHandler {
  final List<String> said = [];

  @override
  MessageReturnValueAction? bind(
    MessageReturnType returnType,
    List<String> problems,
  ) => returnType.type.type == String
      ? (value, message) => said.add('$value')
      : null;
}
