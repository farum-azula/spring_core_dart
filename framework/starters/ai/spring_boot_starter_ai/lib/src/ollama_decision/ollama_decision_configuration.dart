import 'package:spring_boot_starter_ai/src/autoconfigure/api_key_startup.dart';
import 'package:spring_boot_starter_ai/src/decision/decision_model_observation.dart';
import 'package:spring_boot_starter_ai/src/model/api_key.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_model_manager.dart';
import 'package:spring_boot_starter_ai/src/ollama_decision/ollama_decision_api.dart';
import 'package:spring_boot_starter_ai/src/ollama_decision/ollama_decision_model.dart';
import 'package:spring_boot_starter_ai/src/ollama_decision/ollama_decision_properties.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_response_error_handler.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Ollama's decision beans: the `OllamaDecisionApi` client of the group
/// `ollama-decision`, set from `spring.ai.ollama.base-url` and `api-key`
/// (the chat model's), and the decision model on it.
///
/// Spring AI (Java): `OllamaDecisionAutoConfiguration` (whose
/// `SystemOneClient` gets a placeholder key; here none is sent unless
/// `spring.ai.ollama.api-key` is set).
@Configuration()
@ImportHttpServices(group: 'ollama-decision', types: [OllamaDecisionApi])
class OllamaDecisionConfiguration {
  /// The group's base URL and key, so
  /// `spring.http.serviceclient.ollama-decision.*` is never needed (and
  /// still changes them, after); its errors become Spring AI's
  /// exceptions by [errorHandler].
  @Bean()
  RestClientHttpServiceGroupConfigurer ollamaDecisionGroup(
    Environment environment,
    AiResponseErrorHandler? errorHandler,
    @Qualifier('ollamaApiKey') ApiKey? apiKey,
  ) {
    final baseUrl = _baseUrl(environment);
    final key = environment.getProperty('spring.ai.ollama.api-key');
    return RestClientHttpServiceGroupConfigurer.of(
      (groups) => groups.filterByName(['ollama-decision']).forEachClient(
        (group, builder) {
          (errorHandler ?? RetryUtils.defaultResponseErrorHandler).applyTo(
            builder,
          );
          builder.baseUrl(baseUrl);
          ApiKeys.applyTo(builder, apiKey, key);
        },
      ),
    );
  }

  /// The key, warned about in a client application.
  @Bean()
  AiApiKeyContributor ollamaDecisionApiKeys(Environment environment) =>
      AiApiKeyContributor.of([
        AiApiKey(
          'spring.ai.ollama.api-key',
          environment.getProperty('spring.ai.ollama.api-key'),
          consequence: _keyConsequence,
        ),
      ]);

  /// The base URL's host, which the transport denies unless allowed.
  @Bean()
  AllowedAddressesContributor ollamaDecisionAddresses(
    Environment environment,
  ) => AllowedAddressesContributor.of([_baseUrl(environment)]);

  /// The decision model, which pulls its model at startup as
  /// `spring.ai.ollama.init.*` says (by default it pulls nothing), its
  /// calls retried by [retryTemplate] and observed in
  /// [observationRegistry]; the application's own
  /// `OllamaDecisionModel` bean replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  OllamaDecisionModel ollamaDecisionModel(
    OllamaDecisionApi api,
    OllamaDecisionProperties properties,
    ObjectMapper mapper,
    Environment environment,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    DecisionModelObservationConvention? observationConvention,
  ) => OllamaDecisionModel(
    api,
    properties.toOptions(),
    mapper,
    modelManagementOptions: _modelManagement(environment),
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );

  static String _baseUrl(Environment environment) =>
      environment.getProperty('spring.ai.ollama.base-url') ??
      'http://localhost:11434';

  // `spring.ai.ollama.init.*`, which the chat model's properties hold: the
  // shared settings and those of `.decision`.
  static ModelManagementOptions _modelManagement(Environment environment) {
    if (environment is! ConfigurableEnvironment) {
      return const ModelManagementOptions();
    }
    const init = 'spring.ai.ollama.init';
    final binder = Binder.get(environment);
    final include = binder
        .bind('$init.decision.include', const ClassType<bool>())
        .orElse(true);
    return ModelManagementOptions(
      pullModelStrategy: include
          ? binder
                .bind(
                  '$init.pull-model-strategy',
                  const EnumType<PullModelStrategy>(PullModelStrategy.values),
                )
                .orElse(PullModelStrategy.never)
          : PullModelStrategy.never,
      additionalModels: binder
          .bind(
            '$init.decision.additional-models',
            const ListType<String>(ClassType<String>()),
          )
          .orElse(const []),
      timeout: binder
          .bind('$init.timeout', const ClassType<Duration>())
          .orElse(const Duration(minutes: 5)),
      maxRetries: binder
          .bind('$init.max-retries', const ClassType<int>())
          .orElse(0),
    );
  }
}

const _keyConsequence =
    "whoever has the app can run models on your Ollama account (Ollama's "
    'cloud) or on the server the key guards, using up its plan or its '
    'hardware';
