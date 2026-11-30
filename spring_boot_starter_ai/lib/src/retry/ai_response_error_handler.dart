import 'dart:async';

import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Turns the error responses of a model's API into Spring AI's
/// exceptions: a [TransientAiException] for one worth another try, a
/// [NonTransientAiException] for one another try would repeat. The
/// retries (`spring.ai.retry.*`) try the first again and not the second.
///
/// The starter's bean `responseErrorHandler` is a
/// [DefaultAiResponseErrorHandler] set from `spring.ai.retry.*`; each
/// provider's HTTP service group gets it as a status handler of its
/// `RestClient` ([applyTo]). An application's own bean of this type
/// replaces it.
///
/// Spring AI (Java): the `ResponseErrorHandler` bean of
/// `SpringAiRetryAutoConfiguration` (Spring's `ResponseErrorHandler` is
/// a `RestTemplate` type; a `RestClient` here takes status handlers,
/// [hasError] and [handleError]).
abstract class AiResponseErrorHandler {
  /// A handler.
  const AiResponseErrorHandler();

  /// Whether a response of [status] is an error this handler takes.
  bool hasError(HttpStatusCode status);

  /// Throws the exception of [response], whose status [hasError] took.
  FutureOr<void> handleError(HttpRequest request, HttpResponse response);

  /// Makes this handler the status handler of every call of [builder].
  void applyTo(RestClientBuilder builder) =>
      builder.defaultStatusHandler(hasError, handleError);
}

/// The handler of every 4xx and 5xx: a status of [onHttpCodes] is
/// transient; a client error (4xx) is not, unless [onClientErrors]; a
/// status of [excludeOnHttpCodes] is not; any other is. The message is
/// `HTTP <status> - <body>`; the exception's cause is the
/// `RestClientResponseException` of the response.
///
/// So by default a 5xx is tried again and a 4xx is not: a 429 (rate
/// limited) is retried only with `on-client-errors: true` or
/// `on-http-codes: [429]`, as in Spring AI.
///
/// Spring AI (Java): the `responseErrorHandler` of
/// `SpringAiRetryAutoConfiguration`, and with its defaults
/// `RetryUtils.DEFAULT_RESPONSE_ERROR_HANDLER`.
final class DefaultAiResponseErrorHandler extends AiResponseErrorHandler {
  /// The handler of these rules; by default a 4xx is not transient and a
  /// 5xx is.
  const DefaultAiResponseErrorHandler({
    this.onClientErrors = false,
    this.onHttpCodes = const {},
    this.excludeOnHttpCodes = const {},
  });

  /// Whether a client error (4xx) is transient.
  final bool onClientErrors;

  /// The statuses that are always transient.
  final Set<int> onHttpCodes;

  /// The statuses that are never transient (unless in [onHttpCodes]).
  final Set<int> excludeOnHttpCodes;

  @override
  bool hasError(HttpStatusCode status) => status.isError;

  @override
  void handleError(HttpRequest request, HttpResponse response) {
    final status = response.statusCode;
    final body = response.bodyBytes.isEmpty
        ? 'No response body available'
        : response.bodyText;
    final message = 'HTTP ${status.value} - $body';
    final cause = RestClientResponseException.of(response);
    if (onHttpCodes.contains(status.value)) {
      throw TransientAiException(message, cause: cause);
    }
    if (!onClientErrors && status.is4xxClientError) {
      throw NonTransientAiException(message, cause: cause);
    }
    if (excludeOnHttpCodes.contains(status.value)) {
      throw NonTransientAiException(message, cause: cause);
    }
    throw TransientAiException(message, cause: cause);
  }
}
