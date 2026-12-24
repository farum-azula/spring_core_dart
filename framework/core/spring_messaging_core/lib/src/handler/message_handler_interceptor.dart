import 'package:spring_messaging_core/src/handler/message_endpoint.dart';
import 'package:spring_messaging_core/src/handler/message_interception.dart';

/// Runs around the calls of the endpoints. Asked once for each endpoint,
/// at start, it gives what runs around the calls of that one, so nothing
/// about the endpoint is read again for a message.
///
/// ```dart
/// final class const ModeratorsOnlyInterceptor()
///     with MessageInterception
///     implements MessageHandlerInterceptor {
///   @override
///   MessageInterception? bind(
///     MessageEndpoint endpoint,
///     List<String> problems,
///   ) {
///     final moderated = endpoint.annotations.whereType<ModeratorsOnly>();
///     return moderated.isEmpty ? null : this;
///   }
///
///   @override
///   bool preHandle(GenericMessage<Object?> message) =>
///       message.headers['role'] == 'moderator';
/// }
/// ```
///
/// Spring (Java): none in spring-messaging, where only a channel has
/// interceptors; this is the `HandlerInterceptor` of Spring MVC for
/// message handlers. Spring MVC asks its interceptors about every
/// request, and passes them the handler; here an interceptor is asked
/// about an endpoint once, and what it gives is that endpoint's own.
abstract interface class MessageHandlerInterceptor() {
  /// What runs around the calls of [endpoint]; `null` when they are not
  /// its concern, and cost nothing. Adds to [problems] what stops the
  /// start (an annotation it reads that cannot work); the report names
  /// the endpoint, so a problem says only what is wrong.
  MessageInterception? bind(MessageEndpoint endpoint, List<String> problems);
}
