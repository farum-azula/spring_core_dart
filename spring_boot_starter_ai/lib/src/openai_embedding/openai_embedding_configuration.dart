import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection_details.dart';
import 'package:spring_boot_starter_ai/src/openai_embedding/openai_embedding_api.dart';
import 'package:spring_boot_starter_ai/src/openai_embedding/openai_embedding_model.dart';
import 'package:spring_boot_starter_ai/src/openai_embedding/openai_embedding_properties.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's embedding beans: the `OpenAiEmbeddingApi` client of the group
/// `openai-embedding`, set from `spring.ai.openai.embedding.*` (else the
/// chat model's `spring.ai.openai.*`), and the embedding model on it.
///
/// Spring AI (Java): `OpenAiEmbeddingAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'openai-embedding', types: [OpenAiEmbeddingApi])
class OpenAiEmbeddingConfiguration {
  /// The group's base URL, key, organization, project, headers and timeout, so
  /// `spring.http.serviceclient.openai-embedding.*` is never needed (and still
  /// changes them, after); its errors become Spring AI's exceptions by
  /// [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer openAiEmbeddingGroup(
    OpenAiEmbeddingProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('openAiApiKey') ApiKey? apiKey,
    OpenAiConnectionDetails? connectionDetails,
  ) => _connection(
    properties,
    environment,
    connectionDetails,
  ).groupConfigurer('openai-embedding', errorHandler, apiKey);

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor openAiEmbeddingApiKeys(
    OpenAiEmbeddingProperties properties,
    Environment environment,
  ) => OpenAiConnection.apiKeys(
    'spring.ai.openai.embedding.api-key',
    properties.apiKey,
    environment,
  );

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor openAiEmbeddingAddresses(
    OpenAiEmbeddingProperties properties,
    Environment environment,
    OpenAiConnectionDetails? connectionDetails,
  ) => _connection(properties, environment, connectionDetails).addresses();

  /// The embedding model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `OpenAiEmbeddingModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  OpenAiEmbeddingModel openAiEmbeddingModel(
    OpenAiEmbeddingApi api,
    OpenAiEmbeddingProperties properties,
    Environment environment,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    EmbeddingModelObservationConvention? observationConvention,
    OpenAiConnectionDetails? connectionDetails,
  ) => OpenAiEmbeddingModel(
    api,
    properties.toOptions(
      _connection(properties, environment, connectionDetails).deploymentName,
    ),
    metadataMode: properties.metadataMode,
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static OpenAiConnection _connection(
    OpenAiEmbeddingProperties properties,
    Environment environment,
    OpenAiConnectionDetails? details,
  ) => OpenAiConnection.resolve(
    environment,
    details: details,
    baseUrl: properties.baseUrl,
    apiKey: properties.apiKey,
    organizationId: properties.organizationId,
    projectId: properties.projectId,
    microsoftFoundry: properties.microsoftFoundry,
    gitHubModels: properties.gitHubModels,
    deploymentName: properties.microsoftDeploymentName,
    serviceVersion: properties.microsoftFoundryServiceVersion,
    model: properties.model,
  );
}
