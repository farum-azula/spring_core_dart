import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';

/// A chat whose client remembers, through the session service.
@Service()
@Profile(['sessions'])
class Assistant {
  Assistant(ChatClientBuilder builder, SessionService sessions)
    : chat = builder
          .defaultSystem(
            'You are a friendly assistant. Answer in one sentence.',
          )
          .defaultAdvisors([SessionMemoryAdvisor(sessions)])
          .build();

  final ChatClient chat;

  /// [text] in the conversation [sessionId].
  Future<String?> say(String sessionId, String text) => chat
      .prompt(text)
      .advisors(
        [],
        params: {SessionMemoryAdvisor.sessionIdContextKey: sessionId},
      )
      .call()
      .content();
}
