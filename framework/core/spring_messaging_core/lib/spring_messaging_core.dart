/// Spring Messaging for Dart: the base of every messaging protocol of the
/// framework (a bot's updates, STOMP frames, a chat's events).
///
/// A message is a payload with headers (`GenericMessage`); methods of
/// `@Controller` beans take the messages of their `@MessageMapping`
/// (a destination pattern, or a protocol's own kind of mapping that
/// extends it), with `@Payload()`, `@DestinationVariable()`, `@Header()`
/// and `@Headers()` parameters; `@MessageExceptionHandler` methods take
/// their exceptions. `MethodMessageHandler` finds them, checks them all at
/// start and calls them; a protocol gives it its route compilers, argument
/// resolvers, return value handlers and interceptors.
///
/// Messages travel on channels (`ExecutorSubscribableChannel`, with
/// `ChannelInterceptor`s), which a `MethodMessageHandler` subscribes to;
/// `GenericMessagingTemplate` sends to them by name, converts values with
/// a `MessageConverter` (`JsonMessageConverter`) and waits for replies,
/// which `@SendTo` handlers send.
///
/// Spring (Java): `spring-messaging`.
library;

export 'package:spring_web_dart/spring_web_dart.dart' show ControllerAdvice;

export 'src/annotations.dart';
export 'src/argument_resolvers.dart';
export 'src/destination_pattern.dart';
export 'src/destination_route_compiler.dart';
export 'src/executor_subscribable_channel.dart';
export 'src/handler_contracts.dart';
export 'src/message.dart';
export 'src/message_channel.dart';
export 'src/message_converter.dart';
export 'src/messaging_exception.dart';
export 'src/messaging_template.dart';
export 'src/method_message_handler.dart';
export 'src/send_to_return_value_handler.dart';
