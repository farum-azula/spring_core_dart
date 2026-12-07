import 'dart:async';

import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// The retries of the model calls: the templates a model uses when it is
/// given none, and [execute], which runs a call under one.
///
/// A model of the starter runs its blocking call (`call`, never a stream
/// once it has begun) through [execute] with the `retryTemplate` bean, set
/// from `spring.ai.retry.*`; a model made by hand without a template uses
/// [defaultRetryTemplate].
///
/// Spring AI (Java): `RetryUtils`.
abstract final class RetryUtils {
  /// The retries of Spring AI's defaults: 10 retries of a
  /// [TransientAiException] or a `ResourceAccessException` (no answer),
  /// 2 seconds apart at first, each pause 5 times the one before, at most
  /// 3 minutes.
  ///
  /// Spring AI (Java): `RetryUtils.DEFAULT_RETRY_TEMPLATE`.
  static final RetryTemplate defaultRetryTemplate = retryTemplate(
    maxAttempts: 10,
    initialInterval: const Duration(seconds: 2),
    multiplier: 5,
    maxInterval: const Duration(minutes: 3),
  );

  /// The retries of a test: 10 retries 100 ms apart.
  ///
  /// Spring AI (Java): `RetryUtils.SHORT_RETRY_TEMPLATE`.
  static final RetryTemplate shortRetryTemplate = retryTemplate(
    maxAttempts: 10,
    initialInterval: const Duration(milliseconds: 100),
    multiplier: 1,
  );

  /// The error handler of Spring AI's defaults: a 4xx is a
  /// [NonTransientAiException], any other error a [TransientAiException].
  ///
  /// Spring AI (Java): `RetryUtils.DEFAULT_RESPONSE_ERROR_HANDLER`.
  static const AiResponseErrorHandler defaultResponseErrorHandler =
      DefaultAiResponseErrorHandler();

  /// A template of [maxAttempts] retries (attempts after the first) of a
  /// [TransientAiException] or a `ResourceAccessException`, the first
  /// [initialInterval] after the failure, each pause [multiplier] times the
  /// one before and at most [maxInterval]. A warning is logged for each
  /// retry that fails, with the failure.
  ///
  /// Spring AI (Java): the `retryTemplate` bean of
  /// `SpringAiRetryAutoConfiguration`.
  static RetryTemplate retryTemplate({
    required int maxAttempts,
    required Duration initialInterval,
    required double multiplier,
    Duration? maxInterval,
  }) {
    final policy = RetryPolicy.builder()
        .maxRetries(maxAttempts)
        .include<TransientAiException>()
        .include<ResourceAccessException>()
        .delay(initialInterval)
        .multiplier(multiplier);
    if (maxInterval != null) {
      policy.maxDelay(maxInterval);
    }
    return RetryTemplate(
      retryPolicy: policy.build(),
      retryListener: _RetryWarning(),
    );
  }

  /// Runs [retryable] under [retryTemplate] and returns its result; when
  /// the retries give up, the last failure itself is thrown (not a
  /// `RetryException`).
  static Future<R> execute<R>(
    RetryTemplate retryTemplate,
    FutureOr<R> Function() retryable,
  ) => retryTemplate.invoke(retryable, name: 'spring.ai.model.call');
}

// Spring AI counts the failed retries of a template, not of a call.
final class _RetryWarning extends RetryListener {
  static const _log = SpringLog('spring.ai.retry');

  int _retries = 0;

  @override
  void onRetryFailure(RetryPolicy retryPolicy, String name, Object error) {
    _retries++;
    _log.warning('Retry error. Retry count: $_retries', error: error);
  }
}
