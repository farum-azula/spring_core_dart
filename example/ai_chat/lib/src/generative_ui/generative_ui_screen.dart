import 'package:ai_chat/src/generative_ui/generative_ui.dart';
import 'package:ai_chat/src/generative_ui/prompt_suggestions.dart';
import 'package:ai_chat/src/messages/message_author.dart';
import 'package:ai_chat/src/messages/message_bubble.dart';
import 'package:ai_chat/src/messages/message_input.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The generative UI mode: the starter's `A2uiConversationView` shows the
/// texts (as this app's bubbles) and the surfaces the model made, which
/// the catalog draws with the app's widgets.
class GenerativeUiScreen extends SpringStatelessWidget<(GenerativeUi,)> {
  /// The screen.
  const GenerativeUiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final (generativeUi,) = beans;
    final conversation = generativeUi.conversation;
    // A2uiConversation is a ChangeNotifier of its own: the view follows it
    // by itself, the empty state and the field through these builders.
    return Column(
      children: [
        Expanded(
          child: ListenableBuilder(
            listenable: conversation,
            builder: (context, view) => conversation.entries.isEmpty
                ? PromptSuggestions(onSend: conversation.send)
                : view!,
            child: A2uiConversationView(
              conversation,
              padding: const EdgeInsets.all(16),
              textBuilder: (context, entry) =>
                  MessageBubble(entry.text, author: _authorOf(entry)),
            ),
          ),
        ),
        ListenableBuilder(
          listenable: conversation,
          builder: (context, _) => MessageInput(
            enabled: !conversation.busy,
            onSend: conversation.send,
          ),
        ),
      ],
    );
  }

  static MessageAuthor _authorOf(A2uiEntry entry) => switch (entry.kind) {
    A2uiEntryKind.user => MessageAuthor.user,
    A2uiEntryKind.model => MessageAuthor.model,
    _ => MessageAuthor.app,
  };
}
