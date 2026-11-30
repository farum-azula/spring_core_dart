import 'package:ai_chat/src/chat/chat_conversation.dart';
import 'package:ai_chat/src/messages/message_bubble.dart';
import 'package:ai_chat/src/messages/message_input.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The plain chat: the messages, the newest at the bottom, and the field
/// under them. It reads the conversation's state in `build`, so it
/// rebuilds as each piece of an answer arrives.
class ChatScreen extends SpringStatelessWidget<(ChatConversation,)> {
  /// The screen.
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final (conversation,) = beans;
    final messages = conversation.messages;
    return Column(
      children: [
        Expanded(
          child: messages.isEmpty
              ? const Center(child: Text('Ask anything.'))
              // Reversed, so the list keeps to the newest message.
              : ListView(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final message in messages.reversed)
                      MessageBubble(message.text, author: message.author),
                  ],
                ),
        ),
        MessageInput(
          enabled: !conversation.busy,
          onSend: conversation.send,
        ),
      ],
    );
  }
}
