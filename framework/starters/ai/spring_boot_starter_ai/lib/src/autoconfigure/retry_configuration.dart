import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/retry_properties.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The retries of the model calls: the `retryTemplate` every provider's
/// model runs its blocking call with, and the `responseErrorHandler`
/// every provider's HTTP service group turns its errors into Spring AI's
/// exceptions with; both set from `spring.ai.retry.*`, each replaced by
/// an application's own bean of its type.
///
/// Spring AI (Java): `SpringAiRetryAutoConfiguration`.
@Configuration()
class SpringAiRetryConfiguration {
  /// The retries of a `TransientAiException` or a
  /// `ResourceAccessException`, with a warning for each that fails.
  @Bean()
  @ConditionalOnMissingBean()
  RetryTemplate retryTemplate(SpringAiRetryProperties properties) =>
      RetryUtils.retryTemplate(
        maxAttempts: properties.maxAttempts,
        initialInterval: properties.backoff.initialInterval,
        multiplier: properties.backoff.multiplier.toDouble(),
        maxInterval: properties.backoff.maxInterval,
      );

  /// The exceptions of the HTTP errors, by `on-client-errors`,
  /// `on-http-codes` and `exclude-on-http-codes`.
  @Bean()
  @ConditionalOnMissingBean()
  AiResponseErrorHandler responseErrorHandler(
    SpringAiRetryProperties properties,
  ) => DefaultAiResponseErrorHandler(
    onClientErrors: properties.onClientErrors,
    onHttpCodes: {...properties.onHttpCodes},
    excludeOnHttpCodes: {...properties.excludeOnHttpCodes},
  );
}
