/// Testing a bot without Telegram: `TelegramTester` replaces the Bot API
/// (the application's `BotApiTransport`), feeds the bot updates and
/// records its calls. Not exported by the starter's main library.
///
/// ```dart
/// import 'package:spring_boot_starter_telegram/testing.dart';
///
/// final telegram = TelegramTester();
/// final app = springBootTest(
///   springApplication,
///   overrides: [BeanOverride<BotApiTransport>(telegram)],
/// );
/// ```
library;

export 'src/mini_app/client/fake_telegram_web_app.dart';
export 'src/testing/telegram_tester.dart';
