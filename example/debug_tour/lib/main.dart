// Debug Tour: a small notes app with every Flutter-side starter at once
// (Material, navigation, signals, data on SQLite, AI with generative UI,
// logging), built with every debug tool in it: the panel and all its tabs,
// the console with every segment and pane, the frame meter
// (lib/resources/application.yml). Its test opens each of them and fails
// on any Flutter error: `flutter test`. It has no platform folders; for
// `flutter run`, add them first (`flutter create --platforms=macos .`).
//
// - the notes: an entity, a repository and a migration
//   (lib/src/notes/, lib/resources/db/migration/), followed state of a
//   service (lib/src/notes/notes.dart);
// - the assistant: a chat model of the app's own that needs no network,
//   a component the model may answer with (lib/src/assistant/);
// - two screens with their own addresses (lib/src/pages/).
import 'package:debug_tour/spring_gen/main.spring.dart';
import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter_navigation/spring_boot_starter_flutter_navigation.dart';

// No home: the screens of the navigation make the app.
@SpringBootApplication()
void main() =>
    runApp(SpringApplicationWidget(application: () => springApplication));
