import 'package:spring_boot_starter_telegram/src/messaging/annotations.dart';
import 'package:spring_boot_starter_telegram/src/messaging/destination_pattern.dart';
import 'package:spring_boot_starter_telegram/src/messaging/handler_contracts.dart';
import 'package:spring_boot_starter_telegram/src/messaging/message.dart';

/// Compiles a plain `@MessageMapping('notes/{id}')`: the messages whose
/// `destination` header matches the pattern, segments split by
/// [separator]. A mapping of a subclass (a protocol's own kind) is left
/// to the compilers before it; a plain one without a destination takes
/// every message, after the others.
final class DestinationRouteCompiler implements MessageRouteCompiler {
  /// The compiler of patterns split by [separator].
  const DestinationRouteCompiler({this.separator = '/', this.order = 1000});

  /// What separates a destination's segments.
  final String separator;

  /// The order of its routes among the other kinds.
  final int order;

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
      return _AnyRoute(order + 1);
    }
    try {
      return _DestinationRoute(
        order,
        DestinationPattern.parse(destination, separator: separator),
      );
    } on FormatException catch (error) {
      problems.add(
        '${endpoint.description}: ${error.message} in "$destination"',
      );
      return null;
    }
  }
}

final class _DestinationRoute implements MessageRoute {
  _DestinationRoute(this.order, this.pattern);

  @override
  final int order;

  final DestinationPattern pattern;

  @override
  int get specificity => pattern.literalLength;

  @override
  Object get key => ('destination', pattern.pattern);

  @override
  String get description => "@MessageMapping('${pattern.pattern}')";

  @override
  Set<Object>? get routingKeys => null;

  @override
  Map<String, String>? match(GenericMessage<Object?> message) {
    final destination = message.headers.destinationValue;
    return destination == null ? null : pattern.match(destination);
  }
}

final class _AnyRoute implements MessageRoute {
  _AnyRoute(this.order);

  @override
  final int order;

  @override
  int get specificity => 0;

  @override
  Object get key => 'any';

  @override
  String get description => '@MessageMapping()';

  @override
  Set<Object>? get routingKeys => null;

  @override
  Map<String, String>? match(GenericMessage<Object?> message) => const {};
}
