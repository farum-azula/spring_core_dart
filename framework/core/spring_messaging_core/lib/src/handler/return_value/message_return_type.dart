import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';

/// The result of an endpoint as a return value handler sees it: its
/// declared type and the endpoint, whose annotations a handler may read
/// (`@SendTo()`).
///
/// Spring (Java): the `MethodParameter` of the return type.
final class const MessageReturnType(
  /// The declared type of the result: of a `Future`, its value.
  final TypeInfo<Object?> type,

  /// The endpoint that returns it.
  final MessageEndpoint endpoint,
) {
  /// The first annotation `A` of the endpoint, else of its class: a
  /// method's own wins over its controller's.
  A? annotation<A>() =>
      endpoint.annotations.whereType<A>().firstOrNull ??
      endpoint.classAnnotations.whereType<A>().firstOrNull;

  /// The result of the same endpoint as [type]: the elements of a stream,
  /// each handled as it comes.
  MessageReturnType withType(TypeInfo<Object?> type) =>
      MessageReturnType(type, endpoint);

  @override
  String toString() => '$type of ${endpoint.description}';
}
