import 'dart:async';
import 'dart:collection';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/argument_resolvers.dart';
import 'package:spring_messaging_core/src/destination_route_compiler.dart';
import 'package:spring_messaging_core/src/handler_contracts.dart';
import 'package:spring_messaging_core/src/message.dart';
import 'package:spring_messaging_core/src/message_channel.dart';
import 'package:spring_messaging_core/src/message_converter.dart';
import 'package:spring_messaging_core/src/messaging_template.dart';
import 'package:spring_messaging_core/src/send_to_return_value_handler.dart';
import 'package:spring_web_dart/spring_web_dart.dart' show ControllerAdvice;

const _log = SpringLog('spring.messaging');

/// A mapped handler: the route its mapping became, and the endpoint it
/// calls.
final class MappedMessageHandler {
  MappedMessageHandler._(
    this.mapping,
    this.route,
    this.endpoint,
    this._call,
    this._returns,
    this._returnType,
    this._index,
  );

  /// The mapping (an annotation, or a router's registration).
  final MessageMapping mapping;

  /// The route the mapping became.
  final MessageRoute route;

  /// What the route calls: a method of a bean, or a function.
  final MessageEndpoint endpoint;

  final FutureOr<Object?> Function(GenericMessage<Object?> message) _call;
  final MessageReturnValueHandler? _returns;
  final MessageReturnType? _returnType;
  final int _index;

  /// Where the handler was found among the others: the annotated methods
  /// in the order of their beans, then the registrations (the command menu
  /// lists in this order).
  int get index => _index;

  // The exception handlers of the controller.
  List<_ExceptionHandler> _local = const [];

  @override
  String toString() => '${route.description} -> ${endpoint.description}';
}

/// Finds the message handlers and calls them: the methods of the
/// `@Controller` beans with a mapping (`@MessageMapping` or a protocol's
/// kind of it), the [registrations] a protocol's router made (the same
/// mappings, calling functions), and the `@MessageExceptionHandler`s of
/// the controllers and of the `@ControllerAdvice` beans.
///
/// When the container makes it ([afterPropertiesSet]), it turns every
/// annotated method into the registration a router would make, then
/// compiles each mapping into a route with the first of [routeCompilers]
/// that knows its kind, binds every endpoint's parameters, chooses a
/// return value handler for every result type, and stops the start with
/// the whole list of problems. Then [handleMessage] gives a message to the
/// first route that takes it, among those of its routing key
/// ([routingKeyOf]). It is a [MessageHandler]: subscribed to a channel,
/// it routes the channel's messages.
///
/// Several protocols in one application each have their own handler,
/// which takes only the mappings it [accepts]; a plain `@MessageMapping`
/// is every handler's that accepts it, as in Spring. A handler reads the
/// `@MessageExceptionHandler`s of the controllers it maps, and of the
/// advice beans that apply to its handlers: a plain `@ControllerAdvice`
/// is every handler's, a protocol's own kind ([ProtocolAdvice]) only that
/// of the handlers naming it in [adviceKinds].
///
/// Spring (Java): `AbstractMethodMessageHandler` and
/// `SimpAnnotationMethodMessageHandler`.
final class MethodMessageHandler implements InitializingBean, MessageHandler {
  /// The handler of the controllers of [beanFactory] and of
  /// [registrations].
  ///
  /// The application's [routeCompilers], [argumentResolvers] and
  /// return value handlers come before the built-in ones (an explicit
  /// `@SendTo` before all: [SendToReturnValueHandler], sending through
  /// [messagingTemplate]); [interceptors] run around every call, in
  /// order. [routingKeyOf] tells the routing key of a message (`null`:
  /// every route is asked); [accepts] the mappings this handler takes
  /// (`null`: all); [adviceKinds] the kinds of a protocol's own advice
  /// it takes besides the plain `@ControllerAdvice` beans;
  /// [messageConverter] reads `@Payload()` arguments first (`null`: the
  /// [conversionService] alone converts them).
  MethodMessageHandler({
    required this.beanFactory,
    List<MessageHandlerRegistration> registrations = const [],
    List<MessageRouteCompiler> routeCompilers = const [],
    List<MessageArgumentResolver> argumentResolvers = const [],
    List<MessageReturnValueHandler> returnValueHandlers = const [],
    this.interceptors = const [],
    this.routingKeyOf,
    this.accepts,
    List<Type> adviceKinds = const [],
    this.messagingTemplate,
    MessageConverter? messageConverter,
    ConversionService? conversionService,
    Validator? validator,
    String destinationSeparator = '/',
  }) : registrations = List.unmodifiable(registrations),
       adviceKinds = List.unmodifiable(adviceKinds),
       returnValueHandlers = List.unmodifiable([
         SendToReturnValueHandler(messagingTemplate: messagingTemplate),
         ...returnValueHandlers,
       ]),
       routeCompilers = [
         ...routeCompilers,
         DestinationRouteCompiler(separator: destinationSeparator),
       ],
       argumentResolvers = [
         ...argumentResolvers,
         ...builtInMessageArgumentResolvers(
           conversionService: conversionService,
           validator: validator,
           messageConverter: messageConverter,
         ),
       ];

