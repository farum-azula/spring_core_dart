import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';

/// The call of an endpoint with a message: what [MessageEndpoint.bind]
/// returns, made once at start.
typedef MessageEndpointInvoker = FutureOr<Object?> Function(
  GenericMessage<Object?> message,
);

/// What a route calls with a message: a method of a bean
/// (`BeanMethodEndpoint`), or a function registered in code
/// (`FunctionEndpoint`, or the endpoint of a protocol's router).
///
/// Spring (Java): `HandlerMethod`, which is always a method of a bean;
/// here a function is an endpoint too, so that a route registered in
/// code goes the same way as an annotated one.
abstract interface class MessageEndpoint() {
  /// The endpoint as logs and errors name it: `NotesController.add`.
  String get description;

  /// The annotations of the endpoint: those of a method, its mapping
  /// among them; of a function, those it was given (its mapping is its
  /// registration's, and is not among them).
  List<Object> get annotations;

  /// The annotations of the class around a method (`@Controller()`);
  /// none for a function.
  List<Object> get classAnnotations;

  /// The parameters the endpoint takes from a message.
  List<IntrospectedParameter> get parameters;

  /// The type of its result; `null` when it returns nothing to handle.
  TypeInfo<Object?>? get returnType;

  /// The name of the bean whose `@MessageExceptionHandler()` methods take
  /// its exceptions first; `null` for a function, whose exceptions only
  /// the advice beans take.
  String? get beanName;

  /// The compiled expression of the [attribute] of [annotation] whose
  /// text is [expression], among [annotations] and [classAnnotations];
  /// `null` when the build compiled none, and the text is interpreted.
  CompiledExpression? compiledExpression(
    Type annotation,
    String attribute,
    String expression,
  );

  /// The call of every message: [arguments] read those of [parameters]
  /// from it, one each, in order. Asked once, at start.
  MessageEndpointInvoker bind(List<MessageArgument> arguments);
}
