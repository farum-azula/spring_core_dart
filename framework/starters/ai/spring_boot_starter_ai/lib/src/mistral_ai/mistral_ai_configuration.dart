import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_api.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_chat_model.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_properties.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Mistral AI's beans: the `MistralAiApi` client of the group
/// `mistral-ai`, set from `spring.ai.mistralai.*`, and the chat model on
/// it.
///
/// Spring AI (Java): `MistralAiChatAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'mistral-ai', types: [MistralAiApi])
class MistralAiConfiguration {
  /// The group's base URL and key from `spring.ai.mistralai.chat.*`, else
  /// `spring.ai.mistralai.*`, so `spring.http.serviceclient.mistral-ai.*`
  /// is never needed (and still changes them, after); its errors become
  /// Spring AI's exceptions by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer mistralAiGroup(
    MistralAiProperties properties,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('mistralAiApiKey') ApiKey? apiKey,
  ) => RestClientHttpServiceGroupConfigurer.of(
    (groups) => groups.filterByName(['mistral-ai']).forEachClient(
      (group, builder) {
        (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
          builder,
        );
        builder.baseUrl(_baseUrl(properties));
        ApiKeys.applyTo(
          builder,
          apiKey,
          properties.chat.apiKey ?? properties.apiKey,
        );
      },
    ),
  );

  /// The keys, the shared one and the chat model's own, warned about in
  /// a client application.
  @Bean()
  AiApiKeyContributor mistralAiApiKeys(MistralAiProperties properties) =>
      AiApiKeyContributor.of([
        AiApiKey(
          'spring.ai.mistralai.api-key',
          properties.apiKey,
          consequence: _keyConsequence,
        ),
        AiApiKey(
          'spring.ai.mistralai.chat.api-key',
          properties.chat.apiKey,
          consequence: _keyConsequence,
        ),
      ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor mistralAiAddresses(
    MistralAiProperties properties,
  ) => AllowedAddressesContributor.of([_baseUrl(properties)]);

  /// The chat model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `MistralAiChatModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  MistralAiChatModel mistralAiChatModel(
    MistralAiApi api,
    MistralAiProperties properties,
    ObjectMapper mapper,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  ) => MistralAiChatModel(
    api,
    properties.chat.toOptions(),
    mapper,
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static String _baseUrl(MistralAiProperties properties) =>
      properties.chat.baseUrl ?? properties.baseUrl;
}

const _keyConsequence =
    "whoever has the app can call Mistral AI's API on your workspace: every "
    'request is billed to you, and its files, batches, fine-tuning jobs and '
    'agents can be read and deleted';
