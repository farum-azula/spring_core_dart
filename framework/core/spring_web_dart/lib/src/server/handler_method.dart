import 'dart:async';

import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:spring_web_dart/src/server/server_http_request.dart';
import 'package:spring_web_dart/src/server/server_http_response.dart';

/// One controller method that answers requests: which bean it belongs to
/// and how to call it.
///
/// The starter builds one per mapped method when the context starts, from
/// the description the generator wrote. Applications meet it in a
/// `HandlerInterceptor`, which receives the handler of the request and can
/// read its annotations, and in the `bestMatchingHandlerAttribute`
/// attribute of the request. The method is called on the bean as the
/// container holds it, so AOP advice on the controller (`@Cacheable`,
/// method validation) applies.
///
/// ```dart
/// // An interceptor that lets only admins call methods marked @AdminOnly.
/// @override
/// bool preHandle(request, response, HandlerMethod handler) {
///   if (handler.annotation<AdminOnly>() != null && !isAdmin(request)) {
///     throw ResponseStatusException(HttpStatus.forbidden);
///   }
///   return true;
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// public boolean preHandle(HttpServletRequest request,
///     HttpServletResponse response, Object handler) {
///   if (handler instanceof HandlerMethod method
///       && method.hasMethodAnnotation(AdminOnly.class) && !isAdmin(request)) {
///     throw new ResponseStatusException(HttpStatus.FORBIDDEN);
///   }
///   return true;
/// }
/// ```
final class HandlerMethod {
  /// The [method] of the bean [beanName], an instance of the class
  /// [beanTypeName]. Created by the starter.
  HandlerMethod({
    required this.beanName,
    required this.beanTypeName,
    required this.method,
    required this.classAnnotations,
    required this._beanFactory,
  });

  /// The name of the controller bean, such as `bookController`.
  final String beanName;

  /// The name of the controller class, used in messages and
  /// [description].
  final String beanTypeName;

  /// The method as the generator described it: its name, parameters,
  /// annotations and result type, and a way to invoke it.
  final IntrospectedMethod<Object> method;

  /// The annotations on the controller class, such as its
  /// `@RequestMapping` or `@CrossOrigin`.
  final List<Object> classAnnotations;

  final BeanFactory _beanFactory;

  /// The class and method name, such as `BookController.find`, as logs
  /// and error messages show it.
  String get description => '$beanTypeName.${method.name}';

  /// The method's parameters, positional first, then named.
  late final List<MethodParameter> parameters = [
    for (final (index, parameter) in method.parameters.indexed)
      MethodParameter(this, index, parameter),
  ];

  /// The annotation of type [A] on the method or, when the method has
  /// none, on the controller class; `null` when neither has one.
  A? annotation<A>() =>
      method.annotations.whereType<A>().firstOrNull ??
      classAnnotations.whereType<A>().firstOrNull;

  /// The object the method is called on: the bean from the container, a
  /// proxy when advice applies.
  ///
  /// A proxy that implements only the bean's interfaces (a `final` or
  /// `sealed` controller, or a build with `aop_proxies: interfaces`)
  /// cannot take the call of a method of the class, so the method is
  /// called on what the proxy holds, when the proxy advises nothing of it.
  /// When it does, an `AopConfigException` is thrown: advice (a security
  /// rule, a transaction) is never skipped for a request.
  Object resolveBean() =>
      method.receiverOf(_beanFactory.getBeanByName(beanName));

  @override
  String toString() => description;
}

/// One parameter of a controller method: its name, type and annotations.
///
/// A [HandlerMethodArgumentResolver] receives it to decide whether it
/// fills the parameter and, per request, which value to give.
///
/// ```dart
/// // Fill every parameter marked @CurrentUser.
/// @override
/// bool supportsParameter(MethodParameter parameter) =>
///     parameter.has<CurrentUser>();
/// ```
///
/// Spring (Java):
/// ```java
/// public boolean supportsParameter(MethodParameter parameter) {
///   return parameter.hasParameterAnnotation(CurrentUser.class);
/// }
/// ```
final class MethodParameter {
  /// The parameter at [index] of [handler], described by [parameter].
  /// Created by the starter.
  MethodParameter(this.handler, this.index, this.parameter);

  /// The controller method the parameter belongs to.
  final HandlerMethod handler;

  /// The position among all parameters, positional first, then named
  /// (from 0).
  final int index;

  /// The generator's description of the parameter, with whether it is
  /// named and whether it is required.
  final IntrospectedParameter parameter;

  /// The parameter's name in the source code.
  String get name => parameter.name;

  /// The declared type, with its type arguments and nullability:
  /// `type.type` is the Dart `Type`, `type.nullable` tells whether `null`
  /// is accepted.
  TypeInfo<Object?> get type => parameter.type;

  /// The annotations on the parameter.
  List<Object> get annotations => parameter.annotations;

  /// The first annotation of type [A] on the parameter, or `null`; use it
  /// to read the annotation's values.
  A? annotation<A>() => parameter.annotations.whereType<A>().firstOrNull;

  /// Whether the parameter has an annotation of type [A].
  bool has<A>() => parameter.annotations.whereType<A>().isNotEmpty;

  @override
  String toString() => '${handler.description}($name)';
}

/// Supplies the value of controller parameters that the starter does
/// not know how to fill.
///
/// The starter fills path variables, query parameters, headers, cookies,
/// bodies and a few types (the request, the response, the `Principal`).
/// When a controller wants something else, computed from the request,
/// such as the current tenant or user, a resolver provides it, so each
/// controller method just declares a parameter instead of repeating the
/// lookup. Register it in `WebMvcConfigurer.addArgumentResolvers`, or
/// declare it as a bean (what a library that does not depend on the web
/// starter does): the beans come before the configurers' resolvers.
///
/// At startup, [supportsParameter] is asked once for every parameter of
/// every controller method; the first resolver that says yes fills it on
/// each request. Custom resolvers are asked before the built-in ones
/// (Spring asks them after), so they can take over any parameter, which
/// the security starter needs for `@AuthenticationPrincipal`.
///
/// ```dart
/// // Controllers declare a `Tenant tenant` parameter; it comes from the
/// // X-Tenant header.
/// final class TenantResolver implements HandlerMethodArgumentResolver {
///   @override
///   bool supportsParameter(MethodParameter parameter) =>
///       parameter.type.type == Tenant;
///
///   @override
///   Object? resolveArgument(MethodParameter parameter,
///           ServerHttpRequest request, ServerHttpResponse response) =>
///       Tenant(request.headers['X-Tenant'] ?? 'default');
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// class TenantResolver implements HandlerMethodArgumentResolver {
///   public boolean supportsParameter(MethodParameter parameter) {
///     return parameter.getParameterType() == Tenant.class;
///   }
///
///   public Object resolveArgument(MethodParameter parameter,
///       ModelAndViewContainer mav, NativeWebRequest request,
///       WebDataBinderFactory binders) {
///     return new Tenant(request.getHeader("X-Tenant"));
///   }
/// }
/// ```
abstract interface class HandlerMethodArgumentResolver {
  /// Whether this resolver fills [parameter]. Asked once per parameter
  /// when the context starts, not per request.
  bool supportsParameter(MethodParameter parameter);

  /// The value of [parameter] for this [request]; may return a `Future`.
  /// An exception becomes the error answer of the request, so throw a
  /// `ResponseStatusException` for a 400 or 401.
  FutureOr<Object?> resolveArgument(
    MethodParameter parameter,
    ServerHttpRequest request,
    ServerHttpResponse response,
  );
}
