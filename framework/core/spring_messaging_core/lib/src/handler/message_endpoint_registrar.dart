import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_messaging_core/src/annotations.dart';
import 'package:spring_messaging_core/src/handler/bean_method_endpoint.dart';
import 'package:spring_messaging_core/src/handler/bound_message_endpoint.dart';
import 'package:spring_messaging_core/src/handler/controller_advice_bean.dart';
import 'package:spring_messaging_core/src/handler/endpoint_binder.dart';
import 'package:spring_messaging_core/src/handler/exception_handler_method.dart';
import 'package:spring_messaging_core/src/handler/mapped_message_endpoint.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint_registration.dart';
import 'package:spring_messaging_core/src/handler/message_endpoint_registry.dart';
import 'package:spring_messaging_core/src/handler/method_message_handler.dart';
import 'package:spring_messaging_core/src/route/message_route.dart';
import 'package:spring_web_dart/spring_web_dart.dart' show ControllerAdvice;

/// Reads the endpoints of a `MethodMessageHandler`, once, at start: the
/// mapped methods of the `@Controller()` beans and the registrations,
/// each compiled into a route and bound, with the exception handlers
/// that take its exceptions. Every problem it meets is kept, and
/// [register] fails with them all.
final class MessageEndpointRegistrar(
  final MethodMessageHandler _handler,
  final EndpointBinder _binder,
) {
  final List<String> _problems = [];

  final Map<String, BeanDefinition<Object>> _controllers = {};

  final Map<String, List<BeanMethodEndpoint>> _exceptionHandlerEndpoints = {};

  final Map<String?, List<ExceptionHandlerMethod>> _exceptionHandlers = {};

  late final List<ControllerAdviceBean> _adviceBeans = _readAdviceBeans();

  /// The endpoints, each ready to be called; a `StateError` with every
  /// problem of the mappings, of the parameters and of the results when
  /// there is one.
  MessageEndpointRegistry register() {
    final endpoints = <BoundMessageEndpoint>[];
    for (final registration in [
      ..._readControllers(),
      ..._handler.registrations,
    ]) {
      final endpoint = _bind(registration, endpoints.length);
      if (endpoint != null) {
        endpoints.add(endpoint);
      }
    }
    _checkAmbiguity(endpoints);
    if (_problems.isNotEmpty) {
      throw StateError(
        'Invalid message handlers:\n'
        '${{..._problems}.map((problem) => '  - $problem').join('\n')}',
      );
    }
    return MessageEndpointRegistry(endpoints);
  }

  // The mapped methods of the controllers, as the registrations a router
  // would make of them; their exception handler methods are kept aside.
  List<MessageEndpointRegistration> _readControllers() {
    final beanFactory = _handler.beanFactory;
    final acceptsMapping = _handler.acceptsMapping;
    final registrations = <MessageEndpointRegistration>[];
    for (final name in beanFactory.getBeanNamesForAnnotation<Controller>()) {
      if (!beanFactory.containsBeanDefinition(name)) {
        continue;
      }
      final definition = beanFactory.getBeanDefinition(name);
      _controllers[name] = definition;
      for (final method in definition.annotatedMethods) {
        final endpoint = BeanMethodEndpoint(
          name,
          definition,
          method,
          beanFactory,
        );
        if (method.annotations.any(_isExceptionHandler)) {
          (_exceptionHandlerEndpoints[name] ??= []).add(endpoint);
        }
        final mappings = [
          for (final mapping in method.annotations.whereType<MessageMapping>())
            if (acceptsMapping == null || acceptsMapping(mapping)) mapping,
        ];
        if (mappings.length > 1) {
          _report(endpoint, const ['has several message mappings; use one']);
        } else if (mappings.isNotEmpty) {
          registrations.add(
            MessageEndpointRegistration(mappings.single, endpoint),
          );
        }
      }
    }
    return registrations;
  }

  // The advice beans of this handler, in their order: the plain ones, and
  // those of the protocol's own kinds.
  List<ControllerAdviceBean> _readAdviceBeans() {
    final beanFactory = _handler.beanFactory;
    final adviceBeans = <ControllerAdviceBean>[];
    for (final name
        in beanFactory.getBeanNamesForAnnotation<ControllerAdvice>()) {
      if (!beanFactory.containsBeanDefinition(name)) {
        continue;
      }
      final definition = beanFactory.getBeanDefinition(name);
      final annotation = definition.annotations
          .whereType<ControllerAdvice>()
          .firstOrNull;
      if (annotation is ProtocolAdvice &&
          !_handler.protocolAdviceTypes.contains(annotation.runtimeType)) {
        continue;
      }
      adviceBeans.add(
        ControllerAdviceBean(
          annotation,
          definition.order ?? Ordered.lowestPrecedence,
          () => _readExceptionHandlers([
            for (final method in definition.annotatedMethods)
              if (method.annotations.any(_isExceptionHandler))
                BeanMethodEndpoint(
                  name,
                  definition,
                  method,
                  beanFactory,
                ),
          ]),
        ),
      );
    }
    return OrderComparator.sort(adviceBeans);
  }

  static bool _isExceptionHandler(Object annotation) =>
      annotation is MessageExceptionHandler;

  // The exception handlers of the methods of one bean, [endpoints]. Two
  // methods that take the same type are a problem: the second would
  // never be called.
  List<ExceptionHandlerMethod> _readExceptionHandlers(
    List<BeanMethodEndpoint> endpoints,
  ) {
    final exceptionHandlers = [
      for (final endpoint in endpoints) ..._exceptionHandlersIn(endpoint),
    ];
    final byType = <Type, ExceptionHandlerMethod>{};
    for (final exceptionHandler in exceptionHandlers) {
      final type = exceptionHandler.exceptionType;
      final other = byType[type.type] ??= exceptionHandler;
      if (!identical(other.endpoint, exceptionHandler.endpoint)) {
        _problems.add(
          'Ambiguous exception handlers: ${other.endpoint.description} and '
          '${exceptionHandler.endpoint.description} both handle $type',
        );
      }
    }
    return ExceptionHandlerMethod.mostSpecificFirst(exceptionHandlers);
  }

  List<ExceptionHandlerMethod> _exceptionHandlersIn(
    BeanMethodEndpoint endpoint,
  ) {
    final problems = <String>[];
    final exceptionHandlers = ExceptionHandlerMethod.allOf(
      endpoint,
      _binder,
      problems,
    );
    _report(endpoint, problems);
    return exceptionHandlers;
  }

  // The exception handlers of the endpoints of the bean [beanName]
  // (`null`: of the functions): its own, then those of the advice beans
  // that apply to it. Read once for the bean.
  List<ExceptionHandlerMethod> _exceptionHandlersOf(String? beanName) =>
      _exceptionHandlers[beanName] ??= [
        ..._readExceptionHandlers(
          _exceptionHandlerEndpoints[beanName] ?? const [],
        ),
        for (final adviceBean in _adviceBeans)
          if (adviceBean.appliesTo(_controllers[beanName]))
            ...adviceBean.exceptionHandlers,
      ];

  // [registration] with its route, its arguments, what is done with its
  // result and what the interceptors run around it; `null` when something
  // of it is a problem. The exception handlers of its bean are read
  // first: their problems are their own.
  BoundMessageEndpoint? _bind(
    MessageEndpointRegistration registration,
    int declarationIndex,
  ) {
    final endpoint = registration.endpoint;
    final exceptionHandlers = _exceptionHandlersOf(endpoint.beanName);
    final problems = <String>[];
    final route = _compile(
      registration.mapping,
      endpoint,
      problems,
    );
    final invoke = endpoint.bind(_binder.argumentsOf(endpoint, problems));
    final returnValueAction = _binder.returnValueActionOf(endpoint, problems);
    final interceptions = [
      for (final interceptor in _handler.interceptors)
        ?interceptor.bind(endpoint, problems),
    ];
    if (route == null || problems.isNotEmpty) {
      _report(endpoint, problems);
      return null;
    }
    return BoundMessageEndpoint(
      MappedMessageEndpoint(
        registration.mapping,
        route,
        endpoint,
        declarationIndex,
      ),
      invoke,
      returnValueAction,
      interceptions,
      exceptionHandlers,
    );
  }

  // The route of [mapping], by the first compiler that knows its kind.
  MessageRoute? _compile(
    MessageMapping mapping,
    MessageEndpoint endpoint,
    List<String> problems,
  ) {
    final problemCount = problems.length;
    for (final compiler in _handler.routeCompilers) {
      final route = compiler.compile(
        mapping,
        endpoint,
        problems,
      );
      if (route != null || problems.length != problemCount) {
        return route;
      }
    }
    problems.add('no route compiler knows the mapping ${mapping.runtimeType}');
    return null;
  }

  // Each of [problems] as the report says it: named after [endpoint].
  void _report(MessageEndpoint endpoint, List<String> problems) =>
      _problems.addAll([
        for (final problem in problems) '${endpoint.description}: $problem',
      ]);

  void _checkAmbiguity(List<BoundMessageEndpoint> endpoints) {
    final byAmbiguityKey = <Object, BoundMessageEndpoint>{};
    for (final endpoint in endpoints) {
      final other = byAmbiguityKey[endpoint.route.ambiguityKey];
      if (other == null) {
        byAmbiguityKey[endpoint.route.ambiguityKey] = endpoint;
      } else if (other.route.description == endpoint.route.description) {
        _problems.add(
          'Ambiguous mapping: ${other.endpoint.description} and '
          '${endpoint.endpoint.description} both map '
          '${endpoint.route.description}',
        );
      } else {
        _problems.add(
          'Ambiguous mapping: ${other.route.description} of '
          '${other.endpoint.description} and ${endpoint.route.description} '
          'of ${endpoint.endpoint.description} take the same messages',
        );
      }
    }
  }
}
