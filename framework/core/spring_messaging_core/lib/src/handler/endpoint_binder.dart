import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/argument/payload_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';
import 'package:spring_messaging_core/src/handler/return_value/message_return_type.dart';
import 'package:spring_messaging_core/src/handler/return_value/message_return_value_handler.dart';

/// Binds an endpoint at start: asks the argument resolvers for each of
/// its parameters and the return value handlers for its result, each
/// chain in order, the first that takes it. What is wrong with the
/// endpoint goes into the problems given, which its registrar names
/// after it.
final class EndpointBinder(
  final List<MessageArgumentResolver> _argumentResolvers,
  final PayloadArgumentResolver _payloadArgumentResolver,
  final List<MessageReturnValueHandler> _returnValueHandlers,
) {
  /// The arguments of the parameters of [endpoint], in order.
  List<MessageArgument> argumentsOf(
    MessageEndpoint endpoint,
    List<String> problems,
  ) => [
    for (final parameter in endpoint.parameters)
      resolverArgumentOf(parameter, problems) ??
          payloadArgumentOf(parameter, problems),
  ];

  /// The argument of [parameter] as the first resolver that takes it
  /// fills it; `null` when none does, and the parameter is the payload's.
  MessageArgument? resolverArgumentOf(
    IntrospectedParameter parameter,
    List<String> problems,
  ) {
    for (final resolver in _argumentResolvers) {
      final argument = resolver.bind(parameter, problems);
      if (argument != null) {
        return argument;
      }
    }
    return null;
  }

  /// The argument of [parameter] as the payload.
  MessageArgument payloadArgumentOf(
    IntrospectedParameter parameter,
    List<String> problems,
  ) => _payloadArgumentResolver.bind(parameter, problems);

  /// What is done with the results of [endpoint], by the first handler
  /// that takes them; `null` when it returns nothing to handle. A result
  /// no handler takes is a problem, as is a `@SendTo()` of its own on an
  /// endpoint that returns nothing to send.
  MessageReturnValueAction? returnValueActionOf(
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    final type = endpoint.returnType;
    if (type == null) {
      if (endpoint.annotations.any((annotation) => annotation is SendTo)) {
        problems.add(
          '@SendTo() sends a result on, and none is returned: declare what '
          'is returned (a FunctionEndpoint takes it as returnType:)',
        );
      }
      return null;
    }
    final returnType = MessageReturnType(type, endpoint);
    for (final handler in _returnValueHandlers) {
      final action = handler.bind(returnType, problems);
      if (action != null) {
        return action;
      }
    }
    problems.add('returns $type, which no return value handler takes');
    return null;
  }
}
