import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_observation.dart';

/// Logs the prompts of the `ChatClient` calls, with
/// `spring.ai.chat.client.observations.log-prompt: true`: never in production.
/// A warning says so at the start.
///
/// Spring AI (Java): the `chatClientPromptContentObservationHandler` bean of
/// `ChatClientAutoConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.chat.client.observations.log-prompt',
  havingValue: 'true',
)
class ChatClientPromptLoggingConfiguration {
  static const _log = SpringLog('spring.ai.chat.client.observations');

  /// The handler; the application's own replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  ChatClientPromptContentObservationHandler
  chatClientPromptContentObservationHandler() {
    _log.warning(
      'You have enabled logging out the ChatClient prompt content with the '
      'risk of exposing sensitive or private information. Please, be careful!',
    );
    return const ChatClientPromptContentObservationHandler();
  }
}
