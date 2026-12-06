import 'package:debug_tour/src/assistant/assistant.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';
import 'package:spring_boot_starter_flutter_navigation/spring_boot_starter_flutter_navigation.dart';

/// `/assistant`: the conversation's texts and cards, and a field to ask.
@ScreenRoute('/assistant', title: 'Assistant')
class AssistantPage extends SpringStatelessWidget<(Assistant,)> {
  /// The page.
  const AssistantPage({super.key});

  @override
  Widget build(BuildContext context) {
    final (assistant,) = beans;
    return Scaffold(
      appBar: AppBar(title: const Text('Assistant')),
      body: Column(
        children: [
          Expanded(child: A2uiConversationView(assistant.conversation)),
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(hintText: 'Ask about a note'),
              onSubmitted: assistant.conversation.send,
            ),
          ),
        ],
      ),
    );
  }
}