  /// The container whose controllers are read.
  final ListableBeanFactory beanFactory;

  /// The routes registered as they are, after the annotated methods.
  final List<MessageHandlerRegistration> registrations;

  /// Turn mappings into routes, in order.
  final List<MessageRouteCompiler> routeCompilers;

  /// Fill parameters, in order; the payload resolver last.
  final List<MessageArgumentResolver> argumentResolvers;

  /// Handle results, in order: `@SendTo`'s first.
  final List<MessageReturnValueHandler> returnValueHandlers;

  /// Run around every call.
  final List<MessageHandlerInterceptor> interceptors;

  /// The routing key of a message (a bot's: the kind of update); `null`:
  /// every route is asked about every message.
  final Object? Function(GenericMessage<Object?> message)? routingKeyOf;

  /// Whether this handler takes a mapping of the controllers (another
  /// protocol's handler takes the rest); `null`: every mapping.
  /// Registrations are taken as they are.
  final bool Function(MessageMapping mapping)? accepts;

  /// The kinds of a protocol's own `@ControllerAdvice` ([ProtocolAdvice])
  /// whose beans take this handler's exceptions (a bot's handler:
  /// `BotControllerAdvice`); another kind's beans are another protocol's.
  /// A plain `@ControllerAdvice` is every handler's.
  final List<Type> adviceKinds;

  /// Sends the results of the handlers with `@SendTo` destinations, and
  /// converts their replies; `null`: a `@SendTo` with destinations stops
  /// the start.
  final GenericMessagingTemplate? messagingTemplate;

  final _handlers = <MappedMessageHandler>[];
  final _byKey = <Object, List<MappedMessageHandler>>{};
  var _anyKey = const <MappedMessageHandler>[];
  final _advice = <_Advice>[];
  final _controllers = <String, BeanDefinition<Object>>{};

  /// The handler methods (an annotated method or a router's function,
  /// with its route), in the order they are asked; a view, not a copy.
  ///
  /// Spring (Java): `AbstractMethodMessageHandler.getHandlerMethods()`.
  late final List<MappedMessageHandler> handlerMethods = UnmodifiableListView(
    _handlers,
  );

  @override
  void afterPropertiesSet() {
    final problems = <String>[];
    final registry = beanFactory as BeanDefinitionRegistry;
    final exceptionMethods = <String, List<MessageHandlerMethod>>{};
    final found = <MessageHandlerRegistration>[];
    for (final name in beanFactory.getBeanNamesForAnnotation<Controller>()) {
      if (!registry.containsBeanDefinition(name)) {
        continue;
      }
      final definition = registry.getBeanDefinition(name);
      _controllers[name] = definition;
      for (final method in definition.annotatedMethods) {
        final handler = _handlerMethod(name, definition, method);
        if (method.annotations
            .whereType<MessageExceptionHandler>()
            .isNotEmpty) {
          (exceptionMethods[name] ??= []).add(handler);
        }
        final accepts = this.accepts;
        final mappings = method.annotations.whereType<MessageMapping>().where(
          (mapping) => accepts == null || accepts(mapping),
        );
        if (mappings.length > 1) {
          problems.add(
            '${handler.description} has several message mappings; use one',
          );
        } else if (mappings.length == 1) {
          found.add(MessageHandlerRegistration(mappings.single, handler));
        }
      }
    }
    for (final registration in [...found, ...registrations]) {
      _map(registration, problems);
    }
    for (final interceptor in interceptors) {
      for (final mapped in _handlers) {
        interceptor.check(mapped.endpoint, problems);
      }
    }
    final local = <String, List<_ExceptionHandler>>{};
    for (final mapped in _handlers) {
      mapped._local = switch (mapped.endpoint.beanName) {
        final name? => local[name] ??= [
          for (final method
              in exceptionMethods[name] ?? const <MessageHandlerMethod>[])
            _exceptionHandler(method, problems),
        ],
        null => const [],
      };
    }
    _readAdvice(registry, problems);
    _checkAmbiguous(problems);
    if (problems.isNotEmpty) {
      throw StateError(
        'Invalid message handlers:\n'
        '${{...problems}.map((p) => '  - $p').join('\n')}',
      );
    }
    _handlers.sort((a, b) {
      final order = a.route.order.compareTo(b.route.order);
      if (order != 0) return order;
      final specific = b.route.specificity.compareTo(a.route.specificity);
      return specific != 0 ? specific : a._index.compareTo(b._index);
    });
    _index();
    for (final mapped in _handlers) {
      _log.trace(() => 'Mapped $mapped');
    }
  }

