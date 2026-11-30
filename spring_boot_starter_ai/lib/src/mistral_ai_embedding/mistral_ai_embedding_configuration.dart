import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_embedding/mistral_ai_embedding_api.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_embedding/mistral_ai_embedding_model.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_embedding/mistral_ai_embedding_properties.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Mistral AI's embedding beans: the `MistralAiEmbeddingApi` client of the
/// group `mistral-ai-embedding`, set from `spring.ai.mistralai.embedding.*`
/// (else the chat model's `spring.ai.mistralai.base-url` and `api-key`),
/// and the embedding model on it.
///
/// Spring AI (Java): `MistralAiEmbeddingAutoConfiguration`.
@Configuration()
@ImportHttpServices(
  group: 'mistral-ai-embedding',
  types: [MistralAiEmbeddingApi],
)
class MistralAiEmbeddingConfiguration {
  /// The group's base URL and key, so
  /// `spring.http.serviceclient.mistral-ai-embedding.*` is never needed
  /// (and still changes them, after); its errors become Spring AI's
  /// exceptions by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer mistralAiEmbeddingGroup(
    MistralAiEmbeddingProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('mistralAiApiKey') ApiKey? apiKey,
  ) {
    final baseUrl = _baseUrl(properties, environment);
    final key =
        properties.apiKey ??
        environment.getProperty('spring.ai.mistralai.api-key');
    return RestClientHttpServiceGroupConfigurer.of(
      (groups) => groups.filterByName(['mistral-ai-embedding']).forEachClient(
        (group, builder) {
          (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
            builder,
          );
          builder.baseUrl(baseUrl);
          ApiKeys.applyTo(builder, apiKey, key);
        },
      ),
    );
  }

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor mistralAiEmbeddingApiKeys(
    MistralAiEmbeddingProperties properties,
    Environment environment,
  ) => AiApiKeyContributor.of([
    AiApiKey(
      'spring.ai.mistralai.embedding.api-key',
      properties.apiKey,
      consequence: _keyConsequence,
    ),
    AiApiKey(
      'spring.ai.mistralai.api-key',
      environment.getProperty('spring.ai.mistralai.api-key'),
      consequence: _keyConsequence,
    ),
  ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor mistralAiEmbeddingAddresses(
    MistralAiEmbeddingProperties properties,
    Environment environment,
  ) => AllowedAddressesContributor.of([_baseUrl(properties, environment)]);

  /// The embedding model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `MistralAiEmbeddingModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  MistralAiEmbeddingModel mistralAiEmbeddingModel(
    MistralAiEmbeddingApi api,
    MistralAiEmbeddingProperties properties,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    EmbeddingModelObservationConvention? observationConvention,
  ) => MistralAiEmbeddingModel(
    api,
    properties.toOptions(),
    metadataMode: properties.metadataMode,
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static String _baseUrl(
    MistralAiEmbeddingProperties properties,
    Environment environment,
  ) =>
      properties.baseUrl ??
      environment.getProperty('spring.ai.mistralai.base-url') ??
      'https://api.mistral.ai';
}

const _keyConsequence =
    "whoever has the app can call Mistral AI's API on your workspace: every "
    'request is billed to you, and its files, batches, fine-tuning jobs and '
    'agents can be read and deleted';
