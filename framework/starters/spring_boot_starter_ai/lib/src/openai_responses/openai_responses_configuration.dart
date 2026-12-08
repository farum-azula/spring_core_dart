import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_api.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection_details.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_responses_chat_model.dart';
import 'package:spring_boot_starter_ai/src/openai_responses/openai_responses_properties.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's chat model on the Responses API: the chat model when
/// `spring.ai.openai.chat.api` is `responses`, set from
/// `spring.ai.openai.responses.*`.
///
/// Spring AI (Java): `OpenAiResponsesChatAutoConfiguration`.
@Configuration()
@ConditionalOnProperty('spring.ai.openai.chat.api', havingValue: 'responses')
class OpenAiResponsesConfiguration {
  /// The chat model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `OpenAiResponsesChatModel` bean replaces it. A Microsoft Foundry
  /// deployment of the connection is its model; GitHub Models, which has
  /// no Responses API, is a [StateError].
  @Bean()
  @ConditionalOnMissingBean()
  OpenAiResponsesChatModel openAiResponsesChatModel(
    OpenAiApi api,
    OpenAiResponsesProperties properties,
    Environment environment,
    ObjectMapper mapper,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
    OpenAiConnectionDetails? connectionDetails,
  ) {
    final connection = OpenAiConnection.ofModel(
      environment,
      'spring.ai.openai.responses',
      details: connectionDetails,
      deploymentInPath: false,
    );
    if (connection.provider == OpenAiModelProvider.gitHubModels) {
      throw StateError(
        'GitHub Models does not support the OpenAI Responses API',
      );
    }
    return OpenAiResponsesChatModel(
      api,
      properties.toOptions(
        environment.getProperty('spring.ai.openai.model'),
        connection.deploymentName,
      ),
      mapper,
      retryTemplate: retryTemplate,
      observationRegistry: observationRegistry,
      observationConvention: observationConvention,
    );
  }
}
