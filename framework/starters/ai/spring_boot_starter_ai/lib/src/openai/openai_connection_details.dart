/// Where the OpenAI API is and the key it is called with, given by the
/// application: a bean of it is read before `spring.ai.openai.base-url`
/// and `spring.ai.openai.api-key`, for every OpenAI model of the starter
/// (chat, the Responses API, embedding, image, transcription, speech,
/// moderation, decision). A model's own `base-url` or `api-key` (such as
/// `spring.ai.openai.chat.base-url`) still wins.
///
/// A [baseUrl] of `null` leaves the address to the environment
/// (`AZURE_OPENAI_BASE_URL`, `OPENAI_BASE_URL`), else OpenAI's API; an
/// [apiKey] of `null` leaves the key to the environment (`OPENAI_API_KEY`,
/// `MICROSOFT_FOUNDRY_API_KEY` or `GITHUB_TOKEN`, by the provider, sent
/// only to the provider's own host), and a blank one sends none. An
/// `openAiApiKey` bean (`ApiKey`, asked for on each request) still
/// replaces the key.
///
/// ```dart
/// // Programmatic: a connection the application looks up.
/// @Configuration()
/// class GatewayConfiguration {
///   @Bean()
///   OpenAiConnectionDetails openAiConnectionDetails(Environment env) =>
///       OpenAiConnectionDetails.of(
///         baseUrl: env.getProperty('gateway.openai.url'),
///         apiKey: env.getProperty('gateway.openai.key'),
///       );
/// }
/// ```
///
/// ```yaml
/// # Declarative: without the bean, the properties.
/// spring.ai.openai:
///   base-url: https://gateway.example/openai/v1
///   api-key: ${OPENAI_API_KEY}
/// ```
///
/// Spring AI (Java): `OpenAiConnectionDetails` (2.1.0; its default bean,
/// backed by the properties, has no counterpart here: without a bean of
/// the application, the properties are read).
abstract interface class OpenAiConnectionDetails {
  /// The connection details of [baseUrl] and [apiKey].
  const factory OpenAiConnectionDetails.of({String? baseUrl, String? apiKey}) =
      _OpenAiConnectionDetails;

  /// Where the API is, with its version (such as
  /// `https://api.openai.com/v1`), or `null` for the environment's.
  String? get baseUrl;

  /// The key, or `null` for the environment's; blank sends none.
  String? get apiKey;
}

final class _OpenAiConnectionDetails implements OpenAiConnectionDetails {
  const _OpenAiConnectionDetails({this.baseUrl, this.apiKey});

  @override
  final String? baseUrl;

  @override
  final String? apiKey;

  @override
  String toString() =>
      'OpenAiConnectionDetails(baseUrl: $baseUrl, apiKey: '
      '${apiKey == null ? null : '***'})';
}
