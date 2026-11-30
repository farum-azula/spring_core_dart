import 'package:ai_chat/src/settings/chat_settings.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The plain chat's calls to the model.
///
/// Its client is declarative: the `ChatClientBuilder` bean comes set up
/// from spring.ai.* (the provider, the model and its defaults) and the
/// app's customizers. The service adds the session's memory once
/// (`SessionMemoryAdvisor`: the earlier turns go into each prompt, each
/// turn into the session); every request adds the settings as its own
/// options, so a change applies to the next message.
@Service()
class ChatService {
  /// The service of a client from [builder], remembering in [sessions].
  ChatService(ChatClientBuilder builder, SessionService sessions)
    : _chat = builder.defaultAdvisors([SessionMemoryAdvisor(sessions)]).build();

  final ChatClient _chat;

  /// The answer to [text] in the session [sessionId], piece by piece as
  /// the model writes it.
  Stream<String> stream(
    String text, {
    required String sessionId,
    required ChatSettings settings,
  }) => _request(text, sessionId, settings).stream().content();

  /// The answer to [text] in the session [sessionId], whole.
  Future<String?> call(
    String text, {
    required String sessionId,
    required ChatSettings settings,
  }) => _request(text, sessionId, settings).call().content();

  ChatClientRequestSpec _request(
    String text,
    String sessionId,
    ChatSettings settings,
  ) => _chat
      .prompt()
      .system(settings.systemPrompt)
      .user(text)
      .options(settings.options)
      .advisors([], params: SessionAdvisors.session(sessionId));
}
