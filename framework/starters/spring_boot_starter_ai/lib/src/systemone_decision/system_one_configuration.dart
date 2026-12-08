import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/decision/decision_model_observation.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/systemone_decision/system_one_api.dart';
import 'package:spring_boot_starter_ai/src/systemone_decision/system_one_decision_model.dart';
import 'package:spring_boot_starter_ai/src/systemone_decision/system_one_properties.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// System One's beans: the `SystemOneApi` client of the group `systemone`,
/// set from `spring.ai.systemone.*`, and the decision model on it, its
/// calls tried again as `spring.ai.systemone.retry.*` says.
///
/// Spring AI (Java): `SystemOneDecisionAutoConfiguration`.
@Configuration()
// The build switch at run time too: an application whose build has every
// module (a test's) gets this one only when it names System One.
@ConditionalOnProperty('spring.ai.model.decision', havingValue: 'systemone')
@ImportHttpServices(group: 'systemone', types: [SystemOneApi])
class SystemOneConfiguration {
  /// The group's base URL, key and timeout, so
  /// `spring.http.serviceclient.systemone.*` is never needed (and still
  /// changes them, after); a rate limit (429) and a server error become a
  /// `TransientAiException`, any other error a `NonTransientAiException`.
  ///
  /// Without a key (neither `spring.ai.systemone.api-key` nor a
  /// `systemOneApiKey` bean) for TypeSafe's own server, the application
  /// fails at startup naming the property; a server of the application's
  /// (Laya, llmman, one on the local network) takes none. Spring AI asks a
  /// key for every server.
  @Bean()
  RestClientHttpServiceGroupConfigurer systemOneGroup(
    SystemOneConnectionProperties properties,
    @Qualifier('systemOneApiKey') ApiKey? apiKey,
  ) {
    if (apiKey == null &&
        (properties.apiKey?.trim().isEmpty ?? true) &&
        Uri.parse(properties.baseUrl).host ==
            Uri.parse(SystemOneDecisionModel.defaultBaseUrl).host) {
      throw StateError(
        'No System One API key configured. Set spring.ai.systemone.api-key.',
      );
    }
    return _group(properties, apiKey);
  }

  static RestClientHttpServiceGroupConfigurer _group(
    SystemOneConnectionProperties properties,
    ApiKey? apiKey,
  ) => RestClientHttpServiceGroupConfigurer.of(
    (groups) => groups.filterByName(['systemone']).forEachClient((
      group,
      builder,
    ) {
      const DefaultAiResponseErrorHandler(onHttpCodes: {429}).applyTo(builder);
      builder.baseUrl(properties.baseUrl);
      ApiKeys.applyTo(builder, apiKey, properties.apiKey);
      if (properties.timeout case final timeout?) {
        builder.readTimeout(timeout);
      }
    }),
  );

  /// The key, warned about in a client application.
  @Bean()
  AiApiKeyContributor systemOneApiKeys(
    SystemOneConnectionProperties properties,
  ) => AiApiKeyContributor.of([
    AiApiKey(
      'spring.ai.systemone.api-key',
      properties.apiKey,
      consequence:
          "whoever has the app can call the System One server's models on "
          'your account, every request billed to you',
    ),
  ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor systemOneAddresses(
    SystemOneConnectionProperties properties,
  ) => AllowedAddressesContributor.of([properties.baseUrl]);

  /// The decision model, its calls retried as `spring.ai.systemone.retry`
  /// says and observed in [observationRegistry]; the application's own
  /// `SystemOneDecisionModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  SystemOneDecisionModel systemOneDecisionModel(
    SystemOneApi api,
    SystemOneConnectionProperties connection,
    SystemOneDecisionProperties properties,
    ObservationRegistry? observationRegistry,
    DecisionModelObservationConvention? observationConvention,
  ) => SystemOneDecisionModel(
    api,
    properties.toOptions(),
    provider: properties.provider,
    retryTemplate: retryTemplate(connection.retry),
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  /// The retries of [retry]: of a lost connection, a rate limit and a
  /// server error, each wait double the one before up to
  /// `max-backoff`, none started after `timeout`.
  ///
  /// Spring AI (Java): `SystemOneRetryUtils.retryTemplate` (which also
  /// waits as long as a rate limit's `Retry-After` asks; here the backoff
  /// applies).
  static RetryTemplate retryTemplate(SystemOneRetryProperties retry) =>
      RetryTemplate(
        retryPolicy: RetryPolicy.builder()
            .maxRetries(retry.maxRetries)
            .include<TransientAiException>()
            .include<ResourceAccessException>()
            .delay(retry.initialBackoff)
            .multiplier(2)
            .maxDelay(retry.maxBackoff)
            .timeout(retry.timeout)
            .build(),
      );
}
