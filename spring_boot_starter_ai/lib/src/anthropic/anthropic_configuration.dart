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
/// set from `spring.ai.anthropic.*` (the key not set, the environment
/// variable `ANTHROPIC_API_KEY`, else `ANTHROPIC_AUTH_TOKEN`, but only for
/// Anthropic's own `https://api.anthropic.com`; the address not set,
/// `ANTHROPIC_BASE_URL`, as Spring AI's `AnthropicSetup`), and the chat
/// model on it. Another base URL gets the key of `api-key` only (Spring
/// AI sends the variables' key to any).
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
        ApiKeys.applyTo(builder, apiKey, _apiKey(properties, environment));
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

  // The property's key, else the environment's for Anthropic's own host.
  static String? _apiKey(
    AnthropicProperties properties,
    Environment environment,
  ) =>
      properties.apiKey ??
      ApiKeys.fromEnvironment(
        environment,
        const ['ANTHROPIC_API_KEY', 'ANTHROPIC_AUTH_TOKEN'],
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

const _keyConsequence =
    "whoever has the app can call Anthropic's API on your account: every "
    "request is billed to you, up to the account's limits, and the files and "
    'message batches of its workspace can be read and deleted';
