import 'package:spring_boot_starter_ai/src/audio/text_to_speech_model_observation.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_connection.dart';
import 'package:spring_boot_starter_ai/src/google_genai_tts/google_genai_tts_api.dart';
import 'package:spring_boot_starter_ai/src/google_genai_tts/google_genai_tts_model.dart';
import 'package:spring_boot_starter_ai/src/google_genai_tts/google_genai_tts_properties.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Google GenAI's speech beans: the `GoogleGenAiTextToSpeechApi` client of
/// the group `google-genai-tts`, set from `spring.ai.google.genai.tts.*`
/// (else `spring.ai.google.genai.base-url` and `api-key`), and the speech
/// model on it.
///
/// Spring AI (Java): `GoogleGenAiTextToSpeechAutoConfiguration` and
/// `GoogleGenAiTextToSpeechConnectionAutoConfiguration`.
@Configuration()
@ImportHttpServices(
  group: 'google-genai-tts',
  types: [GoogleGenAiTextToSpeechApi],
)
class GoogleGenAiTextToSpeechConfiguration {
  /// The group's base URL and key, so
  /// `spring.http.serviceclient.google-genai-tts.*` is never needed (and
  /// still changes them, after); its errors become Spring AI's exceptions
  /// by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer googleGenAiTextToSpeechGroup(
    GoogleGenAiTextToSpeechProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('googleGenAiApiKey') ApiKey? apiKey,
  ) => _connection(
    properties,
    environment,
  ).groupConfigurer('google-genai-tts', errorHandler, apiKey);

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor googleGenAiTextToSpeechApiKeys(
    GoogleGenAiTextToSpeechProperties properties,
    Environment environment,
  ) => GeminiGenerateContentConnection.apiKeys(
    'spring.ai.google.genai.tts.api-key',
    properties.apiKey,
    environment,
  );

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor googleGenAiTextToSpeechAddresses(
    GoogleGenAiTextToSpeechProperties properties,
    Environment environment,
  ) => _connection(properties, environment).addresses();

  /// The speech model, its calls retried by [retryTemplate] and observed
  /// in [observationRegistry]; the application's own
  /// `GoogleGenAiTextToSpeechModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  GoogleGenAiTextToSpeechModel googleGenAiTextToSpeechModel(
    GoogleGenAiTextToSpeechApi api,
    GoogleGenAiTextToSpeechProperties properties,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    TextToSpeechModelObservationConvention? observationConvention,
  ) => GoogleGenAiTextToSpeechModel(
    api,
    properties.toOptions(),
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static GeminiGenerateContentConnection _connection(
    GoogleGenAiTextToSpeechProperties properties,
    Environment environment,
  ) => GeminiGenerateContentConnection.resolve(
    environment,
    baseUrl: properties.baseUrl,
    apiKey: properties.apiKey,
  );
}
