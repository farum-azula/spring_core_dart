import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection_details.dart';
import 'package:spring_boot_starter_ai/src/openai_moderation/openai_moderation_api.dart';
import 'package:spring_boot_starter_ai/src/openai_moderation/openai_moderation_model.dart';
import 'package:spring_boot_starter_ai/src/openai_moderation/openai_moderation_properties.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's moderation beans: the `OpenAiModerationApi` client of the
/// group `openai-moderation`, set from `spring.ai.openai.moderation.*`
/// (else the chat model's `spring.ai.openai.*`), and the moderation model
/// on it.
///
/// Spring AI (Java): `OpenAiModerationAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'openai-moderation', types: [OpenAiModerationApi])
class OpenAiModerationConfiguration {
  /// The group's base URL, key, organization, project, headers and timeout, so
  /// `spring.http.serviceclient.openai-moderation.*` is never needed (and still
  /// changes them, after); its errors become Spring AI's exceptions by
  /// [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer openAiModerationGroup(
    OpenAiModerationProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('openAiApiKey') ApiKey? apiKey,
    OpenAiConnectionDetails? connectionDetails,
  ) => _connection(
    properties,
    environment,
    connectionDetails,
  ).groupConfigurer('openai-moderation', errorHandler, apiKey);

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor openAiModerationApiKeys(
    OpenAiModerationProperties properties,
    Environment environment,
  ) => OpenAiConnection.apiKeys(
    'spring.ai.openai.moderation.api-key',
    properties.apiKey,
    environment,
  );

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor openAiModerationAddresses(
    OpenAiModerationProperties properties,
    Environment environment,
    OpenAiConnectionDetails? connectionDetails,
  ) => _connection(properties, environment, connectionDetails).addresses();

  /// The moderation model, its calls retried by [retryTemplate]; the
  /// application's own `OpenAiModerationModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  OpenAiModerationModel openAiSdkModerationModel(
    OpenAiModerationApi api,
    OpenAiModerationProperties properties,
    Environment environment,
    RetryTemplate? retryTemplate,
    OpenAiConnectionDetails? connectionDetails,
  ) => OpenAiModerationModel(
    api,
    properties.toOptions(
      _connection(properties, environment, connectionDetails).deploymentName,
    ),
    retryTemplate: retryTemplate,
  );

  static OpenAiConnection _connection(
    OpenAiModerationProperties properties,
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
