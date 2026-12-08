import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/google_genai_embedding/google_genai_embedding_api.dart';
import 'package:spring_boot_starter_ai/src/google_genai_embedding/google_genai_embedding_properties.dart';
import 'package:spring_boot_starter_ai/src/google_genai_embedding/google_genai_text_embedding_model.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Google GenAI's embedding beans: the `GoogleGenAiEmbeddingApi` client of
/// the group `google-genai-embedding`, set from
/// `spring.ai.google.genai.embedding.*` (else the chat model's
/// `spring.ai.google.genai.base-url` and `api-key`), and the embedding
/// model on it.
///
/// Spring AI (Java): `GoogleGenAiTextEmbeddingAutoConfiguration`.
@Configuration()
@ImportHttpServices(
  group: 'google-genai-embedding',
  types: [GoogleGenAiEmbeddingApi],
)
class GoogleGenAiEmbeddingConfiguration {
  /// The group's base URL and key, so
  /// `spring.http.serviceclient.google-genai-embedding.*` is never needed
  /// (and still changes them, after); its errors become Spring AI's
  /// exceptions by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer googleGenAiEmbeddingGroup(
    GoogleGenAiEmbeddingProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('googleGenAiApiKey') ApiKey? apiKey,
  ) {
    final baseUrl = _baseUrl(properties, environment);
    final key =
        properties.apiKey ??
        environment.getProperty('spring.ai.google.genai.api-key');
    return RestClientHttpServiceGroupConfigurer.of(
      (groups) => groups.filterByName(['google-genai-embedding']).forEachClient(
        (group, builder) {
          (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
            builder,
          );
          builder.baseUrl(baseUrl);
          ApiKeys.applyTo(
            builder,
            apiKey,
            key,
            header: 'x-goog-api-key',
            prefix: '',
          );
        },
      ),
    );
  }

  /// The keys, its own and the chat model's it falls back on, warned
  /// about in a client application.
  @Bean()
  AiApiKeyContributor googleGenAiEmbeddingApiKeys(
    GoogleGenAiEmbeddingProperties properties,
    Environment environment,
  ) => AiApiKeyContributor.of([
    AiApiKey(
      'spring.ai.google.genai.embedding.api-key',
      properties.apiKey,
      consequence: _keyConsequence,
    ),
    AiApiKey(
      'spring.ai.google.genai.api-key',
      environment.getProperty('spring.ai.google.genai.api-key'),
      consequence: _keyConsequence,
    ),
  ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor googleGenAiEmbeddingAddresses(
    GoogleGenAiEmbeddingProperties properties,
    Environment environment,
  ) => AllowedAddressesContributor.of([_baseUrl(properties, environment)]);

  /// The embedding model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `GoogleGenAiTextEmbeddingModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  GoogleGenAiTextEmbeddingModel googleGenAiTextEmbedding(
    GoogleGenAiEmbeddingApi api,
    GoogleGenAiEmbeddingProperties properties,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    EmbeddingModelObservationConvention? observationConvention,
  ) => GoogleGenAiTextEmbeddingModel(
    api,
    properties.text.toOptions(),
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static String _baseUrl(
    GoogleGenAiEmbeddingProperties properties,
    Environment environment,
  ) =>
      properties.baseUrl ??
      environment.getProperty('spring.ai.google.genai.base-url') ??
      'https://generativelanguage.googleapis.com/v1beta';
}

const _keyConsequence =
    'whoever has the app can call the Gemini API on your Google Cloud '
    'project: every request is billed to the project or uses up its free '
    'quota, and the files and cached contents uploaded with the key can be '
    'read and deleted';
