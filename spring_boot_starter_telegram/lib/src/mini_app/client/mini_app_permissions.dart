import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

/// What a Mini App asks the user for: permission for the bot to write to
/// them, and their phone number.
///
/// ```dart
/// if (await permissions.requestWriteAccess()) {
///   await api.subscribe();
/// }
/// final contact = await permissions.requestContact();
/// if (contact.isShared) {
///   await api.savePhone(contact.response!); // verified by the server
/// }
/// ```
///
/// Both need Bot API 6.9; an older Telegram app fails the future with
/// [MiniAppUnsupportedError] ([isSupported]).
final class MiniAppPermissions {
  /// The requests of the app's bridge.
  MiniAppPermissions(this._app);

  final TelegramWebApp _app;

  /// Whether the user's Telegram app can ask (Bot API 6.9).
  bool get isSupported => _app.isVersionAtLeast(MiniAppVersions.contact);

  /// Asks the user to let the bot write to them; `true` when allowed.
  Future<bool> requestWriteAccess() => _app.requestWriteAccess();

  /// Asks the user for their phone number. The answer's
  /// [MiniAppContact.response] is Telegram's signed text for the server
  /// to verify; its parsed fields are untrusted.
  Future<MiniAppContact> requestContact() => _app.requestContact();
}
