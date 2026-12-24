import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// The argument of one parameter, read from each message: what
/// [MessageArgumentResolver.bind] returns, made once at start. A `null`
/// leaves an optional named parameter its default.
typedef MessageArgument = FutureOr<Object?> Function(
  GenericMessage<Object?> message,
);

/// Fills a parameter of a handler method from the message.
///
/// The resolvers are asked once per parameter, at start: those of the
/// message, of its headers, of `@Header()` and of
/// `@DestinationVariable()`, then the application's. The first that
/// takes the parameter fills it for every message; a parameter none
/// takes is the payload.
///
/// ```dart
/// final class const SenderArgumentResolver()
///     implements MessageArgumentResolver {
///   @override
///   MessageArgument? bind(
///     IntrospectedParameter parameter,
///     List<String> problems,
///   ) => parameter.type.type == Sender
///       ? (message) => Sender(message.headers['sender'] as String?)
///       : null;
/// }
/// ```
///
/// Spring (Java): `HandlerMethodArgumentResolver` of spring-messaging.
/// Spring finds the resolver of a parameter at its first message, and
/// gives it the parameter again with every one (`resolveArgument`); here
/// [bind] is asked once, at start, and what an annotation says is read
/// then.
abstract interface class MessageArgumentResolver() {
  /// How [parameter] is filled from each message, or `null` when this
  /// resolver does not fill it. A parameter it fills but that is declared
  /// wrongly goes into [problems], which stop the start; the report names
  /// the endpoint, so a problem says only what is wrong.
  MessageArgument? bind(IntrospectedParameter parameter, List<String> problems);
}