  /// Gives [message] to the first route that takes it; `false` when none
  /// does. An exception no exception handler takes is thrown.
  @override
  Future<bool> handleMessage(GenericMessage<Object?> message) async {
    final key = routingKeyOf?.call(message);
    final candidates = key == null ? _handlers : (_byKey[key] ?? _anyKey);
    for (final mapped in candidates) {
      final match = mapped.route.match(message);
      final variables = match is Future<Map<String, String>?>
          ? await match
          : match;
      if (variables != null) {
        await _dispatch(
          mapped,
          variables.isEmpty
              ? message
              : message.withHeaders({
                  MessageHeaders.destinationVariables: variables,
                }),
        );
        return true;
      }
    }
    return false;
  }

  // ---------------------------------------------------------------------
  // Start
  // ---------------------------------------------------------------------

  void _map(MessageHandlerRegistration registration, List<String> problems) {
    final endpoint = registration.endpoint;
    final before = problems.length;
    final route = _route(registration.mapping, endpoint, problems);
    final returnType = _returnTypeOf(endpoint);
    final returns = _returns(returnType, problems);
    if (route != null && problems.length == before) {
      _handlers.add(
        MappedMessageHandler._(
          registration.mapping,
          route,
          endpoint,
          endpoint.bind(argumentResolvers),
          returns,
          returnType,
          _handlers.length,
        ),
      );
    }
  }

  // The routes of each routing key, in the order they are asked: those of
  // the key and those of any key.
  void _index() {
    final keys = {
      for (final mapped in _handlers) ...?mapped.route.routingKeys,
    };
    for (final key in keys) {
      _byKey[key] = [
        for (final mapped in _handlers)
          if (mapped.route.routingKeys?.contains(key) ?? true) mapped,
      ];
    }
    _anyKey = [
      for (final mapped in _handlers)
        if (mapped.route.routingKeys == null) mapped,
    ];
  }

  MessageHandlerMethod _handlerMethod(
    String name,
    BeanDefinition<Object> definition,
    IntrospectedMethod<Object> method,
  ) {
    final type = '${definition.beanType}';
    final generic = type.indexOf('<');
    return MessageHandlerMethod(
      beanName: name,
      beanTypeName: generic < 0 ? type : type.substring(0, generic),
      method: method,
      classAnnotations: definition.annotations,
      beanFactory: beanFactory,
    );
  }

  MessageRoute? _route(
    MessageMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    for (final compiler in routeCompilers) {
      final before = problems.length;
      final route = compiler.compile(mapping, endpoint, problems);
      if (route != null || problems.length != before) {
        return route;
      }
    }
    problems.add(
      '${endpoint.description}: no route compiler knows the mapping '
      '${mapping.runtimeType}',
    );
    return null;
  }

  static MessageReturnType? _returnTypeOf(MessageEndpoint endpoint) =>
      switch (endpoint.resultType) {
        final type? => MessageReturnType(type, endpoint),
        null => null,
      };

  MessageReturnValueHandler? _returns(
    MessageReturnType? returnType,
    List<String> problems,
  ) {
    if (returnType == null) {
      return null;
    }
    final sendTo = returnType.annotation<SendTo>();
    if (sendTo != null &&
        sendTo.value.isNotEmpty &&
        messagingTemplate == null) {
      problems.add(
        '${returnType.endpoint.description}: @SendTo(${sendTo.value}) sends '
        'through a messaging template, and its MethodMessageHandler has '
        "none: declare a GenericMessagingTemplate bean (a starter's "
        "handler, such as a bot's, takes it), or pass one "
        '(MethodMessageHandler(messagingTemplate: ...))',
      );
    }
    for (final returns in returnValueHandlers) {
      if (returns.supportsReturnType(returnType)) {
        return returns;
      }
    }
    problems.add(
      '${returnType.endpoint.description} returns ${returnType.type}, which '
      'no return value handler takes',
    );
    return null;
  }

