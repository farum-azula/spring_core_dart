import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';
import 'package:spring_messaging_core/src/route/message_route.dart';

/// Turns a mapping annotation into a [MessageRoute]: the compilers are
/// asked in order, and the first that knows the kind of the annotation
/// compiles it, as a chain of responsibility.
///
/// ```dart
/// final class const CommandRouteCompiler() implements MessageRouteCompiler {
///   @override
///   MessageRoute? compile(
///     MessageMapping mapping,
///     MessageEndpoint endpoint,
///     List<String> problems,
///   ) => mapping is CommandMapping ? CommandRoute(mapping.command) : null;
/// }
/// ```
///
/// Spring (Java): `getMappingForMethod` of an
/// `AbstractMethodMessageHandler`, which a protocol overrides; here a
/// protocol adds a compiler.
abstract interface class MessageRouteCompiler() {
  /// The route of [mapping] calling [endpoint], or `null` when the
  /// mapping is not of this compiler's kind; a mistake in a mapping of
  /// its kind goes into [problems], which stop the start. The report
  /// names the endpoint, so a problem says only what is wrong.
  MessageRoute? compile(
    MessageMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  );
}
