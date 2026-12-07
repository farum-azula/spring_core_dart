import 'package:spring_web_dart/src/server/server_http_request.dart';
import 'package:spring_web_dart/src/server/server_http_response.dart';

/// Code that runs around every request, before the request reaches a
/// controller.
///
/// Use a filter for work that concerns all requests rather than one
/// endpoint: adding a header, logging, checking a token, rejecting
/// requests early, or wrapping the request or response. Declare it as a
/// bean; the starter runs every `WebFilter` bean in `@Order`, before the
/// handler is looked up, so a filter also sees requests that end in a 404.
/// The security starter's filter chain is one such filter. For work tied
/// to the controllers (with the handler at hand, or after its result),
/// a `HandlerInterceptor` fits better.
///
/// An exception thrown by a filter skips the `@ExceptionHandler` methods
/// and the `HandlerExceptionResolver` beans, and gets the default error
/// answer.
///
/// ```dart
/// // Every answer carries an id the logs can be searched by.
/// @Component()
/// @Order(Ordered.highestPrecedence)
/// class RequestIdFilter implements WebFilter {
///   @override
///   Future<void> doFilter(request, response, chain) {
///     response.headers.set('X-Request-Id', newId());
///     return chain.doFilter(request, response);
///   }
/// }
/// ```
///
/// Spring (Java), with a servlet filter:
/// ```java
/// @Component
/// @Order(Ordered.HIGHEST_PRECEDENCE)
/// class RequestIdFilter implements Filter {
///   public void doFilter(ServletRequest request, ServletResponse response,
///       FilterChain chain) throws IOException, ServletException {
///     ((HttpServletResponse) response).setHeader("X-Request-Id", newId());
///     chain.doFilter(request, response);
///   }
/// }
/// ```
abstract interface class WebFilter {
  /// Handles [request]: call `chain.doFilter` to pass it on (the same
  /// request, or a wrapped one such as a `ServerHttpRequestDecorator`),
  /// or answer through [response] and return without calling the chain.
  Future<void> doFilter(
    ServerHttpRequest request,
    ServerHttpResponse response,
    WebFilterChain chain,
  );
}

/// What comes after a filter: the remaining filters, then the handler.
///
/// A [WebFilter] receives it in `doFilter` and calls it to let the request
/// go on; not calling it stops the request at that filter.
abstract interface class WebFilterChain {
  /// Runs the next filter (or, after the last, the handler) with
  /// [request] and [response], and completes when they are done.
  Future<void> doFilter(ServerHttpRequest request, ServerHttpResponse response);
}

/// A base class for a [WebFilter] that does its work at most once per
/// request and can leave some requests alone.
///
/// Extend it rather than implementing [WebFilter] when a filter should
/// skip some paths ([shouldNotFilter]), or must not run twice when the
/// same request passes the filters again. It marks the request with an
/// attribute named after the filter's class, so a second pass goes
/// straight on down the chain.
///
/// ```dart
/// // Requests are timed, except the health checks of the load balancer.
/// @Component()
/// @Log()
/// class TimingFilter extends OncePerRequestFilter {
///   @override
///   bool shouldNotFilter(ServerHttpRequest request) =>
///       request.path == '/health';
///
///   @override
///   Future<void> doFilterInternal(request, response, chain) async {
///     final watch = Stopwatch()..start();
///     await chain.doFilter(request, response);
///     log.info('${request.path} took ${watch.elapsed}');
///   }
/// }
/// ```
///
/// Spring (Java):
/// ```java
/// @Component
/// class TimingFilter extends OncePerRequestFilter {
///   protected boolean shouldNotFilter(HttpServletRequest request) {
///     return request.getRequestURI().equals("/health");
///   }
///
///   protected void doFilterInternal(HttpServletRequest request,
///       HttpServletResponse response, FilterChain chain) { ... }
/// }
/// ```
abstract class OncePerRequestFilter implements WebFilter {
  /// Whether [request] passes this filter untouched; `false` by default.
  /// Override it to exclude paths or methods.
  bool shouldNotFilter(ServerHttpRequest request) => false;

  /// The filter's work, called instead of [doFilter] for the requests it
  /// handles: call `chain.doFilter` to go on, as in [WebFilter.doFilter].
  Future<void> doFilterInternal(
    ServerHttpRequest request,
    ServerHttpResponse response,
    WebFilterChain chain,
  );

  String get _attribute => '$runtimeType.FILTERED';

  @override
  Future<void> doFilter(
    ServerHttpRequest request,
    ServerHttpResponse response,
    WebFilterChain chain,
  ) {
    if (request.attributes.containsKey(_attribute) ||
        shouldNotFilter(request)) {
      return chain.doFilter(request, response);
    }
    request.attributes[_attribute] = true;
    return doFilterInternal(request, response, chain);
  }
}
