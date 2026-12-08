import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

/// Leaving the app for a link, an invoice, a share or the bot: what a
/// Mini App opens outside itself.
///
/// ```dart
/// links.openLink('https://example.org/terms');
/// links.openTelegramLink('https://t.me/example_channel');
/// final status = await links.openInvoice(invoiceUrl);
/// if (status == MiniAppInvoiceStatus.paid) showThanks();
/// ```
///
/// Telegram's limits are checked before the call (an [ArgumentError]).
/// A Telegram app too old for a method that answers fails its future with
/// [MiniAppUnsupportedError]; one too old for a command does nothing.
final class MiniAppLinks {
  /// The links of the app's bridge.
  MiniAppLinks(this._app);

  final TelegramWebApp _app;

  /// Opens the `http(s)` [url] in the user's browser (as Instant View when
  /// [tryInstantView] and possible); the app stays open.
  void openLink(String url, {bool tryInstantView = false}) {
    MiniAppLimits.checkLink(url);
    _app.openLink(url, tryInstantView: tryInstantView);
  }

  /// Opens the `https://t.me/` [url] inside Telegram.
  void openTelegramLink(String url) {
    MiniAppLimits.checkTelegramLink(url);
    _app.openTelegramLink(url);
  }

  /// Opens the invoice of [url] (`createInvoiceLink`) and completes with
  /// how it closed (Bot API 6.1). The bot learns of the payment from its
  /// `successful_payment` update.
  Future<MiniAppInvoiceStatus> openInvoice(String url) {
    MiniAppLimits.checkInvoiceUrl(url);
    return _app.openInvoice(url);
  }

  /// Lets the user share the prepared message [preparedMessageId] (the
  /// bot's `savePreparedInlineMessage`); `true` when sent (Bot API 8.0).
  Future<bool> shareMessage(String preparedMessageId) =>
      _app.shareMessage(preparedMessageId);

  /// Puts `@bot` and [query] (up to 256 characters) in the input field of
  /// a chat the user picks among [chooseChatTypes] (Bot API 6.6; the bot
  /// needs inline mode).
  void switchInlineQuery(
    String query, {
    List<MiniAppChatType> chooseChatTypes = const [],
  }) {
    MiniAppLimits.checkInlineQuery(query);
    _app.switchInlineQuery(query, chooseChatTypes: chooseChatTypes);
  }

  /// Sends [data] (1 to 4096 bytes in UTF-8) to the bot as a
  /// `web_app_data` message and closes the app; only for an app opened by
  /// a keyboard button.
  void sendData(String data) {
    MiniAppLimits.checkSendData(data);
    _app.sendData(data);
  }
}
