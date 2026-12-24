/// Spring Messaging for Dart: the base of every messaging protocol of the
/// framework (a bot's updates, the events of a chat, STOMP frames).
///
/// A message is a payload with headers (`GenericMessage`). The methods of
/// the `@Controller()` beans take the messages of their
/// `@MessageMapping()` (a destination pattern, or a protocol's own kind of
/// mapping that extends it), with `@Payload()`, `@DestinationVariable()`,
/// `@Header()` and `@Headers()` parameters; the
/// `@MessageExceptionHandler()` methods take their exceptions.
/// `MethodMessageHandler` finds them, checks them all at start and calls
/// them; a protocol gives it its route compilers, argument resolvers,
/// return value handlers and interceptors.
///
/// Messages travel on channels (`ExecutorSubscribableChannel`, with
/// `ChannelInterceptor`s), which a `MethodMessageHandler` subscribes to.
/// `GenericMessagingTemplate` sends to them by name, converts values with
/// a `MessageConverter` (`JsonMessageConverter`) and waits for replies,
/// which the `@SendTo()` handlers send.
///
/// Spring (Java): `spring-messaging`.
library;

export 'package:spring_web_dart/spring_web_dart.dart' show ControllerAdvice;

export 'src/annotations.dart';
export 'src/channel/abstract_message_channel.dart';
export 'src/channel/abstract_subscribable_channel.dart';
export 'src/channel/channel_interceptor.dart';
export 'src/channel/executor_channel_interceptor.dart';
export 'src/channel/executor_subscribable_channel.dart';
export 'src/channel/message_channel.dart';
export 'src/channel/message_handler.dart';
export 'src/channel/subscribable_channel.dart';
export 'src/converter/abstract_message_converter.dart';
export 'src/converter/byte_array_message_converter.dart';
export 'src/converter/composite_message_converter.dart';
export 'src/converter/generic_message_converter.dart';
export 'src/converter/json_message_converter.dart';
export 'src/converter/message_converter.dart';
export 'src/converter/serialized_payload_type.dart';
export 'src/converter/simple_message_converter.dart';
export 'src/converter/string_message_converter.dart';
export 'src/handler/argument/destination_variable_argument_resolver.dart';
export 'src/handler/argument/generic_message_argument_resolver.dart';
export 'src/handler/argument/header_argument_resolver.dart';
export 'src/handler/argument/headers_argument_resolver.dart';
export 'src/handler/argument/message_argument_resolver.dart';
export 'src/handler/argument/payload_argument_resolver.dart';
export 'src/handler/bean_method_endpoint.dart';
export 'src/handler/function_endpoint.dart';
export 'src/handler/mapped_message_endpoint.dart';
export 'src/handler/message_endpoint.dart';
export 'src/handler/message_endpoint_registration.dart';
export 'src/handler/message_handler_interceptor.dart';
export 'src/handler/message_interception.dart';
export 'src/handler/method_message_handler.dart';
export 'src/handler/return_value/message_return_type.dart';
export 'src/handler/return_value/message_return_value_handler.dart';
export 'src/handler/return_value/send_to_return_value_handler.dart';
export 'src/message/error_message.dart';
export 'src/message/generic_message.dart';
export 'src/message/message_headers.dart';
export 'src/message/messaging_exception.dart';
export 'src/route/destination_pattern.dart';
export 'src/route/destination_route_compiler.dart';
export 'src/route/message_route.dart';
export 'src/route/message_route_compiler.dart';
export 'src/template/bean_factory_channel_resolver.dart';
export 'src/template/destination_resolver.dart';
export 'src/template/generic_messaging_template.dart';
export 'src/template/message_post_processor.dart';
export 'src/template/message_request_reply_operations.dart';
export 'src/template/message_sending_operations.dart';
