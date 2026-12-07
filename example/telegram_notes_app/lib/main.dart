// The notes Mini App of the Telegram starter's example: the notes of the
// user Telegram opened it for, added, ticked and deleted through the
// bot's server (/api/notes, the notes the bot keeps). Telegram's init
// data goes with each call, so nobody logs in; Telegram's theme, safe
// areas and buttons are the app's.
//
//   dart run build_runner build      # after changing beans
//   flutter build web --wasm          # served by the bot's server
//
// The bot (../../framework/starters/integrations/spring_boot_starter_telegram/example) serves build/web
// and opens it from /app, at spring.telegram.mini-app.url (README).
import 'package:flutter/widgets.dart';
import 'package:spring_boot_starter_flutter_material/spring_boot_starter_flutter_material.dart';
import 'package:telegram_notes_app/spring_gen/main.spring.dart';
import 'package:telegram_notes_app/src/notes/notes_api.dart';

@SpringBootApplication()
@ImportHttpServices(group: 'notes', types: [NotesApi])
void main() =>
    runApp(SpringApplicationWidget(application: () => springApplication));
