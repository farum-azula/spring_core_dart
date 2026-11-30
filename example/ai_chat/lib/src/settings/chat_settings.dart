import 'package:ai_chat/src/settings/chat_mode.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// What the next request is sent with. The settings drawer changes these
/// values and every request reads them, so a change needs no restart.
/// They start from the chat model's defaults: spring.ai.ollama.chat.* in
/// lib/resources/application.yml.
///
/// A state bean: `@ChangeNotifierComponent` gives it a proxy that
/// notifies its listeners after every setter, with no ChangeNotifier
/// code here, so the drawer follows each change.
@ChangeNotifierComponent()
class ChatSettings {
  /// The settings of [chatModel]'s defaults.
  ChatSettings(ChatModel chatModel)
    : model = chatModel.defaultOptions.model ?? '',
      temperature = chatModel.defaultOptions.temperature ?? 0.7,
      topP = chatModel.defaultOptions.topP ?? 0.9,
      maxTokens = chatModel.defaultOptions.maxTokens ?? 2048;

  /// Plain chat or generative UI.
  ChatMode mode = ChatMode.chat;

  /// The model's name, such as `qwen3:1.7b`.
  String model;

  /// The system prompt, before the conversation.
  String systemPrompt =
      'You are a friendly assistant. Answer briefly and to the point.';

  /// How random the answer is: 0 the same answer every time.
  double temperature;

  /// Nucleus sampling: only the likeliest words whose chances add up to
  /// it.
  double topP;

  /// The longest answer, in tokens.
  int maxTokens;

  /// Whether a thinking model thinks before it answers (slower).
  bool think = false;

  /// Whether the plain chat shows the answer as it is written.
  bool streaming = true;

  /// The options of the next request: Ollama's own (`think`) beside the
  /// portable ones. A request's options are merged over the model's
  /// defaults, so what is set here wins.
  OllamaChatOptions get options => OllamaChatOptions(
    model: model.trim().isEmpty ? null : model.trim(),
    temperature: temperature,
    topP: topP,
    maxTokens: maxTokens,
    think: think ? OllamaThinkOption.enabled : OllamaThinkOption.disabled,
  );
}
