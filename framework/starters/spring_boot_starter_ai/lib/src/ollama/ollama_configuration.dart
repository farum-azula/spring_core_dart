import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_api.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_chat_model.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_properties.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Ollama's beans: the `OllamaApi` client of the group `ollama`, set from
/// `spring.ai.ollama.*`, and the chat model on it.
///
/// Spring AI (Java): `OllamaApiAutoConfiguration` and
/// `OllamaChatAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'ollama', types: [OllamaApi])
class OllamaConfiguration {
  /// The group's base URL and key from `spring.ai.ollama.*`, so
  /// `spring.http.serviceclient.ollama.*` is never needed (and still
  /// changes them, after); its errors become Spring AI's exceptions by
  /// [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer ollamaGroup(
    OllamaProperties properties,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('ollamaApiKey') ApiKey? apiKey,
  ) => RestClientHttpServiceGroupConfigurer.of(
    (groups) => groups.filterByName(['ollama']).forEachClient(
      (group, builder) {
        (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
          builder,
        );
        builder.baseUrl(properties.baseUrl);
        ApiKeys.applyTo(builder, apiKey, properties.apiKey);
      },
    ),
  );

  /// The key, warned about in a client application.
  @Bean()
  AiApiKeyContributor ollamaApiKeys(OllamaProperties properties) =>
      AiApiKeyContributor.of([
        AiApiKey(
          'spring.ai.ollama.api-key',
          properties.apiKey,
          consequence: _keyConsequence,
        ),
      ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor ollamaAddresses(OllamaProperties properties) =>
      AllowedAddressesContributor.of([properties.baseUrl]);

  /// The chat model, which pulls its model at startup as
  /// `spring.ai.ollama.init.*` says (by default it pulls nothing), its
  /// calls retried by [retryTemplate] and observed in
  /// [observationRegistry]; the application's own
  /// `OllamaChatModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  OllamaChatModel ollamaChatModel(
    OllamaApi api,
    OllamaProperties properties,
    ObjectMapper mapper,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  ) => OllamaChatModel(
    api,
    properties.chat.toOptions(),
    mapper,
    modelManagementOptions: properties.init.toOptions(properties.init.chat),
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );
}

const _keyConsequence =
    "whoever has the app can run models on your Ollama account (Ollama's "
    'cloud) or on the server the key guards, using up its plan or its '
    'hardware';
