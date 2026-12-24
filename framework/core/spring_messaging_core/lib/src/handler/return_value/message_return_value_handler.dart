import 'dart:async';

import 'package:spring_messaging_core/src/handler/return_value/message_return_type.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// What is done with each result of one endpoint, for the message it
/// handled: what [MessageReturnValueHandler.bind] returns, made once at
/// start.
typedef MessageReturnValueAction = FutureOr<void> Function(
  Object? value,
  GenericMessage<Object?> message,
);

/// Does what the result of a handler method means: sends it on, answers
/// with it.
///
/// The handlers are asked once per endpoint, at start: `@SendTo()`'s
/// first, then the application's, and the first that takes the results
/// of an endpoint handles them all.
///
/// ```dart
/// final class LogReturnValueHandler(final List<Object?> _results)
///     implements MessageReturnValueHandler {
///   @override
///   MessageReturnValueAction? bind(
///     MessageReturnType returnType,
///     List<String> problems,
///   ) => (value, message) => _results.add(value);
/// }
/// ```
///
/// Spring (Java): `HandlerMethodReturnValueHandler` of spring-messaging.
/// Its `supportsReturnType` and `handleReturnValue` are asked for every
/// result; here [bind] is asked once, and an endpoint whose result
/// nothing handles stops the start instead of failing when it comes.
abstract interface class MessageReturnValueHandler() {
  /// What is done with each result of [returnType], or `null` when this
  /// handler does not take them. A result it takes but cannot handle (a
  /// `@SendTo()` destination with nothing to send through) goes into
  /// [problems], which stop the start; the report names the endpoint, so
  /// a problem says only what is wrong.
  MessageReturnValueAction? bind(
    MessageReturnType returnType,
    List<String> problems,
  );
}
