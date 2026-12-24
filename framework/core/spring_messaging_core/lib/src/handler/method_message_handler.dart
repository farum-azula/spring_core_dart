import 'dart:async';
import 'dart:collection';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/channel/message_handler.dart';
import 'package:spring_messaging_core/src/converter/message_converter.dart';
import 'package:spring_messaging_core/src/handler/argument/destination_variable_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/argument/generic_message_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/argument/header_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/argument/headers_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/argument/message_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/argument/payload_argument_resolver.dart';
import 'package:spring_messaging_core/src/handler/bound_message_endpoint.dart';
import 'package:spring_messaging_core/src/handler/endpoint_binder.dart';
import 'package:spring_messaging_core/src/handler/mapped_message_endpoint.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint_registrar.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint_registration.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint_registry.dart';
import 'package:spring_messaging_core/src/handler/message_handler_interceptor.dart';
import 'package:spring_messaging_core/src/handler/return_value/message_return_value_handler.dart';
import 'package:spring_messaging_core/src/handler/return_value/send_to_return_value_handler.dart';
import 'package:spring_messaging_core/src/message/generic_message.dart';
import 'package:spring_messaging_core/src/message/message_headers.dart';
import 'package:spring_messaging_core/src/messaging_log.dart';
import 'package:spring_messaging_core/src/route/destination_route_compiler.dart';
import 'package:spring_messaging_core/src/route/message_route_compiler.dart';
import 'package:spring_messaging_core/src/template/generic_messaging_template.dart';

