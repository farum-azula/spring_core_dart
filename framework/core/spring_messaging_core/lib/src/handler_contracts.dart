import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/message.dart';

/// What a route calls with a message: a method of a bean (an annotated
/// handler, [MessageHandlerMethod]) or a function a router registered.
/// The engine asks it once, at start, to [bind] its parameters; what it
/// returns is the call of every message.
abstract interface class MessageEndpoint {
  /// The endpoint as messages name it: `NotesBot.note`,
  /// `BotRouter.command('/note')`.
  String get description;

  /// The annotations of the endpoint: a method's own (its mapping among
  /// them); a function's mapping.
  List<Object> get annotations;

  /// The annotations of the class around a method (`@BotController`);
  /// empty for a function.
  List<Object> get classAnnotations;

  /// The parameters the endpoint takes from a message.
  List<IntrospectedParameter> get parameters;

  /// The compiled expression of [annotation]'s [attribute] whose text is
  /// [expression], among [annotations] and [classAnnotations] (a route's
  /// `from:`, a `@RateLimiter`'s key); `null` when there is none, and the
  /// text is interpreted. A method's are those the build wrote into its
  /// `IntrospectedMethod`; a function's, those its router was given.
  CompiledExpression? compiledExpression(
    Type annotation,
    String attribute,
    String expression,
  );

  /// The type of its result; `null` when it returns nothing to handle.
  TypeInfo<Object?>? get resultType;

  /// The bean whose `@MessageExceptionHandler`s take its exceptions;
  /// `null` for a function (only the advice beans take them).
  String? get beanName;

  /// The call of a message: each parameter bound to the first of
  /// [resolvers] that supports it, asked once.
  FutureOr<Object?> Function(GenericMessage<Object?> message) bind(
    List<MessageArgumentResolver> resolvers,
  );
}

/// A route registered as it is, without an annotated method: its
/// [mapping] (the same object an annotation is, compiled by the same
/// route compilers) and the [endpoint] it calls. A protocol's router
/// (`BotRouter`) makes them; the annotated methods become the same.
final class MessageHandlerRegistration {
  /// The registration of [mapping] calling [endpoint].
  const MessageHandlerRegistration(this.mapping, this.endpoint);

  /// What the route takes.
  final MessageMapping mapping;

  /// What it calls.
  final MessageEndpoint endpoint;
}

/// A handler method: a method of a bean with its mapping or exception
/// handler annotation, as `MethodMessageHandler` found it.
final class MessageHandlerMethod implements MessageEndpoint {
  /// The method [method] of the bean [beanName].
  MessageHandlerMethod({
    required this.beanName,
    required this.beanTypeName,
    required this.method,
    required this.classAnnotations,
    required this.beanFactory,
  });

  @override
  final String beanName;

  /// The bean's class, for messages: `NotesBot`.
  final String beanTypeName;

  /// The method, its parameters, its result and how to call it.
  final IntrospectedMethod<Object> method;

  @override
  final List<Object> classAnnotations;

  /// The container of the bean.
  final ListableBeanFactory beanFactory;

  /// The bean the method is called on (a scoped one, the current one).
  Object get bean => beanFactory.getBeanByName(beanName);

  /// `NotesBot.note`, for messages.
  @override
  String get description => '$beanTypeName.${method.name}';

  @override
  List<Object> get annotations => method.annotations;

  @override
  List<IntrospectedParameter> get parameters => method.parameters;

  @override
  CompiledExpression? compiledExpression(
    Type annotation,
    String attribute,
    String expression,
  ) => method.compiledExpression(annotation, attribute, expression);

  @override
  TypeInfo<Object?>? get resultType {
    final type = method.returnTypeInfo;
    return method.isVoid || type == null || type.type == Null ? null : type;
  }

  @override
  FutureOr<Object?> Function(GenericMessage<Object?> message) bind(
    List<MessageArgumentResolver> resolvers,
  ) {
    final binders = [
      for (final parameter in method.parameters)
        resolvers.firstWhere((r) => r.supportsParameter(parameter)),
    ];
    return (message) => invokeWith(binders, message);
  }

  /// Calls the method with the arguments [binders] resolve from [message];
  /// a parameter without a binder gets [exception].
  FutureOr<Object?> invokeWith(
    List<MessageArgumentResolver?> binders,
    GenericMessage<Object?> message, {
    Object? exception,
  }) {
    final parameters = method.parameters;
    final positional = <Object?>[];
    final named = <Symbol, Object?>{};
    for (var index = 0; index < parameters.length; index++) {
      final value = binders[index]?.resolveArgument(parameters[index], message);
      if (value is Future<Object?>) {
        return _invokeAsync(
          binders,
          message,
          exception,
          index,
          value,
          positional,
          named,
        );
      }
      _add(
        parameters[index],
        binders[index] == null ? exception : value,
        positional,
        named,
      );
    }
    return method.invoke(bean, positional, named);
  }

  // The rest of [invokeWith], once an argument comes later.
  Future<Object?> _invokeAsync(
    List<MessageArgumentResolver?> binders,
    GenericMessage<Object?> message,
    Object? exception,
    int from,
    Future<Object?> pending,
    List<Object?> positional,
    Map<Symbol, Object?> named,
  ) async {
    final parameters = method.parameters;
    _add(parameters[from], await pending, positional, named);
    for (var index = from + 1; index < parameters.length; index++) {
      final binder = binders[index];
      final value = binder == null
          ? exception
          : await binder.resolveArgument(parameters[index], message);
      _add(parameters[index], value, positional, named);
    }
    return method.invoke(bean, positional, named);
  }

