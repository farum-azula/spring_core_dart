import 'package:ai_chat/src/settings/chat_mode.dart';
import 'package:ai_chat/src/settings/chat_settings.dart';
import 'package:ai_chat/src/settings/slider_setting.dart';
import 'package:ai_chat/src/settings/text_setting.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The settings, in a side sheet. Each control writes the
/// [ChatSettings] bean, and the next request reads it: no restart.
class SettingsDrawer extends SpringStatelessWidget<(ChatSettings,)> {
  /// The sheet.
  const SettingsDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final (settings,) = beans;
    return Drawer(
      width: 380,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Settings', style: Theme.of(context).textTheme.titleLarge),
          const Text('They apply to the next message.'),
          const SizedBox(height: 16),
          SegmentedButton<ChatMode>(
            segments: const [
              ButtonSegment(
                value: ChatMode.chat,
                label: Text('Chat'),
                icon: Icon(Icons.chat_bubble_outline),
              ),
              ButtonSegment(
                value: ChatMode.generativeUi,
                label: Text('Generative UI'),
                icon: Icon(Icons.dashboard_customize_outlined),
              ),
            ],
            selected: {settings.mode},
            onSelectionChanged: (modes) => settings.mode = modes.single,
          ),
          const SizedBox(height: 20),
          TextSetting(
            label: 'Model',
            initial: settings.model,
            onChanged: (model) => settings.model = model,
          ),
          const SizedBox(height: 16),
          TextSetting(
            label: 'System prompt',
            initial: settings.systemPrompt,
            maxLines: 5,
            onChanged: (prompt) => settings.systemPrompt = prompt,
          ),
          const SizedBox(height: 16),
          SliderSetting(
            label: 'Temperature',
            value: settings.temperature,
            min: 0,
            max: 2,
            divisions: 40,
            onChanged: (temperature) => settings.temperature = temperature,
          ),
          SliderSetting(
            label: 'Top-p',
            value: settings.topP,
            min: 0,
            max: 1,
            divisions: 20,
            onChanged: (topP) => settings.topP = topP,
          ),
          SliderSetting(
            label: 'Max tokens',
            value: settings.maxTokens.toDouble(),
            min: 64,
            max: 4096,
            divisions: 63,
            fractionDigits: 0,
            onChanged: (tokens) => settings.maxTokens = tokens.round(),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Think first'),
            subtitle: const Text('A thinking model reasons before it answers'),
            value: settings.think,
            onChanged: (think) => settings.think = think,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Stream the answer'),
            subtitle: const Text('Chat: show the text as it is written'),
            value: settings.streaming,
            onChanged: (streaming) => settings.streaming = streaming,
          ),
        ],
      ),
    );
  }
}
