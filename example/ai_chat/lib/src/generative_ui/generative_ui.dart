import 'package:ai_chat/src/generative_ui/generative_ui_instructions.dart';
import 'package:ai_chat/src/generative_ui/reservations.dart';
import 'package:ai_chat/src/generative_ui/settings_advisor.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The generative UI mode: an `A2uiConversation` in which the model
/// answers with the app's components (the `a2uiCatalog` bean, of every
/// `A2uiComponent` bean). The conversation keeps its own history, reads
/// the reply as it streams, and sends an action the app does not handle
/// back to the model as the next turn.
///
/// Its client is programmatic: built here in code on the `ChatModel`
/// bean, with the [SettingsAdvisor] that puts the settings into each
/// request the conversation makes.
///
/// A state bean: its proxy notifies after `restart` (not after `close`),
/// so the screen shows the new conversation.
@ChangeNotifierComponent(exclude: ['close'])
class GenerativeUi {
  /// The mode on [chatModel] and the app's [_catalog].
  GenerativeUi(
    ChatModel chatModel,
    this._catalog,
    this._reservations,
    SettingsAdvisor settings,
  ) : _chat = ChatClient.builder(chatModel).defaultAdvisors([settings]).build(),
      _capabilities = _capabilitiesOf(chatModel);

  final ChatClient _chat;
  final A2uiCatalog _catalog;
  final Reservations _reservations;
  final ModelCapabilities? _capabilities;
  late A2uiConversation _conversation = _newConversation();

  /// The conversation on screen.
  A2uiConversation get conversation => _conversation;

  /// Drops the conversation, its surfaces and the reservations, and
  /// starts a new one.
  void restart() {
    _conversation.dispose();
    _reservations.clear();
    _conversation = _newConversation();
  }

  /// Ends the conversation when the application closes.
  @PreDestroy()
  void close() => _conversation.dispose();

  A2uiConversation _newConversation() => A2uiConversation(
    _chat,
    _catalog,
    instructions: generativeUiInstructions,
    // Only the app's own components, none of A2UI's basic catalog: a
    // small model picks better among a few.
    components: {
      for (final component in _catalog.components) _catalog.nameOf(component),
    },
    capabilities: _capabilities,
  );

  // The context window of spring.ai.ollama.chat.num-ctx: under 32k tokens
  // the conversation uses A2UI's compact Express format.
  static ModelCapabilities? _capabilitiesOf(ChatModel model) =>
      switch (model.defaultOptions) {
        OllamaChatOptions(:final numCtx?) => ModelCapabilities(
          contextWindow: numCtx,
        ),
        _ => null,
      };
}
