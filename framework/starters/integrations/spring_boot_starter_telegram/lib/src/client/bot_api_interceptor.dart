/// Runs around each call of the Bot API the client makes (its waits for
/// a "too many requests" included): to measure the calls, log them, or
/// refuse one.
///
/// The interceptors are beans, in their order (`@Order`, `Ordered`); the
/// first wraps the others. `proceed` makes the call (the next
/// interceptor, at last the transport) and gives its `result`, or throws
/// the refusal's `TelegramApiException`.
///
/// ```dart
/// @Component()
/// class CallLog implements BotApiInterceptor {
///   @override
///   Future<Object?> intercept(
///     String method,
///     Map<String, Object?> parameters,
///     Future<Object?> Function() proceed,
///   ) {
///     log.info('Bot API: $method');
///     return proceed();
///   }
/// }
/// ```
///
/// Spring (Java): what `ClientHttpRequestInterceptor` is to a
/// `RestClient`.
abstract interface class BotApiInterceptor {
  /// Makes the call of [method] with [parameters] by calling [proceed],
  /// or not.
  Future<Object?> intercept(
    String method,
    Map<String, Object?> parameters,
    Future<Object?> Function() proceed,
  );
}
