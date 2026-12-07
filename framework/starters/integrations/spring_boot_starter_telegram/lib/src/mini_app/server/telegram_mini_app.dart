import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';

/// The Mini App as the bot shows it (APP-7): its address
/// (`spring.telegram.mini-app.url`) with a path, and the buttons that open
/// it. A button without the address set throws a [StateError] naming the
/// property.
///
/// ```dart
/// @CommandMapping('/app')
/// SendMessage app(Chat chat) => SendMessage(
///   chatId: chat.id,
///   text: 'Your notes',
///   replyMarkup: InlineKeyboardMarkup(inlineKeyboard: [
///     [miniApp.inlineButton('Open', path: '/notes')],
///   ]),
/// );
/// ```
final class TelegramMiniApp {
  /// The Mini App at [url], `null` when not set.
  const TelegramMiniApp(this.url);

  /// The public address of the front; `null` when not set.
  final String? url;

  /// The address of [path] (`/notes`, `?tab=done`) in the Mini App.
  Uri address([String path = '']) {
    final base =
        url ??
        (throw StateError(
          'A Mini App button needs spring.telegram.mini-app.url: the '
          'public address of the Mini App',
        ));
    final trimmed = base.endsWith('/') && path.startsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    return Uri.parse('$trimmed$path');
  }

  /// An inline button opening [path] of the Mini App; its init data
  /// carries a `query_id` for `answerWebAppQuery`.
  InlineKeyboardButton inlineButton(String text, {String path = ''}) =>
      InlineKeyboardButton(text: text, webApp: _webApp(path));

  /// A reply keyboard's button opening [path]: the app's `sendData` comes
  /// back as the message's `WebAppData`.
  KeyboardButton keyboardButton(String text, {String path = ''}) =>
      KeyboardButton(text: text, webApp: _webApp(path));

  /// The menu button opening [path].
  MenuButtonWebApp menuButton(String text, {String path = ''}) =>
      MenuButtonWebApp(text: text, webApp: _webApp(path));

  WebAppInfo _webApp(String path) => WebAppInfo(url: '${address(path)}');
}
