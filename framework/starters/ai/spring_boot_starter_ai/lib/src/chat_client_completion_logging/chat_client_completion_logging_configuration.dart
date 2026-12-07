import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_observation.dart';

/// Logs the answers of the `ChatClient` calls, with
/// `spring.ai.chat.client.observations.log-completion: true`: never in
/// production. A warning says so at the start.
///
/// Spring AI (Java): the `chatClientCompletionObservationHandler` bean of
/// `ChatClientAutoConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.chat.client.observations.log-completion',
  havingValue: 'true',
)
class ChatClientCompletionLoggingConfiguration {
  static const _log = SpringLog('spring.ai.chat.client.observations');

  /// The handler; the application's own replaces it.
  @Bean()
  @ConditionalOnMissingBean()
  ChatClientCompletionObservationHandler
  chatClientCompletionObservationHandler() {
    _log.warning(
      'You have enabled logging out the ChatClient completion content with '
      'the risk of exposing sensitive or private information. Please, be '
      'careful!',
    );
    return const ChatClientCompletionObservationHandler();
  }
}
