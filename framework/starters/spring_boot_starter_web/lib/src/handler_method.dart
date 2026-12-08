import 'dart:async';

import 'package:spring_boot_starter_web/src/api_versioning.dart';
import 'package:spring_boot_starter_web/src/cors.dart';
import 'package:spring_boot_starter_web/src/static_resources.dart';
import 'package:spring_web_dart/spring_web_dart.dart';

/// Code that runs before and after the controller methods, with the
/// method at hand.
///
/// Use an interceptor for work around the controllers that depends on
/// which method answers: timing per endpoint, checks driven by a method's
/// annotation, adding to the result's headers. Unlike a `WebFilter`, it
/// runs only for requests mapped to a controller method, after the method
/// is chosen, and it receives that [HandlerMethod]. Mix it in and
/// override only the steps you need; the defaults do nothing.
///
/// An interceptor runs only when a `WebMvcConfigurer` registers it in
/// `addInterceptors`, optionally for some paths; a `HandlerInterceptor`
/// bean alone is not picked up. Interceptors run in registration order
/// before the method, and in reverse order after it.
///
/// ```dart
/// // Logs how long each controller method takes.
/// final class TimingInterceptor with HandlerInterceptor {
///   @override
///   bool preHandle(request, response, handler) {
///     request.attributes['start'] = DateTime.now();
///     return true;
///   }
///
///   @override
///   void afterCompletion(request, response, handler, error) {
///     final start = request.attributes['start'] as DateTime;
///     log.info('${handler.description}: ${DateTime.now().difference(start)}');
///   }
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// class TimingInterceptor implements HandlerInterceptor {
///   public boolean preHandle(HttpServletRequest request,
///       HttpServletResponse response, Object handler) {
///     request.setAttribute("start", System.nanoTime());
///     return true;
///   }
/// }
/// ```
abstract mixin class HandlerInterceptor {
  /// Runs before the controller method. Return `true` to go on; return
  /// `false` when the interceptor has answered the request itself (the
  /// method is not called, and the interceptors before it get
  /// [afterCompletion]). Throwing makes the exception the request's
  /// answer, through the `@ExceptionHandler` methods. May return a
  /// `Future`.
  FutureOr<bool> preHandle(
    ServerHttpRequest request,
    ServerHttpResponse response,
    HandlerMethod handler,
  ) => true;

  /// Runs after the controller method returned [result] (the value of
  /// its `Future`), before the result is written. The response is not
  /// sent yet, so headers can still be added. Not called when the method
  /// threw.
  FutureOr<void> postHandle(
    ServerHttpRequest request,
    ServerHttpResponse response,
    HandlerMethod handler,
    Object? result,
  ) {}

  /// Runs when the request is done: after the result was written, or
  /// after an exception was answered. [error] is that exception (even
  /// when an `@ExceptionHandler` answered it), `null` on success. Called
  /// only for interceptors whose [preHandle] returned `true`; an exception
  /// thrown here is logged and ignored. Use it for clean-up and timing.
  FutureOr<void> afterCompletion(
    ServerHttpRequest request,
    ServerHttpResponse response,
    HandlerMethod handler,
    Object? error,
  ) {}
}

/// The list of [HandlerInterceptor]s a `WebMvcConfigurer` fills in its
/// `addInterceptors` method, each with the paths it applies to.
///
/// The starter creates the registry, hands it to every
/// `WebMvcConfigurer` bean, and runs the interceptors in the order they
/// were added.
///
/// ```dart
/// @Configuration()
/// class WebConfig with WebMvcConfigurer {
///   // Time the API calls, but not the health checks.
///   @override
///   void addInterceptors(InterceptorRegistry registry) => registry
///       .addInterceptor(TimingInterceptor())
///       .addPathPatterns(['/api/**'])
///       .excludePathPatterns(['/api/health']);
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// @Configuration
/// class WebConfig implements WebMvcConfigurer {
///   @Override
///   public void addInterceptors(InterceptorRegistry registry) {
///     registry.addInterceptor(new TimingInterceptor())
///         .addPathPatterns("/api/**")
///         .excludePathPatterns("/api/health");
///   }
/// }
/// ```
final class InterceptorRegistry {
  final _registrations = <InterceptorRegistration>[];

  /// Adds [interceptor] after those already added, for every path until
  /// the returned registration restricts it.
  InterceptorRegistration addInterceptor(HandlerInterceptor interceptor) {
    final registration = InterceptorRegistration._(interceptor);
    _registrations.add(registration);
    return registration;
  }

