import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.ai.retry.*` properties: how the model calls are tried
/// again, and which HTTP errors are worth it.
///
/// ```yaml
/// spring:
///   ai:
///     retry:
///       max-attempts: 3
///       backoff:
///         initial-interval: 500ms
///       on-http-codes: [429]
/// ```
///
/// Spring AI (Java): `SpringAiRetryProperties`.
@ConfigurationProperties('spring.ai.retry')
class SpringAiRetryProperties {
  /// How many retries at most (attempts after the first). Default: 10.
  int maxAttempts = 10;

  /// The pauses between the attempts.
  SpringAiRetryBackoffProperties backoff = SpringAiRetryBackoffProperties();

  /// Whether a client error (4xx) is tried again: `false` makes it a
  /// `NonTransientAiException`, `true` a `TransientAiException`. Default:
  /// `false`.
  bool onClientErrors = false;

  /// The HTTP statuses never tried again (a `NonTransientAiException`).
  /// Default: none.
  List<int> excludeOnHttpCodes = [];

  /// The HTTP statuses always tried again (a `TransientAiException`),
  /// such as `429`. Default: none.
  List<int> onHttpCodes = [];
}

/// The `spring.ai.retry.backoff.*` properties: an exponential back-off.
///
/// Spring AI (Java): `SpringAiRetryProperties.Backoff`.
class SpringAiRetryBackoffProperties {
  /// The pause before the first retry. Default: 2 seconds.
  Duration initialInterval = const Duration(seconds: 2);

  /// What each pause is multiplied by for the next. Default: 5.
  int multiplier = 5;

  /// The longest pause. Default: 3 minutes.
  Duration maxInterval = const Duration(minutes: 3);
}
