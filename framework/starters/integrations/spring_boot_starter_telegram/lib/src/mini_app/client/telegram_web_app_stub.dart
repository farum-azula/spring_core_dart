import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

/// Outside a browser (the Dart VM) there is no `Telegram.WebApp`.
TelegramWebApp currentTelegramWebApp() => throw UnsupportedError(
  'Telegram.WebApp exists only in a browser (a Flutter web build); '
  'use FakeTelegramWebApp in tests',
);

/// `false`: there is no page.
bool isTelegramWebAppAvailable() => false;
