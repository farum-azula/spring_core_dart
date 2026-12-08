import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_api.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_chat_model.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_connection_details.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_properties.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's chat model on Chat Completions, which OpenAI and every
/// compatible server (Groq, vLLM, LM Studio) have: the chat model unless
/// `spring.ai.openai.chat.api` is `responses`, set from
/// `spring.ai.openai.chat.*`.
///
/// Spring AI (Java): `OpenAiChatAutoConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.openai.chat.api',
  havingValue: 'chat-completions',
  matchIfMissing: true,
)
class OpenAiCompletionsConfiguration {
  /// The chat model, its calls retried by [retryTemplate] and
  /// observed in [observationRegistry]; the application's own
  /// `OpenAiChatModel` bean replaces it. A Microsoft Foundry deployment of
  /// the connection is its model.
  @Bean()
  @ConditionalOnMissingBean()
  OpenAiChatModel openAiChatModel(
    OpenAiApi api,
    OpenAiProperties properties,
    Environment environment,
    ObjectMapper mapper,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ChatModelObservationConvention? observationConvention,
    OpenAiConnectionDetails? connectionDetails,
  ) => OpenAiChatModel(
    api,
    properties.chat.toOptions(
      properties.model,
      OpenAiConnection.ofModel(
        environment,
        'spring.ai.openai.chat',
        details: connectionDetails,
      ).deploymentName,
    ),
    mapper,
    retryTemplate: retryTemplate,
    observationRegistry: observationRegistry,
    observationConvention: observationConvention,
  );
}
