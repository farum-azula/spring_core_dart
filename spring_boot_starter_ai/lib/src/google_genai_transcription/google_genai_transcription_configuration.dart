import 'package:spring_boot_starter_ai/src/audio/transcription_model_observation.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_connection.dart';
import 'package:spring_boot_starter_ai/src/google_genai_transcription/google_genai_transcription_api.dart';
import 'package:spring_boot_starter_ai/src/google_genai_transcription/google_genai_transcription_model.dart';
import 'package:spring_boot_starter_ai/src/google_genai_transcription/google_genai_transcription_properties.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Google GenAI's transcription beans: the `GoogleGenAiTranscriptionApi`
/// client of the group `google-genai-transcription`, set from
/// `spring.ai.google.genai.transcription.*` (else
/// `spring.ai.google.genai.base-url` and `api-key`), and the
/// transcription model on it.
///
/// Spring AI (Java): `GoogleGenAiTranscriptionAutoConfiguration` and
/// `GoogleGenAiTranscriptionConnectionAutoConfiguration`.
@Configuration()
@ImportHttpServices(
  group: 'google-genai-transcription',
  types: [GoogleGenAiTranscriptionApi],
)
class GoogleGenAiTranscriptionConfiguration {
  /// The group's base URL and key, so
  /// `spring.http.serviceclient.google-genai-transcription.*` is never
  /// needed (and still changes them, after); its errors become Spring
  /// AI's exceptions by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer googleGenAiTranscriptionGroup(
    GoogleGenAiTranscriptionProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('googleGenAiApiKey') ApiKey? apiKey,
  ) => _connection(
    properties,
    environment,
  ).groupConfigurer('google-genai-transcription', errorHandler, apiKey);

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor googleGenAiTranscriptionApiKeys(
    GoogleGenAiTranscriptionProperties properties,
    Environment environment,
  ) => GeminiGenerateContentConnection.apiKeys(
    'spring.ai.google.genai.transcription.api-key',
    properties.apiKey,
    environment,
  );

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor googleGenAiTranscriptionAddresses(
    GoogleGenAiTranscriptionProperties properties,
    Environment environment,
  ) => _connection(properties, environment).addresses();

  /// The transcription model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `GoogleGenAiTranscriptionModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  GoogleGenAiTranscriptionModel googleGenAiTranscriptionModel(
    GoogleGenAiTranscriptionApi api,
    GoogleGenAiTranscriptionProperties properties,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    TranscriptionModelObservationConvention? observationConvention,
  ) => GoogleGenAiTranscriptionModel(
    api,
    properties.toOptions(),
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static GeminiGenerateContentConnection _connection(
    GoogleGenAiTranscriptionProperties properties,
    Environment environment,
  ) => GeminiGenerateContentConnection.resolve(
    environment,
    baseUrl: properties.baseUrl,
    apiKey: properties.apiKey,
  );
}
