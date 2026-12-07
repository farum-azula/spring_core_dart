import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_api.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_chat_model.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_properties.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Google GenAI's beans: the `GoogleGenAiApi` client of the group
/// `google-genai`, set from `spring.ai.google.genai.*`, and the chat model
/// on it.
///
/// Spring AI (Java): `GoogleGenAiChatAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'google-genai', types: [GoogleGenAiApi])
class GoogleGenAiConfiguration {
  /// The group's base URL and key from `spring.ai.google.genai.*`, so
  /// `spring.http.serviceclient.google-genai.*` is never needed (and still
  /// changes them, after); its errors become Spring AI's exceptions by
  /// [errorHandler].
  ///
  /// No `Api-Revision` header: Google removed the Interactions API's legacy
  /// schema on 8 June 2026 and ignores the header since, and a browser's
  /// preflight that names it is refused (`403`), where `content-type` and
  /// `x-goog-api-key` alone are allowed.
  @Bean()
  RestClientHttpServiceGroupConfigurer googleGenAiGroup(
    GoogleGenAiProperties properties,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('googleGenAiApiKey') ApiKey? apiKey,
  ) => RestClientHttpServiceGroupConfigurer.of(
    (groups) => groups.filterByName(['google-genai']).forEachClient(
      (group, builder) {
        (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
          builder,
        );
        builder.baseUrl(properties.baseUrl);
        ApiKeys.applyTo(
          builder,
          apiKey,
          properties.apiKey,
          header: 'x-goog-api-key',
          prefix: '',
        );
      },
    ),
  );

  /// The key, warned about in a client application.
  @Bean()
  AiApiKeyContributor googleGenAiApiKeys(GoogleGenAiProperties properties) =>
      AiApiKeyContributor.of([
        AiApiKey(
          'spring.ai.google.genai.api-key',
          properties.apiKey,
          consequence: _keyConsequence,
        ),
      ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor googleGenAiAddresses(
    GoogleGenAiProperties properties,
  ) => AllowedAddressesContributor.of([properties.baseUrl]);

  /// The chat model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `GoogleGenAiChatModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  GoogleGenAiChatModel googleGenAiChatModel(
    GoogleGenAiApi api,
    GoogleGenAiProperties properties,
    ObjectMapper mapper,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  ) => GoogleGenAiChatModel(
    api,
    properties.chat.toOptions(),
    mapper,
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );
}

const _keyConsequence =
    'whoever has the app can call the Gemini API on your Google Cloud '
    'project: every request is billed to the project or uses up its free '
    'quota, and the files and cached contents uploaded with the key can be '
    'read and deleted';
