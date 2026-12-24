import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';

/// A function as an endpoint: a mapped method written in code. It takes
/// the message itself; its result is handled as a method's is, by
/// `@SendTo()` among its [annotations] or by a return value handler.
///
/// ```dart
/// MethodMessageHandler(
///   beanFactory: beanFactory,
///   registrations: [
///     MessageEndpointRegistration(
///       const MessageMapping('notes/count'),
///       FunctionEndpoint(
///         'count the notes',
///         (message) => notes.length,
///         returnType: const ClassType<int>(),
///         annotations: const [SendTo()],
///       ),
///     ),
///   ],
/// );
/// ```
///
/// Spring (Java): none; `registerHandlerMethod` takes a method of a bean.
final class const FunctionEndpoint(
  @override final String description,
  final MessageEndpointInvoker _function, {

  /// The type of what the function returns, when its result is to be
  /// handled; `null`: it returns nothing to handle.
  @override final TypeInfo<Object?>? returnType,
  @override final List<Object> annotations = const [],
}) implements MessageEndpoint {
  @override
  List<Object> get classAnnotations => const [];

  @override
  List<IntrospectedParameter> get parameters => const [];

  @override
  String? get beanName => null;

  @override
  CompiledExpression? compiledExpression(
    Type annotation,
    String attribute,
    String expression,
  ) => null;

  @override
  MessageEndpointInvoker bind(List<MessageArgument> arguments) => _function;

  @override
  String toString() => description;
}
