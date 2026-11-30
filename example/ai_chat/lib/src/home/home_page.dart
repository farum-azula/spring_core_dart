import 'package:ai_chat/src/home/mode_body.dart';
import 'package:ai_chat/src/home/new_conversation_button.dart';
import 'package:ai_chat/src/home/settings_button.dart';
import 'package:ai_chat/src/settings/settings_drawer.dart';
import 'package:material_ui/material_ui.dart';

/// The app's one page: the conversation of the mode chosen, the buttons
/// for a new conversation and the settings, the settings in a side
/// sheet. It reads no bean itself, so a change of a setting rebuilds
/// only the widgets that show it.
class HomePage extends StatelessWidget {
  /// The page.
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('AI Chat'),
      actions: const [NewConversationButton(), SettingsButton()],
    ),
    endDrawer: const SettingsDrawer(),
    body: const ModeBody(),
  );
}