/// Finds the message handlers and calls them: the methods of the
/// `@Controller()` beans with a mapping (`@MessageMapping()`, or a
/// protocol's kind of it), the registrations a protocol's router made
/// (the same mappings, calling functions), and the
/// `@MessageExceptionHandler()` methods of the controllers and of the
/// `@ControllerAdvice()` beans.
///
/// When the container makes it ([afterPropertiesSet]), it compiles every
/// mapping into a route with the first of [routeCompilers] that knows its
/// kind, binds every parameter to the first of [argumentResolvers] that
/// takes it and every result to the first of [returnValueHandlers], asks
/// the [interceptors] what runs around each endpoint, and stops the start
/// with the whole list of problems. From then on a message costs only
/// what it needs: [handleMessage] gives it to the first route that takes
/// it, among those of its routing key. It is a [MessageHandler]:
/// subscribed to a channel, it handles the messages of the channel.
///
/// ```dart
/// final handler = MethodMessageHandler(beanFactory: context.beanFactory)
///   ..afterPropertiesSet();
/// final channel = ExecutorSubscribableChannel(name: 'notes')
///   ..subscribe(handler);
/// await channel.send(
///   GenericMessage('buy milk', {
///     MessageHeaders.destinationHeader: 'notes/add',
///   }),
/// );
/// ```
///
/// Several protocols in one application each have a handler of their
/// own, which takes only the mappings it accepts ([acceptsMapping]); a
/// plain `@MessageMapping()` is that of every handler that accepts it,
/// as in Spring. A handler reads the exception handlers of the
/// controllers it maps, and of the advice beans that apply to them: a
/// plain `@ControllerAdvice()` is every handler's, a protocol's own kind
/// ([ProtocolAdvice]) only that of the handlers that name it in
/// [protocolAdviceTypes].
///
/// Spring (Java): `AbstractMethodMessageHandler` and
/// `SimpAnnotationMethodMessageHandler`. Two things differ. A protocol
/// extends Spring's handler; here it gives this one its route compilers,
/// resolvers and return value handlers. And an exception no exception
/// handler takes is logged by Spring's; here it is thrown to the sender
/// of the message (or goes to its error channel), so a failure is never
/// only a line in a log.
final class MethodMessageHandler({
  /// The container whose controllers are read.
  required final ConfigurableListableBeanFactory beanFactory,
  List<MessageEndpointRegistration> registrations = const [],
  List<MessageRouteCompiler> routeCompilers = const [],
  List<MessageArgumentResolver> argumentResolvers = const [],
  List<MessageReturnValueHandler> returnValueHandlers = const [],
  List<MessageHandlerInterceptor> interceptors = const [],
  Object? Function(GenericMessage<Object?> message)? routingKeyOf,

  /// Whether this handler takes a mapping of the controllers (another
  /// protocol's handler takes the rest); `null`: every mapping. The
  /// registrations are taken as they are.
  final bool Function(MessageMapping mapping)? acceptsMapping,
  List<Type> protocolAdviceTypes = const [],

  /// Sends the results of the handlers with `@SendTo()` destinations, and
  /// converts their replies; `null`: a `@SendTo()` with destinations stops
  /// the start.
  final GenericMessagingTemplate? messagingTemplate,
  MessageConverter? messageConverter,
  ConversionService? conversionService,
  Validator? validator,
  String destinationSeparator = '/',
}) implements InitializingBean, MessageHandler {
  /// The routes registered as they are, after the annotated methods.
  final List<MessageEndpointRegistration> registrations = List.unmodifiable(
    registrations,
  );

  /// Turn the mappings into routes, asked in order: those given, then the
  /// [DestinationRouteCompiler] of the plain `@MessageMapping()`, its
  /// segments split by the `destinationSeparator`.
  final List<MessageRouteCompiler> routeCompilers = List.unmodifiable([
    ...routeCompilers,
    DestinationRouteCompiler(
      separator: destinationSeparator,
      destinationIsRoutingKey: routingKeyOf == null,
    ),
  ]);

  /// Fill the parameters, asked in order: the message, its headers, a
  /// header and a destination variable, then those given. A parameter
  /// none of them takes is the payload's ([payloadArgumentResolver]).
  final List<MessageArgumentResolver> argumentResolvers = List.unmodifiable([
    GenericMessageArgumentResolver(
      conversionService: conversionService,
      messageConverter: messageConverter,
    ),
    const HeadersArgumentResolver(),
    HeaderArgumentResolver(conversionService),
    DestinationVariableArgumentResolver(conversionService),
    ...argumentResolvers,
  ]);

  /// Fills the parameters no resolver takes with the payload: read by
  /// the `messageConverter` first, when there is one, else converted by
  /// the `conversionService`, then checked by the `validator`.
  final PayloadArgumentResolver payloadArgumentResolver =
      PayloadArgumentResolver(
        conversionService: conversionService,
        messageConverter: messageConverter,
        validator: validator,
      );

  /// Handle the results, asked in order: that of `@SendTo()` first, which
  /// sends through the [messagingTemplate], then those given.
  final List<MessageReturnValueHandler> returnValueHandlers = List.unmodifiable(
    [
      SendToReturnValueHandler(messagingTemplate: messagingTemplate),
      ...returnValueHandlers,
    ],
  );

  /// Run around the calls of the endpoints they take, the first
  /// outermost; each is asked once for every endpoint, at start.
  final List<MessageHandlerInterceptor> interceptors = List.unmodifiable(
    interceptors,
  );

  /// The routing key of a message, which chooses the routes asked about
  /// it (a bot's: the kind of the update); `null`: every route is asked.
  /// Without one given, it is the destination of the message.
  final Object? Function(GenericMessage<Object?> message) routingKeyOf =
      routingKeyOf ?? _destinationOf;

  /// The kinds of a protocol's own `@ControllerAdvice()`
  /// ([ProtocolAdvice]) whose beans take the exceptions of this handler
  /// (a bot's handler: `BotControllerAdvice`); the beans of another kind
  /// are another protocol's. A plain `@ControllerAdvice()` is every
  /// handler's.
  final List<Type> protocolAdviceTypes = List.unmodifiable(
    protocolAdviceTypes,
  );

  MessageEndpointRegistry? _registry;

  MessageEndpointRegistry get _started =>
      _registry ??
      (throw StateError(
        'The MethodMessageHandler has not started: as a bean, the container '
        'starts it; made by hand, call afterPropertiesSet() first',
      ));

  /// The mapped endpoints (an annotated method or the function of a
  /// registration, each with its route), in the order they are asked.
  ///
  /// Spring (Java): `AbstractMethodMessageHandler.getHandlerMethods()`.
  late final List<MappedMessageEndpoint> mappedEndpoints = List.unmodifiable([
    for (final endpoint in _started.all) endpoint.mapped,
  ]);

  /// Reads the controllers and the registrations; a `StateError` with
  /// every problem of their mappings, parameters and results, when there
  /// is one.
  @override
  void afterPropertiesSet() {
    final registry = MessageEndpointRegistrar(
      this,
      EndpointBinder(
        argumentResolvers,
        payloadArgumentResolver,
        returnValueHandlers,
      ),
    ).register();
    _registry = registry;
    for (final endpoint in registry.all) {
      messagingLog.trace(() => 'Mapped ${endpoint.mapped}');
    }
  }

  /// Gives [message] to the first route that takes it; `false` when none
  /// does. An exception no exception handler takes is the failure of the
  /// `Future`, as is that of a route or of the routing key: nothing is
  /// thrown by the call itself.
  @override
  Future<bool> handleMessage(GenericMessage<Object?> message) {
    try {
      final candidates = _started.candidatesFor(routingKeyOf(message));
      for (var index = 0; index < candidates.length; index++) {
        final variables = candidates[index].route.match(message);
        if (variables is Future<Map<String, String>?>) {
          return _handleFrom(
            candidates,
            index,
            variables,
            message,
          );
        }
        if (variables != null) {
          return _dispatch(
            candidates[index],
            message,
            variables,
          );
        }
      }
      // A future of this call: one shared by every message would keep the
      // zone of the first message that no route took.
      return Future.syncValue(false);
    } on Object catch (error, stackTrace) {
      return Future.error(error, stackTrace);
    }
  }

  static Object? _destinationOf(GenericMessage<Object?> message) =>
      message.headers.destination;

  // The rest of [handleMessage], from the first route that answers later.
  Future<bool> _handleFrom(
    List<BoundMessageEndpoint> candidates,
    int pendingIndex,
    Future<Map<String, String>?> pendingVariables,
    GenericMessage<Object?> message,
  ) async {
    var variables = await pendingVariables;
    for (var index = pendingIndex; ; index++) {
      if (variables != null) {
        return await _dispatch(
          candidates[index],
          message,
          variables,
        );
      }
      if (index + 1 == candidates.length) {
        return false;
      }
      variables = await candidates[index + 1].route.match(message);
    }
  }

  // Calls [endpoint] with [message], which its route took with
  // [variables], between its interceptions, then handles its result; an
  // exception goes to the exception handlers of the endpoint.
  Future<bool> _dispatch(
    BoundMessageEndpoint endpoint,
    GenericMessage<Object?> message,
    Map<String, String> variables,
  ) async {
    final routed = variables.isEmpty
        ? message
        : message.withHeaders({
            MessageHeaders.destinationVariablesHeader:
                UnmodifiableMapView<String, String>(variables),
          });
    final interceptions = endpoint.interceptions;
    var preHandleCount = 0;
    Object? failure;
    try {
      for (final interception in interceptions) {
        final proceeds = interception.preHandle(routed);
        if (!(proceeds is Future<bool> ? await proceeds : proceeds)) {
          return true;
        }
        preHandleCount++;
      }
      try {
        await _invoke(
          endpoint,
          routed,
          preHandleCount,
        );
      } on Object catch (error, stackTrace) {
        if (!await _handleException(
          error,
          stackTrace,
          endpoint,
          routed,
        )) {
          rethrow;
        }
      }
    } on Object catch (error) {
      failure = error;
      rethrow;
    } finally {
      // Each is completed, whatever another did: the failure of one is
      // logged, never thrown over the failure of the call.
      for (var index = preHandleCount - 1; index >= 0; index--) {
        final interception = interceptions[index];
        try {
          final completed = interception.afterCompletion(routed, failure);
          if (completed is Future<void>) {
            await completed;
          }
        } on Object catch (error, stackTrace) {
          messagingLog.error(
            'afterCompletion of ${interception.runtimeType} failed after '
            '${endpoint.endpoint.description}',
            error: error,
            stackTrace: stackTrace,
          );
        }
      }
    }
    return true;
  }

  // In the call itself wherever nothing comes later: only a `Future` is
  // waited for.
  Future<void> _invoke(
    BoundMessageEndpoint endpoint,
    GenericMessage<Object?> message,
    int preHandleCount,
  ) async {
    final pendingResult = endpoint.invoke(message);
    final result = pendingResult is Future<Object?>
        ? await pendingResult
        : pendingResult;
    for (var index = preHandleCount - 1; index >= 0; index--) {
      final handled = endpoint.interceptions[index].postHandle(
        message,
        result,
      );
      if (handled is Future<void>) {
        await handled;
      }
    }
    final handled = endpoint.returnValueAction?.call(result, message);
    if (handled is Future<void>) {
      await handled;
    }
  }

  // Whether an exception handler of [endpoint] took [error]. When the
  // exception handler fails itself, its failure is thrown, and [error],
  // which would be lost with it, is logged.
  Future<bool> _handleException(
    Object error,
    StackTrace stackTrace,
    BoundMessageEndpoint endpoint,
    GenericMessage<Object?> message,
  ) async {
    for (final exceptionHandler in endpoint.exceptionHandlers) {
      if (exceptionHandler.handles(error)) {
        messagingLog.debug(
          () =>
              '${endpoint.endpoint.description} failed with '
              '${error.runtimeType}; handled by '
              '${exceptionHandler.endpoint.description}',
        );
        try {
          await exceptionHandler.handle(error, message);
        } on Object {
          messagingLog.error(
            '${exceptionHandler.endpoint.description} failed while it '
            'handled the failure of ${endpoint.endpoint.description}',
            error: error,
            stackTrace: stackTrace,
          );
          rethrow;
        }
        return true;
      }
    }
    return false;
  }

  @override
  String toString() => 'MethodMessageHandler';
}