  static void _add(
    IntrospectedParameter parameter,
    Object? value,
    List<Object?> positional,
    Map<Symbol, Object?> named,
  ) {
    final symbol = parameter.symbol;
    if (symbol == null) {
      positional.add(value);
    } else if (value != null || parameter.isRequired) {
      named[symbol] = value;
    }
  }

  @override
  String toString() => description;
}

/// What a mapping became: the messages it takes.
abstract interface class MessageRoute {
  /// Which kinds of routes are asked first: the lower, the earlier.
  int get order;

  /// Within a kind, the more specific route is asked first.
  int get specificity;

  /// Two routes with equal keys take the same messages: the start stops.
  Object get key;

  /// The route as messages name it: `@MessageMapping('notes/{id}')`.
  String get description;

  /// The variables of [message] when it is this route's, else `null`; a
  /// route whose conditions ask Telegram (the administrators of a chat)
  /// answers later.
  FutureOr<Map<String, String>?> match(GenericMessage<Object?> message);

  /// The routing keys of the messages it may take (a bot route's kinds of
  /// update), so the engine never asks it about others; `null`: any
  /// message.
  Set<Object>? get routingKeys;
}

/// Turns a mapping annotation into a [MessageRoute]: the compilers are
/// asked in order, and the first that knows the annotation's kind
/// compiles it, as a chain of responsibility.
abstract interface class MessageRouteCompiler {
  /// The route of [mapping] calling [endpoint], or `null` when the mapping
  /// is not of this compiler's kind; a mistake goes into [problems].
  MessageRoute? compile(
    MessageMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  );
}

/// Supplies the argument of a handler's parameter from the message.
///
/// The application's resolvers are asked before the built-in ones; the
/// first that supports a parameter fills it, decided once at start.
///
/// Spring (Java): `HandlerMethodArgumentResolver` of spring-messaging.
abstract interface class MessageArgumentResolver {
  /// Whether this resolver fills [parameter]; asked once, at start.
  bool supportsParameter(IntrospectedParameter parameter);

  /// The value of [parameter] for [message]; `null` for an optional
  /// parameter keeps its default.
  FutureOr<Object?> resolveArgument(
    IntrospectedParameter parameter,
    GenericMessage<Object?> message,
  );
}

/// The result of an endpoint as a return value handler sees it: its
/// declared [type] (a `Future`'s value) and the [endpoint], whose
/// annotations a handler may read (`@SendTo`).
///
/// Spring (Java): the return type's `MethodParameter`.
final class MessageReturnType {
  /// The result of [endpoint], declared as [type].
  const MessageReturnType(this.type, this.endpoint);

  /// The declared type of the result (the value of a `Future`).
  final TypeInfo<Object?> type;

  /// The endpoint that returns it.
  final MessageEndpoint endpoint;

  /// The first annotation [A] of the endpoint, else of its class: a
  /// method's own wins over its controller's.
  A? annotation<A>() =>
      endpoint.annotations.whereType<A>().firstOrNull ??
      endpoint.classAnnotations.whereType<A>().firstOrNull;

  /// The same endpoint's result as [type]: a stream's elements, each
  /// handled as it comes.
  MessageReturnType withType(TypeInfo<Object?> type) =>
      MessageReturnType(type, endpoint);

  @override
  String toString() => '$type of ${endpoint.description}';
}

/// Does what a handler's result means (sends it, answers with it).
///
/// The application's handlers are asked before the built-in ones; the
/// first that supports a method's result handles its results, decided
/// once at start.
///
/// Spring (Java): `HandlerMethodReturnValueHandler` of spring-messaging.
abstract interface class MessageReturnValueHandler {
  /// Whether this handler takes the results of [returnType] (its declared
  /// type, its endpoint's annotations); asked once, at start.
  bool supportsReturnType(MessageReturnType returnType);

  /// Handles [value], the result of [returnType]'s endpoint for
  /// [message].
  FutureOr<void> handleReturnValue(
    Object? value,
    MessageReturnType returnType,
    GenericMessage<Object?> message,
  );
}

/// Runs around every handler call.
abstract mixin class MessageHandlerInterceptor {
  /// At the start, for each endpoint it runs around: adds to [problems]
  /// what stops the start (an annotation it reads that cannot work).
  void check(MessageEndpoint endpoint, List<String> problems) {}

  /// Before the endpoint; `false` stops the message there.
  FutureOr<bool> preHandle(
    GenericMessage<Object?> message,
    MessageEndpoint endpoint,
  ) => true;

  /// After the endpoint returned [result], before it is handled.
  FutureOr<void> postHandle(
    GenericMessage<Object?> message,
    MessageEndpoint endpoint,
    Object? result,
  ) {}

  /// After everything, [error] when the endpoint (or its result) failed
  /// and no exception handler took it.
  FutureOr<void> afterCompletion(
    GenericMessage<Object?> message,
    MessageEndpoint endpoint,
    Object? error,
  ) {}
}
