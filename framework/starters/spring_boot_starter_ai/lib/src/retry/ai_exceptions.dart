import 'package:spring_boot_dart/spring_boot_dart.dart'
    show NestedException, NonRetryableException;

/// A failure of a model call that is worth another try: overloaded, rate
/// limited, a server error, a lost connection.
///
/// The starter's retries (`spring.ai.retry.*`) try a call again on it. An
/// HTTP error of a model's API becomes one by the `AiResponseErrorHandler`
/// bean; [cause] then holds the `RestClientResponseException` with the
/// status and the headers (`retry-after`).
///
/// Spring AI (Java): `TransientAiException`.
class TransientAiException implements NestedException, Exception {
  /// The failure saying [message], caused by [cause].
  const TransientAiException(this.message, {this.cause});

  /// What went wrong.
  final String message;

  /// What it came from, when known.
  @override
  final Object? cause;

  @override
  String toString() => 'TransientAiException: $message';
}

/// A failure of a model call that another try would repeat: a bad
/// request, a wrong key, a model that does not exist.
///
/// It is a `NonRetryableException`: no retry policy tries it again, a
/// `@Retryable` method's either.
///
/// Spring AI (Java): `NonTransientAiException`.
class NonTransientAiException
    implements NestedException, NonRetryableException, Exception {
  /// The failure saying [message], caused by [cause].
  const NonTransientAiException(this.message, {this.cause});

  /// What went wrong.
  final String message;

  /// What it came from, when known.
  @override
  final Object? cause;

  @override
  String toString() => 'NonTransientAiException: $message';
}
