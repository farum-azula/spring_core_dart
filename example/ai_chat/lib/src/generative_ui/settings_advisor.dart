import 'package:ai_chat/src/settings/chat_settings.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// Puts the settings into every request of the client it advises: the
/// system prompt before the request's own system text, the options
/// under the request's own.
///
/// The generative UI's `A2uiConversation` builds its requests itself, so
/// the settings reach them through this advisor; the plain chat passes
/// them to each request instead (`ChatService`).
@Component()
class SettingsAdvisor extends BaseAdvisor {
  /// The advisor of [_settings].
  SettingsAdvisor(this._settings);

  final ChatSettings _settings;

  @override
  int get order => 0;

  @override
  ChatClientRequest before(ChatClientRequest request, AdvisorChain chain) {
    final prompt = request.prompt.augmentSystemMessage(
      (system) =>
          system.copyWith(text: '${_settings.systemPrompt}\n\n${system.text}'),
    );
    return request.copyWith(
      prompt: prompt.copyWith(
        options: _settings.options.mergedWith(prompt.options),
      ),
    );
  }

  @override
  ChatClientResponse after(ChatClientResponse response, AdvisorChain chain) =>
      response;
}
