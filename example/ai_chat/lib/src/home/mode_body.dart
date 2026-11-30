import 'package:ai_chat/src/chat/chat_screen.dart';
import 'package:ai_chat/src/generative_ui/generative_ui_screen.dart';
import 'package:ai_chat/src/settings/chat_mode.dart';
import 'package:ai_chat/src/settings/chat_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The screen of the mode chosen in the settings. Each mode keeps its own
/// conversation while the other one is shown.
class ModeBody extends SpringStatelessWidget<(ChatSettings,)> {
  /// The body.
  const ModeBody({super.key});

  @override
  Widget build(BuildContext context) {
    final (settings,) = beans;
    return switch (settings.mode) {
      ChatMode.chat => const ChatScreen(),
      ChatMode.generativeUi => const GenerativeUiScreen(),
    };
  }
}
