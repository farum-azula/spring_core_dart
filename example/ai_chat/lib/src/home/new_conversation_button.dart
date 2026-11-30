import 'package:ai_chat/src/chat/chat_conversation.dart';
import 'package:ai_chat/src/generative_ui/generative_ui.dart';
import 'package:ai_chat/src/settings/chat_mode.dart';
import 'package:ai_chat/src/settings/chat_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The beans of [NewConversationButton].
typedef NewConversationButtonBeans = (
  ChatSettings,
  ChatConversation,
  GenerativeUi,
);

/// Starts a new conversation in the mode on screen; the model forgets the
/// old one.
class NewConversationButton
    extends SpringStatelessWidget<NewConversationButtonBeans> {
  /// The button.
  const NewConversationButton({super.key});

  @override
  Widget build(BuildContext context) {
    final (
      settings,
      chat,
      generativeUi,
    ) = beans;
    return IconButton(
      tooltip: 'New conversation',
      onPressed: switch (settings.mode) {
        ChatMode.chat => chat.clear,
        ChatMode.generativeUi => generativeUi.restart,
      },
      icon: const Icon(Icons.add_comment_outlined),
    );
  }
}
