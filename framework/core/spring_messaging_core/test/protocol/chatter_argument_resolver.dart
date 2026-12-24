import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/spring_messaging_core.dart';

import 'chatter.dart';

/// A `Chatter` parameter: the header `chatter` of the message.
final class const ChatterArgumentResolver() implements MessageArgumentResolver {
  @override
  MessageArgument? bind(
    IntrospectedParameter parameter,
    List<String> problems,
  ) {
    if (parameter.type.type != Chatter) {
      return null;
    }
    if (parameter.type.nullable) {
      problems.add('a Chatter is never missing: ${parameter.name} is nullable');
    }
    return (message) => Chatter(message.headers['chatter']! as String);
  }
}
