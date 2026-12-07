import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/image/image_model_observation.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection_details.dart';
import 'package:spring_boot_starter_ai/src/openai_image/openai_image_api.dart';
import 'package:spring_boot_starter_ai/src/openai_image/openai_image_model.dart';
import 'package:spring_boot_starter_ai/src/openai_image/openai_image_properties.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's image beans: the `OpenAiImageApi` client of the group
/// `openai-image`, set from `spring.ai.openai.image.*` (else the chat
/// model's `spring.ai.openai.*`), and the image model on it.
///
/// Spring AI (Java): `OpenAiImageAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'openai-image', types: [OpenAiImageApi])
class OpenAiImageConfiguration {
  /// The group's base URL, key, organization, project, headers and timeout, so
  /// `spring.http.serviceclient.openai-image.*` is never needed (and still
  /// changes them, after); its errors become Spring AI's exceptions by
  /// [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer openAiImageGroup(
    OpenAiImageProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('openAiApiKey') ApiKey? apiKey,
    OpenAiConnectionDetails? connectionDetails,
  ) => _connection(
    properties,
    environment,
    connectionDetails,
  ).groupConfigurer('openai-image', errorHandler, apiKey);

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor openAiImageApiKeys(
    OpenAiImageProperties properties,
    Environment environment,
  ) => OpenAiConnection.apiKeys(
    'spring.ai.openai.image.api-key',
    properties.apiKey,
    environment,
  );

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor openAiImageAddresses(
    OpenAiImageProperties properties,
    Environment environment,
    OpenAiConnectionDetails? connectionDetails,
  ) => _connection(properties, environment, connectionDetails).addresses();

  /// The image model, its calls retried by [retryTemplate] and observed
  /// in [observationRegistry]; the application's own `OpenAiImageModel`
  /// bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  OpenAiImageModel openAiImageModel(
    OpenAiImageApi api,
    OpenAiImageProperties properties,
    Environment environment,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ImageModelObservationConvention? observationConvention,
    OpenAiConnectionDetails? connectionDetails,
  ) => OpenAiImageModel(
    api,
    properties.toOptions(
      _connection(properties, environment, connectionDetails).deploymentName,
    ),
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static OpenAiConnection _connection(
    OpenAiImageProperties properties,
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
