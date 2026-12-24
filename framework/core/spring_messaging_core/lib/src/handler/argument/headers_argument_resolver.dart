import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/message_headers.dart';

/// `@Headers()` or a `MessageHeaders` parameter: every header.
///
/// Spring (Java): `HeadersMethodArgumentResolver`.
final class const HeadersArgumentResolver() implements MessageArgumentResolver {
  @override
  MessageArgument? bind(
    IntrospectedParameter parameter,
    List<String> problems,
  ) {
    final type = parameter.type;
    if (type.type != MessageHeaders &&
        !parameter.annotations.any((annotation) => annotation is Headers)) {
      return null;
    }
    if (!type.isInstance(MessageHeaders.none)) {
      problems.add(
        '@Headers() $type ${parameter.name} takes no MessageHeaders: '
        'declare it as MessageHeaders or Map<String, Object?>',
      );
    }
    return _headersOf;
  }

  static Object? _headersOf(GenericMessage<Object?> message) => message.headers;
}
