import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_connection.dart';
import 'package:spring_boot_starter_ai/src/google_genai_image/google_genai_image_api.dart';
import 'package:spring_boot_starter_ai/src/google_genai_image/google_genai_image_model.dart';
import 'package:spring_boot_starter_ai/src/google_genai_image/google_genai_image_properties.dart';
import 'package:spring_boot_starter_ai/src/image/image_model_observation.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Google GenAI's image beans: the `GoogleGenAiImageApi` client of the
/// group `google-genai-image`, set from `spring.ai.google.genai.image.*`
/// (else `spring.ai.google.genai.base-url` and `api-key`), and the image
/// model on it.
///
/// Spring AI (Java): `GoogleGenAiImageAutoConfiguration` and
/// `GoogleGenAiImageConnectionAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'google-genai-image', types: [GoogleGenAiImageApi])
class GoogleGenAiImageConfiguration {
  /// The group's base URL and key, so
  /// `spring.http.serviceclient.google-genai-image.*` is never needed (and
  /// still changes them, after); its errors become Spring AI's exceptions
  /// by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer googleGenAiImageGroup(
    GoogleGenAiImageProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('googleGenAiApiKey') ApiKey? apiKey,
  ) => _connection(
    properties,
    environment,
  ).groupConfigurer('google-genai-image', errorHandler, apiKey);

  /// The keys, its own and the shared one it falls back on, warned about
  /// in a client application.
  @Bean()
  AiApiKeyContributor googleGenAiImageApiKeys(
    GoogleGenAiImageProperties properties,
    Environment environment,
  ) => GeminiGenerateContentConnection.apiKeys(
    'spring.ai.google.genai.image.api-key',
    properties.apiKey,
    environment,
  );

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor googleGenAiImageAddresses(
    GoogleGenAiImageProperties properties,
    Environment environment,
  ) => _connection(properties, environment).addresses();

  /// The image model, its calls retried by [retryTemplate] and observed
  /// in [observationRegistry]; the application's own
  /// `GoogleGenAiImageModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  GoogleGenAiImageModel googleGenAiImageModel(
    GoogleGenAiImageApi api,
    GoogleGenAiImageProperties properties,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ImageModelObservationConvention? observationConvention,
  ) => GoogleGenAiImageModel(
    api,
    properties.toOptions(),
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static GeminiGenerateContentConnection _connection(
    GoogleGenAiImageProperties properties,
    Environment environment,
  ) => GeminiGenerateContentConnection.resolve(
    environment,
    baseUrl: properties.baseUrl,
    apiKey: properties.apiKey,
  );
}
