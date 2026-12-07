import 'package:spring_boot_starter_ai/src/anthropic/anthropic_api.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_chat_model.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_properties.dart';
import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Anthropic's beans: the `AnthropicApi` client of the group `anthropic`,
/// set from `spring.ai.anthropic.*`, and the chat model on it.
///
/// The key goes in `x-api-key`, Anthropic's header for an API key: the
/// `anthropicApiKey` bean's, else `api-key`, else the environment variable
/// `ANTHROPIC_API_KEY`. Without a key, the variable `ANTHROPIC_AUTH_TOKEN`
/// (an OAuth access token) goes in `Authorization: Bearer`, with the
/// `anthropic-beta` OAuth needs (`oauth-2025-04-20`) added to every
/// request's. The variables are read only for Anthropic's own
/// `https://api.anthropic.com`: another base URL gets the key of `api-key`
/// or of the bean only (Spring AI sends the variables' key to any). The
/// address not set, `ANTHROPIC_BASE_URL`, as Spring AI's `AnthropicSetup`.
///
/// Spring AI (Java): `AnthropicChatAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'anthropic', types: [AnthropicApi])
class AnthropicConfiguration {
  /// The group's base URL, key, API version, `custom-headers` and
  /// `timeout` (a read timeout) from `spring.ai.anthropic.*`, so
  /// `spring.http.serviceclient.anthropic.*` is never needed (and still
  /// changes them, after); its errors become Spring AI's exceptions by
  /// [errorHandler].
  ///
  /// Spring AI (Java): `AnthropicSetup.buildClientOptions`.
  @Bean()
  RestClientHttpServiceGroupConfigurer anthropicGroup(
    AnthropicProperties properties,
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('anthropicApiKey') ApiKey? apiKey,
  ) => RestClientHttpServiceGroupConfigurer.of(
    (groups) => groups.filterByName(['anthropic']).forEachClient(
      (group, builder) {
        (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
          builder,
        );
        builder
          ..baseUrl(_baseUrl(properties, environment))
          ..defaultHeader('anthropic-version', anthropicApiVersionInUse);
        final key = _apiKey(properties, environment);
        final token = apiKey == null && key == null
            ? _authToken(properties, environment)
            : null;
        if (token != null) {
          builder
            ..defaultHeader('authorization', 'Bearer $token')
            ..requestInterceptor(_oauthBeta);
        } else {
          ApiKeys.applyTo(
            builder,
            apiKey,
            key,
            header: 'x-api-key',
            prefix: '',
          );
        }
        for (final MapEntry(:key, :value) in properties.customHeaders.entries) {
          builder.defaultHeader(key, value);
        }
        builder.readTimeout(properties.timeout);
      },
    ),
  );

  /// The key, warned about in a client application.
  @Bean()
  AiApiKeyContributor anthropicApiKeys(AnthropicProperties properties) =>
      AiApiKeyContributor.of([
        AiApiKey(
          'spring.ai.anthropic.api-key',
          properties.apiKey,
          consequence: _keyConsequence,
        ),
      ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor anthropicAddresses(
    AnthropicProperties properties,
    Environment environment,
  ) => AllowedAddressesContributor.of([_baseUrl(properties, environment)]);

  // The property's address when set, else ANTHROPIC_BASE_URL's, else the
  // default.
  static String _baseUrl(
    AnthropicProperties properties,
    Environment environment,
  ) =>
      environment.getProperty('spring.ai.anthropic.base-url') ??
      environment.getProperty('ANTHROPIC_BASE_URL') ??
      properties.baseUrl;

  // The property's key, else ANTHROPIC_API_KEY for Anthropic's own host.
  static String? _apiKey(
    AnthropicProperties properties,
    Environment environment,
  ) => switch (properties.apiKey) {
    final key? when key.trim().isNotEmpty => key,
    _ => _fromEnvironment('ANTHROPIC_API_KEY', properties, environment),
  };

  // ANTHROPIC_AUTH_TOKEN, an OAuth access token, for Anthropic's own host.
  static String? _authToken(
    AnthropicProperties properties,
    Environment environment,
  ) => _fromEnvironment('ANTHROPIC_AUTH_TOKEN', properties, environment);

  static String? _fromEnvironment(
    String variable,
    AnthropicProperties properties,
    Environment environment,
  ) => ApiKeys.fromEnvironment(
    environment,
    [variable],
    baseUrl: _baseUrl(properties, environment),
    hosts: const ['api.anthropic.com'],
  );

  /// The chat model, its default options those of
  /// `spring.ai.anthropic.chat.*`, its calls retried by [retryTemplate]
  /// and observed in [observationRegistry]; the application's own
  /// `AnthropicChatModel` bean replaces it.
  ///
  /// Spring AI (Java): `AnthropicChatAutoConfiguration.anthropicChatModel`.
  @Bean()
  @ConditionalOnMissingBean()
  AnthropicChatModel anthropicChatModel(
    AnthropicApi api,
    AnthropicProperties properties,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  ) => AnthropicChatModel(
    api,
    properties.chat.toOptions(),
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );
}

// The `anthropic-beta` an OAuth access token needs, added to the request's
// own (Agent Skills set theirs on the request).
final _oauthBeta = StreamingClientHttpRequestInterceptor.of((
  request,
  body,
  execution,
) {
  const oauth = 'oauth-2025-04-20';
  final betas = [
    for (final value in request.headers.getAll('anthropic-beta'))
      for (final beta in value.split(','))
        if (beta.trim().isNotEmpty) beta.trim(),
  ];
  if (!betas.contains(oauth)) {
    request.headers.set('anthropic-beta', [...betas, oauth].join(','));
  }
  return execution.execute(request, body);
});

const _keyConsequence =
    "whoever has the app can call Anthropic's API on your account: every "
    "request is billed to you, up to the account's limits, and the files and "
    'message batches of its workspace can be read and deleted';
