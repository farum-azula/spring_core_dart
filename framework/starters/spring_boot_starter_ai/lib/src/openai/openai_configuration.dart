import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_api.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection_details.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_properties.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's beans: the `OpenAiApi` client of the group `openai`, set from
/// the chat model's connection (`spring.ai.openai.chat.*`, or
/// `spring.ai.openai.responses.*` for the Responses API, each setting not
/// set being `spring.ai.openai.*`'s; the base URL and the key of the
/// application's `OpenAiConnectionDetails` bean before those). The chat
/// model on it is
/// `OpenAiCompletionsConfiguration`'s or `OpenAiResponsesConfiguration`'s,
/// as `spring.ai.openai.chat.api` chooses.
///
/// Spring AI (Java): `OpenAiChatAutoConfiguration` and
/// `OpenAiResponsesChatAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'openai', types: [OpenAiApi])
class OpenAiConfiguration {
  /// The group's base URL, key, organization, project, headers and
  /// timeout, so `spring.http.serviceclient.openai.*` is never needed
  /// (and still changes them, after); its errors become Spring AI's
  /// exceptions by [errorHandler]. [apiKey], the application's
  /// `openAiApiKey` bean, replaces the key of the properties.
  @Bean()
  RestClientHttpServiceGroupConfigurer openAiGroup(
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('openAiApiKey') ApiKey? apiKey,
    OpenAiConnectionDetails? connectionDetails,
  ) => _connection(
    environment,
    connectionDetails,
  ).groupConfigurer('openai', errorHandler, apiKey);

  /// The keys, the chat model's own and the shared one, warned about in a
  /// client application.
  @Bean()
  AiApiKeyContributor openAiApiKeys(Environment environment) {
    final prefix = _modelPrefix(environment);
    return OpenAiConnection.apiKeys(
      '$prefix.api-key',
      environment.getProperty('$prefix.api-key'),
      environment,
    );
  }

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor openAiAddresses(
    Environment environment,
    OpenAiConnectionDetails? connectionDetails,
  ) => _connection(environment, connectionDetails).addresses();

  // The chat model's connection; the Responses API's path holds no
  // Microsoft Foundry deployment.
  static OpenAiConnection _connection(
    Environment environment,
    OpenAiConnectionDetails? details,
  ) {
    final prefix = _modelPrefix(environment);
    return OpenAiConnection.ofModel(
      environment,
      prefix,
      details: details,
      deploymentInPath: prefix != _responsesPrefix,
    );
  }

  // The prefix of the chat model's settings: the Responses API's or Chat
  // Completions'.
  static String _modelPrefix(Environment environment) =>
      OpenAiChatApi.responses.matches(
        environment.getProperty('spring.ai.openai.chat.api'),
      )
      ? _responsesPrefix
      : 'spring.ai.openai.chat';

  static const _responsesPrefix = 'spring.ai.openai.responses';
}
