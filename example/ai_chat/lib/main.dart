// AI Chat: a chat with a local model on Ollama, set up at run
// time, and a generative UI mode in which the model answers with the
// app's own components (A2UI). Start Ollama with qwen3:1.7b pulled, then
// `flutter run -d macos`; the README walks through the files.
//
// The app widget (a MaterialApp) and its theme come from spring.flutter.*
// in lib/resources/application.yml, the model from spring.ai.*.
import 'package:ai_chat/spring_gen/main.spring.dart';
import 'package:ai_chat/src/home/home_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

@SpringBootApplication()
void main() => runApp(
  SpringApplicationWidget(
    application: () => springApplication,
    home: const HomePage(),
  ),
);
