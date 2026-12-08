import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

/// Haptic feedback of the user's device, through Telegram.
///
/// ```dart
/// haptics.impact(MiniAppImpactStyle.light);   // a tap on a card
/// haptics.notify(MiniAppNotificationType.success);
/// haptics.selection();                          // a picker moved
/// ```
///
/// A Telegram app older than Bot API 6.1 does nothing ([isSupported]).
final class MiniAppHaptics {
  /// The haptic feedback of the app's bridge.
  MiniAppHaptics(this._app);

  final TelegramWebApp _app;

  /// Whether the user's Telegram app gives haptic feedback (Bot API 6.1).
  bool get isSupported => _app.isVersionAtLeast(MiniAppVersions.hapticFeedback);

  /// An impact of [style] (medium by default).
  void impact([MiniAppImpactStyle style = MiniAppImpactStyle.medium]) =>
      _app.hapticFeedback.impactOccurred(style);

  /// A notification of [type]: a task succeeded, failed or warns.
  void notify(MiniAppNotificationType type) =>
      _app.hapticFeedback.notificationOccurred(type);

  /// A change of selection.
  void selection() => _app.hapticFeedback.selectionChanged();
}
