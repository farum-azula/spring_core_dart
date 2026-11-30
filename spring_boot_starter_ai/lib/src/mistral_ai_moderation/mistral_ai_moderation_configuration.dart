import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_moderation/mistral_ai_moderation_api.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_moderation/mistral_ai_moderation_model.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_moderation/mistral_ai_moderation_properties.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Mistral AI's moderation beans: the `MistralAiModerationApi` client of
/// the group `mistral-ai-moderation`, set from
/// `spring.ai.mistralai.moderation.*` (else the chat model's
/// `spring.ai.mistralai.base-url` and `api-key`), and the moderation
/// model on it.
///
/// Spring AI (Java): `MistralAiModerationAutoConfiguration`.
@Configuration()
@ImportHttpServices(
  group: 'mistral-ai-moderation',
  types: [MistralAiModerationApi],
)
class MistralAiModerationConfiguration {
  /// The group's base URL and key, so
  /// `spring.http.serviceclient.mistral-ai-moderation.*` is never needed
  /// (and still changes them, after); its errors become Spring AI's
  /// exceptions by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer mistralAiModerationGroup(
    MistralAiModerationProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('mistralAiApiKey') ApiKey? apiKey,
  ) {
    final baseUrl = _baseUrl(properties, environment);
    final key =
        properties.apiKey ??
        environment.getProperty('spring.ai.mistralai.api-key');
    return RestClientHttpServiceGroupConfigurer.of(
      (groups) => groups.filterByName(['mistral-ai-moderation']).forEachClient(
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
  AiApiKeyContributor mistralAiModerationApiKeys(
    MistralAiModerationProperties properties,
    Environment environment,
  ) => AiApiKeyContributor.of([
    AiApiKey(
      'spring.ai.mistralai.moderation.api-key',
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
  AllowedAddressesContributor mistralAiModerationAddresses(
    MistralAiModerationProperties properties,
    Environment environment,
  ) => AllowedAddressesContributor.of([_baseUrl(properties, environment)]);

  /// The moderation model, its calls retried by [retryTemplate]; the
  /// application's own `MistralAiModerationModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  MistralAiModerationModel mistralAiModerationModel(
    MistralAiModerationApi api,
    MistralAiModerationProperties properties,
    RetryTemplate? retryTemplate,
  ) => MistralAiModerationModel(
    api,
    properties.toOptions(),
    retryTemplate: retryTemplate,
  );

  static String _baseUrl(
    MistralAiModerationProperties properties,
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
