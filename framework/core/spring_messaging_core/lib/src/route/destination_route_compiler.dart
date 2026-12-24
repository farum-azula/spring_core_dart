import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/route/destination_pattern.dart';
import 'package:spring_messaging_core/src/route/message_route.dart';
import 'package:spring_messaging_core/src/route/message_route_compiler.dart';

/// Compiles a plain `@MessageMapping('notes/{id}')`: the messages whose
/// destination matches the pattern, segments split by [separator]. A
/// mapping of a subclass (a protocol's own kind) is left to the compilers
/// before it; a plain one without a destination takes every message,
/// after the others.
///
/// Spring (Java): `SimpAnnotationMethodMessageHandler.getMappingForMethod`
/// with its `DestinationPatternsMessageCondition`.
final class const DestinationRouteCompiler({
  /// What separates the segments of a destination.
  final String separator = '/',

  /// The order of its routes among the other kinds.
  final int order = 1000,

  /// Whether the routing key of a message is its destination, as it is
  /// for a `MethodMessageHandler` without a `routingKeyOf`: a pattern of
  /// one destination is then asked only about the messages to it.
  final bool destinationIsRoutingKey = false,
}) implements MessageRouteCompiler {
  @override
  MessageRoute? compile(
    MessageMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    if (mapping.runtimeType != MessageMapping) {
      return null;
    }
    final destination = mapping.destination;
    if (destination == null || destination.isEmpty) {
      return _AnyMessageRoute(order + 1);
    }
    try {
      final pattern = DestinationPattern.parse(
        destination,
        separator: separator,
      );
      return _DestinationRoute(
        order,
        pattern,
        destinationIsRoutingKey && pattern.isExact ? {destination} : null,
      );
    } on FormatException catch (error) {
      problems.add('${error.message} in "$destination"');
      return null;
    }
  }
}

final class const _DestinationRoute(
  @override final int order,
  final DestinationPattern _pattern,
  @override final Set<Object>? routingKeys,
) implements MessageRoute {
  @override
  int get specificity => _pattern.specificity;

  @override
  Object get ambiguityKey => 'destination ${_pattern.shape}';

  @override
  String get description => "@MessageMapping('${_pattern.pattern}')";

  @override
  Map<String, String>? match(GenericMessage<Object?> message) {
    final destination = message.headers.destination;
    return destination == null ? null : _pattern.match(destination);
  }
}

final class const _AnyMessageRoute(
  @override final int order,
) implements MessageRoute {
  @override
  int get specificity => 0;

  @override
  Object get ambiguityKey => 'any message';

  @override
  String get description => '@MessageMapping()';

  @override
  Set<Object>? get routingKeys => null;

  @override
  Map<String, String> match(GenericMessage<Object?> message) => const {};
}
