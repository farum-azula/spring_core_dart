import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

/// Telegram's native popups as futures: an alert, a confirmation, a
/// popup with up to three buttons.
///
/// ```dart
/// if (await popups.confirm('Delete the note?')) {
///   await notes.delete(id);
/// }
/// final choice = await popups.popup(
///   const MiniAppPopupParams(
///     message: 'Keep the draft?',
///     buttons: [
///       MiniAppPopupButton('keep', 'Keep'),
///       MiniAppPopupButton.destructive('discard', 'Discard'),
///     ],
///   ),
/// );
/// ```
///
/// Telegram's limits are checked before the call (an [ArgumentError]):
/// a title up to 64 characters, a message of 1 to 256, 1 to 3 buttons.
/// Popups open one after another. A Telegram app older than Bot API 6.2
/// fails the future with [MiniAppUnsupportedError] ([isSupported]).
final class MiniAppPopups {
  /// The popups of the app's bridge.
  MiniAppPopups(this._app);

  final TelegramWebApp _app;

  /// Whether the user's Telegram app shows popups (Bot API 6.2).
  bool get isSupported => _app.isVersionAtLeast(MiniAppVersions.popup);

  /// Shows [message] with a "Close" button; completes when it closes.
  Future<void> alert(String message) {
    MiniAppLimits.checkPopupMessage(message);
    return _app.showAlert(message);
  }

  /// Shows [message] with "OK" and "Cancel"; `true` for "OK".
  Future<bool> confirm(String message) {
    MiniAppLimits.checkPopupMessage(message);
    return _app.showConfirm(message);
  }

  /// Shows the popup of [params]; the id of the pressed button, `null`
  /// when it closed without one.
  Future<String?> popup(MiniAppPopupParams params) {
    MiniAppLimits.checkPopup(params);
    return _app.showPopup(params);
  }
}
