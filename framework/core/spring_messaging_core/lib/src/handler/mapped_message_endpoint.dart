import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';
import 'package:spring_messaging_core/src/route/message_route.dart';

/// A mapped endpoint: the route its mapping became, and what it calls.
///
/// Spring (Java): an entry of
/// `AbstractMethodMessageHandler.getHandlerMethods()`.
final class const MappedMessageEndpoint(
  /// The mapping: an annotation, or that of a registration.
  final MessageMapping mapping,

  /// The route the mapping became.
  final MessageRoute route,

  /// What the route calls: a method of a bean, or a function.
  final MessageEndpoint endpoint,

  /// Where the endpoint was declared among the others: the annotated
  /// methods in the order of their beans, then the registrations.
  final int declarationIndex,
) {
  @override
  String toString() => '${route.description} -> ${endpoint.description}';
}
