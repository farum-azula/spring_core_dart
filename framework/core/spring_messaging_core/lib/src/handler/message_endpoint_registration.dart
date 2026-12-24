import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';

/// A route registered in code, without an annotated method: a mapping and
/// the endpoint it calls (a `FunctionEndpoint`, or one a protocol's
/// router makes). `MethodMessageHandler` makes the same of every
/// annotated method, so both go one way from there.
///
/// ```dart
/// MethodMessageHandler(
///   beanFactory: beanFactory,
///   registrations: [
///     MessageEndpointRegistration(
///       const MessageMapping('notes/{id}/done'),
///       FunctionEndpoint('mark a note done', markDone),
///     ),
///   ],
/// );
/// ```
///
/// Spring (Java): `AbstractMethodMessageHandler.registerHandlerMethod`.
final class const MessageEndpointRegistration(
  /// What the route takes: the same object an annotation is, compiled by
  /// the same route compilers.
  final MessageMapping mapping,

  /// What the route calls.
  final MessageEndpoint endpoint,
);
