import 'package:spring_messaging_core/src/handler/exception_handler_method.dart';
import 'package:spring_messaging_core/src/handler/mapped_message_endpoint.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';
import 'package:spring_messaging_core/src/handler/message_interception.dart';
import 'package:spring_messaging_core/src/handler/return_value/message_return_value_handler.dart';
import 'package:spring_messaging_core/src/route/message_route.dart';

/// A mapped endpoint ready to be called: what a `MethodMessageHandler`
/// keeps of each, everything about it decided at start.
final class const BoundMessageEndpoint(
  /// The route and the endpoint.
  final MappedMessageEndpoint mapped,

  /// The call of the endpoint with a message.
  final MessageEndpointInvoker invoke,

  /// What is done with each result; `null` when it returns nothing.
  final MessageReturnValueAction? returnValueAction,

  /// Run around each call, the first outermost: what the interceptors
  /// gave for this endpoint.
  final List<MessageInterception> interceptions,

  /// Take its exceptions, the first that handles one: those of its
  /// controller, then those of the advice beans in their order; among
  /// the handlers of one bean, the most specific type first.
  final List<ExceptionHandlerMethod> exceptionHandlers,
) {
  /// The route of the endpoint.
  MessageRoute get route => mapped.route;

  /// What the route calls.
  MessageEndpoint get endpoint => mapped.endpoint;
}
