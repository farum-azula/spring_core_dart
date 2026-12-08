import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_api.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_chat_model.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_properties.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// DeepSeek's beans: the `DeepSeekApi` client of the group `deepseek`, set
/// from `spring.ai.deepseek.*`, and the chat model on it.
///
/// Spring AI (Java): `DeepSeekChatAutoConfiguration`.
@Configuration()
@ImportHttpServices(group: 'deepseek', types: [DeepSeekApi])
class DeepSeekConfiguration {
  /// The group's base URL and key from `spring.ai.deepseek.chat.*`, else
  /// `spring.ai.deepseek.*`, so `spring.http.serviceclient.deepseek.*` is
  /// never needed (and still changes them, after); its errors become
  /// Spring AI's exceptions by [errorHandler]. Paths other than DeepSeek's
  /// (`chat.completions-path`, `chat.beta-prefix-path`) are put in each
  /// request's address; with DeepSeek's, nothing is.
  @Bean()
  RestClientHttpServiceGroupConfigurer deepSeekGroup(
    DeepSeekProperties properties,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('deepSeekApiKey') ApiKey? apiKey,
  ) => RestClientHttpServiceGroupConfigurer.of(
    (groups) => groups.filterByName(['deepseek']).forEachClient(
      (group, builder) {
        (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
          builder,
        );
        builder.baseUrl(_baseUrl(properties));
        if (_paths(properties) case final paths?) {
          builder.requestInterceptor(paths);
        }
        ApiKeys.applyTo(
          builder,
          apiKey,
          properties.chat.apiKey ?? properties.apiKey,
        );
      },
    ),
  );

  /// The keys, the shared one and the chat model's own, warned about in
  /// a client application.
  @Bean()
  AiApiKeyContributor deepSeekApiKeys(DeepSeekProperties properties) =>
      AiApiKeyContributor.of([
        AiApiKey(
          'spring.ai.deepseek.api-key',
          properties.apiKey,
          consequence: _keyConsequence,
        ),
        AiApiKey(
          'spring.ai.deepseek.chat.api-key',
          properties.chat.apiKey,
          consequence: _keyConsequence,
        ),
      ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor deepSeekAddresses(
    DeepSeekProperties properties,
  ) => AllowedAddressesContributor.of([_baseUrl(properties)]);

  /// The chat model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `DeepSeekChatModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  DeepSeekChatModel deepSeekChatModel(
    DeepSeekApi api,
    DeepSeekProperties properties,
    ObjectMapper mapper,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
  ) => DeepSeekChatModel(
    api,
    properties.chat.toOptions(),
    mapper,
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static String _baseUrl(DeepSeekProperties properties) =>
      properties.chat.baseUrl ?? properties.baseUrl;

  // What sends the API's two paths to those of the properties, when they
  // are not DeepSeek's: the base URL's path, then the beta prefix of a
  // prefix completion, then the completions path.
  static StreamingClientHttpRequestInterceptor? _paths(
    DeepSeekProperties properties,
  ) {
    final chat = properties.chat;
    if (chat.completionsPath == DeepSeekChatProperties.defaultCompletionsPath &&
        chat.betaPrefixPath == DeepSeekChatProperties.defaultBetaPrefixPath) {
      return null;
    }
    final base = Uri.parse(_baseUrl(properties)).path.replaceFirst(
      RegExp(r'/+$'),
      '',
    );
    const completions = DeepSeekChatProperties.defaultCompletionsPath;
    const beta = DeepSeekChatProperties.defaultBetaPrefixPath;
    final paths = {
      '$base$completions': '$base${chat.completionsPath}',
      '$base$beta$completions':
          '$base${chat.betaPrefixPath}${chat.completionsPath}',
    };
    return StreamingClientHttpRequestInterceptor.of((
      request,
      body,
      execution,
    ) {
      final path = paths[request.url.path];
      if (path == null) {
        return execution.execute(request, body);
      }
      return execution.execute(
        HttpRequest(
          method: request.method,
          url: request.url.replace(path: path),
          headers: request.headers,
          body: request.body,
          streamingBody: request.streamingBody,
          timeout: request.timeout,
          readTimeout: request.readTimeout,
          connectTimeout: request.connectTimeout,
          followRedirects: request.followRedirects,
          sensitiveHeaders: request.sensitiveHeaders,
          abort: request.abort,
          attributes: request.attributes,
        ),
        body,
      );
    });
  }
}

const _keyConsequence =
    "whoever has the app can call DeepSeek's API on your account: every "
    'request is paid from its balance';
