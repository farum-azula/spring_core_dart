import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'chat_command.dart';

/// Compiles `@ChatCommand('hello')`: the messages whose header `command`
/// is `hello`, which is their routing key too. It counts how often its
/// routes were asked.
final class ChatCommandRouteCompiler() implements MessageRouteCompiler {
  int matchCount = 0;

  @override
  MessageRoute? compile(
    MessageMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    if (mapping is! ChatCommand) {
      return null;
    }
    final command = mapping.destination ?? '';
    if (command.contains(' ')) {
      problems.add('a command has no space');
      return null;
    }
    return _ChatCommandRoute(command, this);
  }
}

final class const _ChatCommandRoute(
  final String _command,
  final ChatCommandRouteCompiler _compiler,
) implements MessageRoute {
  @override
  int get order => 0;

  @override
  int get specificity => 0;

  @override
  Object get ambiguityKey => 'command $_command';

  @override
  String get description => "@ChatCommand('$_command')";

  @override
  Set<Object> get routingKeys => {_command};

  @override
  Future<Map<String, String>?> match(GenericMessage<Object?> message) async {
    _compiler.matchCount++;
    return message.headers['command'] == _command ? const {} : null;
  }
}
