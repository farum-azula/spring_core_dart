import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Where one of Google GenAI's models on `generateContent` (image, speech,
/// transcription) calls and with which key: its own `base-url` and
/// `api-key`, else `spring.ai.google.genai.base-url` and `api-key`, else
/// the Gemini API's `https://generativelanguage.googleapis.com/v1beta`,
/// as the embedding model's. The key is sent as `x-goog-api-key`; the
/// application's `googleGenAiApiKey` bean wins over it.
///
/// Each model's module is an HTTP service group of its own, set from this
/// connection. Only the Gemini API with an API key: Vertex AI (Spring
/// AI's `project-id`, `location`, `credentials-uri` and `vertex-ai`) is
/// not possible yet.
///
/// Spring AI (Java): the `GoogleGenAi*ConnectionDetails` of the image,
/// speech and transcription models (Google's SDK `Client` of the Gemini
/// Developer API, which calls `v1beta`).
final class GeminiGenerateContentConnection {
  /// The connection to [baseUrl] with [apiKey].
  const GeminiGenerateContentConnection({
    this.baseUrl = defaultBaseUrl,
    this.apiKey,
  });

  /// The connection of a model's own [baseUrl] and [apiKey], each one not
  /// set taken from `spring.ai.google.genai.*` of [environment].
  factory GeminiGenerateContentConnection.resolve(
    Environment environment, {
    String? baseUrl,
    String? apiKey,
  }) => GeminiGenerateContentConnection(
    baseUrl:
        baseUrl ??
        environment.getProperty('spring.ai.google.genai.base-url') ??
        defaultBaseUrl,
    apiKey: apiKey ?? environment.getProperty('spring.ai.google.genai.api-key'),
  );

  /// The Gemini API with its version, Google's SDK's for the Gemini
  /// Developer API.
  static const defaultBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta';

  /// What whoever has a client application with the key can do.
  static const keyConsequence =
      'whoever has the app can call the Gemini API on your Google Cloud '
      'project: every request is billed to the project or uses up its free '
      'quota, and the files and cached contents uploaded with the key can '
      'be read and deleted';

  /// Where the API is, with its version.
  final String baseUrl;

  /// The key, or `null` for none.
  final String? apiKey;

  /// The configurer of the HTTP service [group]: its base URL and key,
  /// its errors made Spring AI's exceptions by [errorHandler]; [key], the
  /// application's `googleGenAiApiKey` bean, wins over the property's.
  RestClientHttpServiceGroupConfigurer groupConfigurer(
    String group,
    AiResponseErrorHandler? errorHandler,
    ApiKey? key,
  ) => RestClientHttpServiceGroupConfigurer.of(
    (groups) => groups.filterByName([group]).forEachClient((_, builder) {
      (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
        builder,
      );
      builder.baseUrl(baseUrl);
      ApiKeys.applyTo(
        builder,
        key,
        apiKey,
        header: 'x-goog-api-key',
        prefix: '',
      );
    }),
  );

  /// The keys of a model, its own ([property] set to [ownKey]) and
  /// `spring.ai.google.genai.api-key` it falls back on, warned about in a
  /// client application.
  static AiApiKeyContributor apiKeys(
    String property,
    String? ownKey,
    Environment environment,
  ) => AiApiKeyContributor.of([
    AiApiKey(property, ownKey, consequence: keyConsequence),
    AiApiKey(
      'spring.ai.google.genai.api-key',
      environment.getProperty('spring.ai.google.genai.api-key'),
      consequence: keyConsequence,
    ),
  ]);

  /// The base URL's host, which the transport denies unless allowed.
  AllowedAddressesContributor addresses() =>
      AllowedAddressesContributor.of([baseUrl]);
}