  /// The registrations in the order they were added (read-only).
  List<InterceptorRegistration> get registrations =>
      List.unmodifiable(_registrations);
}

/// One interceptor of an [InterceptorRegistry] with the paths it applies
/// to, set with chained calls.
///
/// Paths are path patterns (`/api/**`, `/books/{isbn}`) matched against
/// the request path without the context path. With no included pattern
/// the interceptor applies to every path; an excluded pattern wins over
/// an included one.
final class InterceptorRegistration {
  InterceptorRegistration._(this.interceptor);

  /// The interceptor this registration applies.
  final HandlerInterceptor interceptor;

  final _include = <PathPattern>[];
  final _exclude = <PathPattern>[];

  /// Restricts the interceptor to paths matching one of [patterns];
  /// repeated calls add patterns. Returns this registration.
  InterceptorRegistration addPathPatterns(List<String> patterns) {
    _include.addAll(patterns.map(PathPattern.parse));
    return this;
  }

  /// Keeps the interceptor away from paths matching one of [patterns],
  /// even when they are included. Returns this registration.
  InterceptorRegistration excludePathPatterns(List<String> patterns) {
    _exclude.addAll(patterns.map(PathPattern.parse));
    return this;
  }

  /// Whether the interceptor runs for a request to [path]: it matches an
  /// included pattern (or none is set) and no excluded one.
  bool appliesTo(String path) =>
      (_include.isEmpty || _include.any((p) => p.matches(path))) &&
      !_exclude.any((p) => p.matches(path));
}

/// A bean that adds interceptors, CORS rules or argument resolvers to
/// the controllers, or mappings of static resources.
///
/// The starter sets up the controllers with no interceptors, no global
/// CORS rules and only its own argument resolvers. To add any of them,
/// declare a bean that mixes this in and override the methods you need;
/// the others do nothing. The starter calls every `WebMvcConfigurer` bean
/// once, while it creates the controllers' mapping at startup, in bean
/// order.
///
/// ```dart
/// @Configuration()
/// class WebConfig with WebMvcConfigurer {
///   // The shop's pages may call the API from the browser.
///   @override
///   void addCorsMappings(CorsRegistry registry) => registry
///       .addMapping('/api/**')
///       .allowedOrigins(['https://shop.example']);
///
///   // Controllers can declare a `Tenant` parameter.
///   @override
///   void addArgumentResolvers(
///     List<HandlerMethodArgumentResolver> resolvers,
///   ) => resolvers.add(TenantResolver());
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// @Configuration
/// class WebConfig implements WebMvcConfigurer {
///   @Override
///   public void addCorsMappings(CorsRegistry registry) {
///     registry.addMapping("/api/**").allowedOrigins("https://shop.example");
///   }
///
///   @Override
///   public void addArgumentResolvers(
///       List<HandlerMethodArgumentResolver> resolvers) {
///     resolvers.add(new TenantResolver());
///   }
/// }
/// ```
abstract mixin class WebMvcConfigurer {
  /// Override to add [HandlerInterceptor]s, each for all paths or some.
  void addInterceptors(InterceptorRegistry registry) {}

  /// Override to add CORS rules by path pattern; they apply to every
  /// controller on those paths, combined with its `@CrossOrigin`.
  void addCorsMappings(CorsRegistry registry) {}

  /// Override to add [HandlerMethodArgumentResolver]s to [resolvers];
  /// they are asked in list order, before the built-in ones.
  void addArgumentResolvers(List<HandlerMethodArgumentResolver> resolvers) {}

  /// Override to serve static resources under more path patterns, from
  /// more locations, with their own caching; see
  /// [ResourceHandlerRegistry]. A pattern added here replaces the default
  /// mapping of `spring.mvc.static-path-pattern` when it is the same
  /// pattern, as in Spring Boot.
  void addResourceHandlers(ResourceHandlerRegistry registry) {}

  /// Override to read the API version of the requests (a header, a query
  /// parameter, a path segment, a media type parameter) and to say which
  /// versions are served; see [ApiVersionConfigurer]. Called after
  /// `spring.mvc.apiversion.*` is applied, only when
  /// `spring.mvc.apiversion.enabled: true` puts the version routing in
  /// the build.
  void configureApiVersioning(ApiVersionConfigurer configurer) {}
}
