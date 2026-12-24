import 'package:spring_messaging_core/src/handler/bound_message_endpoint.dart';

/// The endpoints of a `MethodMessageHandler` in the order they are asked
/// about a message: the kinds of routes by their order, within a kind the
/// most specific route first, then the first declared. Those of each
/// routing key are found at start, so a message asks only the routes
/// that may take it.
final class MessageEndpointRegistry(List<BoundMessageEndpoint> endpoints) {
  this {
    for (final endpoint in all) {
      final routingKeys = endpoint.route.routingKeys;
      if (routingKeys == null) {
        _ofAnyRoutingKey.add(endpoint);
        for (final ofRoutingKey in _byRoutingKey.values) {
          ofRoutingKey.add(endpoint);
        }
        continue;
      }
      for (final routingKey in routingKeys) {
        (_byRoutingKey[routingKey] ??= [..._ofAnyRoutingKey]).add(endpoint);
      }
    }
  }

  /// Every endpoint, in the order they are asked.
  final List<BoundMessageEndpoint> all = List.unmodifiable(
    endpoints.toList()..sort(_byPrecedence),
  );

  final Map<Object, List<BoundMessageEndpoint>> _byRoutingKey = {};

  final List<BoundMessageEndpoint> _ofAnyRoutingKey = [];

  /// The endpoints that may take a message of [routingKey], in the order
  /// they are asked; `null`: [all].
  List<BoundMessageEndpoint> candidatesFor(Object? routingKey) =>
      routingKey == null ? all : _byRoutingKey[routingKey] ?? _ofAnyRoutingKey;

  static int _byPrecedence(BoundMessageEndpoint a, BoundMessageEndpoint b) {
    final byOrder = a.route.order.compareTo(b.route.order);
    if (byOrder != 0) {
      return byOrder;
    }
    final bySpecificity = b.route.specificity.compareTo(a.route.specificity);
    return bySpecificity != 0
        ? bySpecificity
        : a.mapped.declarationIndex.compareTo(b.mapped.declarationIndex);
  }
}