  _ExceptionHandler _exceptionHandler(
    MessageHandlerMethod handler,
    List<String> problems,
  ) {
    final annotation = handler.method.annotations
        .whereType<MessageExceptionHandler>()
        .first;
    final specific = [
      for (final resolver in argumentResolvers)
        if (resolver is! PayloadParameterResolver) resolver,
    ];
    IntrospectedParameter? exception;
    final binders = <MessageArgumentResolver?>[];
    for (final parameter in handler.method.parameters) {
      final resolver = specific
          .where((r) => r.supportsParameter(parameter))
          .firstOrNull;
      if (resolver != null) {
        binders.add(resolver);
      } else if (exception == null) {
        exception = parameter;
        binders.add(null);
      } else {
        binders.add(argumentResolvers.last);
      }
    }
    if (exception == null && annotation.value.isEmpty) {
      problems.add(
        '@MessageExceptionHandler ${handler.description}: give the exception '
        'types (@MessageExceptionHandler([MyException])) or take the '
        'exception as a parameter',
      );
    }
    final returnType = _returnTypeOf(handler);
    return _ExceptionHandler(
      handler,
      annotation.value,
      exception,
      binders,
      _returns(returnType, problems),
      returnType,
    );
  }

  // The advice beans that apply to a handler of this one: their kind is
  // every handler's or one of [adviceKinds], and their scope takes the
  // controller of a mapped method, or a function.
  void _readAdvice(BeanDefinitionRegistry registry, List<String> problems) {
    final advised = {
      for (final mapped in _handlers)
        switch (mapped.endpoint.beanName) {
          final name? => _controllers[name],
          null => null,
        },
    };
    final found = <(int, int, _Advice)>[];
    for (final name
        in beanFactory.getBeanNamesForAnnotation<ControllerAdvice>()) {
      if (!registry.containsBeanDefinition(name)) {
        continue;
      }
      final definition = registry.getBeanDefinition(name);
      final annotation = definition.annotations
          .whereType<ControllerAdvice>()
          .firstOrNull;
      final advice = _Advice(annotation, []);
      final anotherProtocols =
          annotation is ProtocolAdvice &&
          !adviceKinds.contains(annotation.runtimeType);
      if (anotherProtocols || !advised.any(advice.appliesTo)) {
        continue;
      }
      advice.handlers.addAll([
        for (final method in definition.annotatedMethods)
          if (method.annotations
              .whereType<MessageExceptionHandler>()
              .isNotEmpty)
            _exceptionHandler(
              _handlerMethod(name, definition, method),
              problems,
            ),
      ]);
      if (advice.handlers.isNotEmpty) {
        found.add((
          definition.order ?? Ordered.lowestPrecedence,
          found.length,
          advice,
        ));
      }
    }
    found.sort(
      (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
    );
    _advice.addAll([for (final (_, _, advice) in found) advice]);
  }

  void _checkAmbiguous(List<String> problems) {
    final byKey = <Object, MappedMessageHandler>{};
    for (final mapped in _handlers) {
      final other = byKey[mapped.route.key];
      if (other != null) {
        problems.add(
          'Ambiguous mapping: ${other.endpoint.description} and '
          '${mapped.endpoint.description} both map '
          '${mapped.route.description}',
        );
      } else {
        byKey[mapped.route.key] = mapped;
      }
    }
  }

  // ---------------------------------------------------------------------
  // Messages
  // ---------------------------------------------------------------------

  Future<void> _dispatch(
    MappedMessageHandler mapped,
    GenericMessage<Object?> message,
  ) async {
    final endpoint = mapped.endpoint;
    var passed = 0;
    Object? failure;
    try {
      for (final interceptor in interceptors) {
        final proceed = interceptor.preHandle(message, endpoint);
        if (!(proceed is Future<bool> ? await proceed : proceed)) {
          return;
        }
        passed++;
      }
      try {
        var result = mapped._call(message);
        if (result is Future<Object?>) {
          result = await result;
        }
        for (var i = passed - 1; i >= 0; i--) {
          final after = interceptors[i].postHandle(message, endpoint, result);
          if (after is Future<void>) {
            await after;
          }
        }
        final returns = mapped._returns;
        if (returns != null) {
          final handled = returns.handleReturnValue(
            result,
            mapped._returnType!,
            message,
          );
          if (handled is Future<void>) {
            await handled;
          }
        }
      } on Object catch (error) {
        if (!await _handleException(error, mapped, message)) {
          rethrow;
        }
      }
    } on Object catch (error) {
      failure = error;
      rethrow;
    } finally {
      for (var i = passed - 1; i >= 0; i--) {
        final after = interceptors[i].afterCompletion(
          message,
          endpoint,
          failure,
        );
        if (after is Future<void>) {
          await after;
        }
      }
    }
  }

  // The exception handler of [error]: the controller's first, then the
  // advice beans' in order; `false` when none takes it.
  Future<bool> _handleException(
    Object error,
    MappedMessageHandler mapped,
    GenericMessage<Object?> message,
  ) async {
    var found = _ExceptionHandler.best(mapped._local, error);
    if (found == null) {
      final controller = switch (mapped.endpoint.beanName) {
        final name? => _controllers[name],
        null => null,
      };
      for (final advice in _advice) {
        if (advice.appliesTo(controller)) {
          found = _ExceptionHandler.best(advice.handlers, error);
          if (found != null) {
            break;
          }
        }
      }
    }
    if (found == null) {
      return false;
    }
    final chosen = found;
    _log.debug(
      () =>
          '${mapped.endpoint.description} failed with ${error.runtimeType}; '
          'handled by ${chosen.handler.description}',
    );
    final result = await chosen.handler.invokeWith(
      chosen.binders,
      message,
      exception: error,
    );
    await chosen.returns?.handleReturnValue(
      result,
      chosen.returnType!,
      message,
    );
    return true;
  }
}

final class _ExceptionHandler {
  _ExceptionHandler(
    this.handler,
    this.declaredTypes,
    this.exceptionParameter,
    this.binders,
    this.returns,
    this.returnType,
  );

