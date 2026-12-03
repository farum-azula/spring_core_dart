import 'dart:async';

import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_events.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

/// How a Mini App starts: it takes the whole height, a vertical swipe
/// stays inside it (Telegram would otherwise collapse or close the app,
/// and a Flutter page is always at its top), and it tells Telegram it is
/// ready once its first frame is drawn.
///
/// ```dart
/// final start = MiniAppStart(TelegramWebApp.current())..start();
/// // ... after Flutter's first frame:
/// start.firstFrame();
/// ```
///
/// The calls, in this order:
///
/// - [start]: `expand()` (unless `expand: false`),
///   `disableVerticalSwipes()` (Bot API 7.7, unless
///   `verticalSwipes: true`), then `enableClosingConfirmation()` when
///   asked (Bot API 6.2);
/// - [firstFrame]: `expand()` and `disableVerticalSwipes()` again, then
///   `ready()`;
/// - on `activated` and `fullscreenChanged`, where a Telegram app may
///   have reset them: `expand()` and `disableVerticalSwipes()` again.
///
/// An older Telegram app is not asked what it does not have.
final class MiniAppStart {
  /// The start of the app's bridge.
  MiniAppStart(this._app);

  final TelegramWebApp _app;

  bool _expand = true;
  bool _verticalSwipes = false;
  bool _ready = false;
  StreamSubscription<MiniAppEvent>? _resets;

  /// Applies the start policy and keeps it applied after `activated` and
  /// `fullscreenChanged`: [expand] the app, keep vertical swipes inside it
  /// unless [verticalSwipes], ask before closing when
  /// [closingConfirmation]. Calling it again changes the policy.
  void start({
    bool expand = true,
    bool verticalSwipes = false,
    bool closingConfirmation = false,
  }) {
    _expand = expand;
    _verticalSwipes = verticalSwipes;
    _apply();
    if (closingConfirmation &&
        _app.isVersionAtLeast(MiniAppVersions.closingConfirmation)) {
      _app.enableClosingConfirmation();
    }
    _resets ??= _app.events
        .where(
          (event) =>
              event.name == MiniAppEvents.activated ||
              event.name == MiniAppEvents.fullscreenChanged,
        )
        .listen((_) => _apply());
  }

  /// After the first frame: applies the policy again and tells Telegram
  /// the app is ready (it hides its placeholder). Only the first call
  /// does anything.
  void firstFrame() {
    if (_ready) {
      return;
    }
    _ready = true;
    _apply();
    _app.ready();
  }

  /// Stops applying the policy on `activated` and `fullscreenChanged`.
  Future<void> stop() async {
    await _resets?.cancel();
    _resets = null;
  }

  void _apply() {
    if (_expand) {
      _app.expand();
    }
    if (!_verticalSwipes &&
        _app.isVersionAtLeast(MiniAppVersions.verticalSwipes)) {
      _app.disableVerticalSwipes();
    }
  }
}
