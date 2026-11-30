import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/chat/observation/chat_model_observation.dart';

/// Logs the prompts of the chat model calls, with
/// `spring.ai.chat.observations.log-prompt: true`: never in production. A
/// warning says so at the start.
///
/// Spring AI (Java): the `chatModelPromptContentObservationHandler` bean of
/// `ChatObservationAutoConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.chat.observations.log-prompt',
  havingValue: 'true',
)
class ChatPromptLoggingConfiguration {
  static const _log = SpringLog('spring.ai.chat.observations');

  /// The handler; the application's own replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  ChatModelPromptContentObservationHandler
  chatModelPromptContentObservationHandler() {
    _log.warning(
      'You have enabled logging out the prompt content with the risk of '
      'exposing sensitive or private information. Please, be careful!',
    );
    return const ChatModelPromptContentObservationHandler();
  }
}