  final MessageHandlerMethod handler;
  final List<Type> declaredTypes;
  final IntrospectedParameter? exceptionParameter;
  final List<MessageArgumentResolver?> binders;
  final MessageReturnValueHandler? returns;
  final MessageReturnType? returnType;

  bool handles(Object error) {
    final parameter = exceptionParameter;
    if (declaredTypes.isNotEmpty) {
      return declaredTypes.contains(error.runtimeType) &&
          (parameter == null || parameter.type.isInstance(error));
    }
    return parameter != null && parameter.type.isInstance(error);
  }

  // The handler for the most specific type: an exact declared type first,
  // then the most specific parameter type.
  static _ExceptionHandler? best(
    List<_ExceptionHandler> handlers,
    Object error,
  ) {
    final candidates = handlers.where((h) => h.handles(error)).toList();
    if (candidates.isEmpty) {
      return null;
    }
    final exact = candidates
        .where((h) => h.declaredTypes.contains(error.runtimeType))
        .firstOrNull;
    if (exact != null) {
      return exact;
    }
    var best = candidates.first;
    for (final candidate in candidates.skip(1)) {
      final a = candidate.exceptionParameter?.type;
      final b = best.exceptionParameter?.type;
      if (a != null && b != null && _isSubtype(a, b) && !_isSubtype(b, a)) {
        best = candidate;
      }
    }
    return best;
  }

  static bool _isSubtype(TypeInfo<Object?> a, TypeInfo<Object?> b) =>
      a.capture(<A>() => b.capture(<B>() => <A>[] is List<B>));
}

final class _Advice {
  _Advice(this.annotation, this.handlers);

  final ControllerAdvice? annotation;
  final List<_ExceptionHandler> handlers;

  bool appliesTo(BeanDefinition<Object>? controller) {
    final advice = annotation;
    if (advice == null ||
        (advice.basePackages.isEmpty &&
            advice.assignableTypes.isEmpty &&
            advice.annotations.isEmpty)) {
      return true;
    }
    if (controller == null) {
      return false;
    }
    final source = controller.source ?? '';
    return advice.basePackages.any(source.startsWith) ||
        advice.assignableTypes.any(controller.types.contains) ||
        controller.annotations.any(
          (a) => advice.annotations.contains(a.runtimeType),
        );
  }
}
