import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

/// An event of `Telegram.WebApp`: its [name] (one of [MiniAppEvents]) and
/// the [payload] Telegram gave it (empty for an event without one).
///
/// ```dart
/// app.events.listen((event) {
///   if (event.name == MiniAppEvents.invoiceClosed) {
///     print(event.payload['status']);
///   }
/// });
/// ```
final class MiniAppEvent {
  /// The event [name] with [payload].
  const MiniAppEvent(this.name, [this.payload = const {}]);

  /// The event's name, as `onEvent` takes it.
  final String name;

  /// What Telegram passed with it, as plain values (maps, lists, texts,
  /// numbers and booleans).
  final Map<String, Object?> payload;

  @override
  String toString() => 'MiniAppEvent($name, $payload)';
}

/// The names of the events of `Telegram.WebApp`, with their payloads.
///
/// ```dart
/// app.on(MiniAppEvents.qrTextReceived).listen((event) {
///   final text = event.payload['data'] as String?;
/// });
/// ```
abstract final class MiniAppEvents {
  /// The app became visible again (Bot API 8.0).
  static const String activated = 'activated';

  /// The app was minimized or hidden (Bot API 8.0).
  static const String deactivated = 'deactivated';

  /// The theme changed; `themeParams` holds the new one.
  static const String themeChanged = 'themeChanged';

  /// The visible area changed; `isStateStable` is `false` while it moves.
  static const String viewportChanged = 'viewportChanged';

  /// The device's safe area changed (Bot API 8.0).
  static const String safeAreaChanged = 'safeAreaChanged';

  /// The safe area of Telegram's controls changed (Bot API 8.0).
  static const String contentSafeAreaChanged = 'contentSafeAreaChanged';

  /// The main button was pressed.
  static const String mainButtonClicked = 'mainButtonClicked';

  /// The secondary button was pressed (Bot API 7.10).
  static const String secondaryButtonClicked = 'secondaryButtonClicked';

  /// The back button was pressed (Bot API 6.1).
  static const String backButtonClicked = 'backButtonClicked';

  /// The settings item of the app's menu was pressed (Bot API 6.1).
  static const String settingsButtonClicked = 'settingsButtonClicked';

  /// An invoice closed: `url`, `status` (`paid`, `cancelled`, `failed`,
  /// `pending`).
  static const String invoiceClosed = 'invoiceClosed';

  /// A popup closed: `button_id`, `null` when none was pressed.
  static const String popupClosed = 'popupClosed';

  /// The QR scanner read a code: `data`.
  static const String qrTextReceived = 'qrTextReceived';

  /// The QR scanner closed (Bot API 7.7).
  static const String scanQrPopupClosed = 'scanQrPopupClosed';

  /// The clipboard was read: `data`, `null` when it could not be.
  static const String clipboardTextReceived = 'clipboardTextReceived';

  /// The user answered `requestWriteAccess`: `status` (`allowed` or
  /// `cancelled`).
  static const String writeAccessRequested = 'writeAccessRequested';

  /// The user answered `requestContact`: `status` (`sent` or
  /// `cancelled`), with `response` when sent.
  static const String contactRequested = 'contactRequested';

  /// `BiometricManager` changed (Bot API 7.2).
  static const String biometricManagerUpdated = 'biometricManagerUpdated';

  /// A biometric authentication ended: `isAuthenticated`,
  /// `biometricToken`.
  static const String biometricAuthRequested = 'biometricAuthRequested';

  /// The biometric token was updated: `isUpdated`.
  static const String biometricTokenUpdated = 'biometricTokenUpdated';

  /// The app entered or left fullscreen (Bot API 8.0).
  static const String fullscreenChanged = 'fullscreenChanged';

  /// Fullscreen failed: `error` (`UNSUPPORTED`, `ALREADY_FULLSCREEN`).
  static const String fullscreenFailed = 'fullscreenFailed';

  /// The app was added to the home screen (Bot API 8.0).
  static const String homeScreenAdded = 'homeScreenAdded';

  /// The home screen was checked: `status` (`unsupported`, `unknown`,
  /// `added`, `missed`).
  static const String homeScreenChecked = 'homeScreenChecked';

  /// The accelerometer started (Bot API 8.0).
  static const String accelerometerStarted = 'accelerometerStarted';

  /// The accelerometer stopped.
  static const String accelerometerStopped = 'accelerometerStopped';

  /// The accelerometer's values changed.
  static const String accelerometerChanged = 'accelerometerChanged';

  /// The accelerometer failed: `error`.
  static const String accelerometerFailed = 'accelerometerFailed';

  /// Device orientation tracking started (Bot API 8.0).
  static const String deviceOrientationStarted = 'deviceOrientationStarted';

  /// Device orientation tracking stopped.
  static const String deviceOrientationStopped = 'deviceOrientationStopped';

  /// The device's orientation changed.
  static const String deviceOrientationChanged = 'deviceOrientationChanged';

  /// Device orientation tracking failed: `error`.
  static const String deviceOrientationFailed = 'deviceOrientationFailed';

  /// The gyroscope started (Bot API 8.0).
  static const String gyroscopeStarted = 'gyroscopeStarted';

  /// The gyroscope stopped.
  static const String gyroscopeStopped = 'gyroscopeStopped';

  /// The gyroscope's values changed.
  static const String gyroscopeChanged = 'gyroscopeChanged';

  /// The gyroscope failed: `error`.
  static const String gyroscopeFailed = 'gyroscopeFailed';

  /// `LocationManager` changed (Bot API 8.0).
  static const String locationManagerUpdated = 'locationManagerUpdated';

  /// A location was requested: `locationData`.
  static const String locationRequested = 'locationRequested';

  /// A prepared message was shared (Bot API 8.0).
  static const String shareMessageSent = 'shareMessageSent';

  /// Sharing a prepared message failed: `error`.
  static const String shareMessageFailed = 'shareMessageFailed';

  /// The emoji status was set (Bot API 8.0).
  static const String emojiStatusSet = 'emojiStatusSet';

  /// Setting the emoji status failed: `error`.
  static const String emojiStatusFailed = 'emojiStatusFailed';

  /// The user answered the emoji status request: `status`.
  static const String emojiStatusAccessRequested = 'emojiStatusAccessRequested';

  /// The user answered a file download: `status` (`downloading` or
  /// `cancelled`).
  static const String fileDownloadRequested = 'fileDownloadRequested';

  /// A chat was chosen through a prepared button (Bot API 9.6; in
  /// Telegram's script, not in the page's list).
  static const String requestedChatSent = 'requestedChatSent';

  /// Choosing a chat through a prepared button failed: `error`.
  static const String requestedChatFailed = 'requestedChatFailed';

  /// Every event: the 44 of Telegram's page, then the two of
  /// `requestChat` its script sends as well.
  static const List<String> all = [
    activated,
    deactivated,
    themeChanged,
    viewportChanged,
    safeAreaChanged,
    contentSafeAreaChanged,
    mainButtonClicked,
    secondaryButtonClicked,
    backButtonClicked,
    settingsButtonClicked,
    invoiceClosed,
    popupClosed,
    qrTextReceived,
    scanQrPopupClosed,
    clipboardTextReceived,
    writeAccessRequested,
    contactRequested,
    biometricManagerUpdated,
    biometricAuthRequested,
    biometricTokenUpdated,
    fullscreenChanged,
    fullscreenFailed,
    homeScreenAdded,
    homeScreenChecked,
    accelerometerStarted,
    accelerometerStopped,
    accelerometerChanged,
    accelerometerFailed,
    deviceOrientationStarted,
    deviceOrientationStopped,
    deviceOrientationChanged,
    deviceOrientationFailed,
    gyroscopeStarted,
    gyroscopeStopped,
    gyroscopeChanged,
    gyroscopeFailed,
    locationManagerUpdated,
    locationRequested,
    shareMessageSent,
    shareMessageFailed,
    emojiStatusSet,
    emojiStatusFailed,
    emojiStatusAccessRequested,
    fileDownloadRequested,
    requestedChatSent,
    requestedChatFailed,
  ];
}

/// Typed streams of the common events of a [TelegramWebApp], each read
/// from its `events`; any other event through [on].
///
/// ```dart
/// app.themeChanged.listen((theme) => palette.update(theme));
/// app.viewportChanged.where((stable) => stable).listen((_) => relayout());
/// ```
extension TelegramWebAppEvents on TelegramWebApp {
  /// The events of [name] (one of [MiniAppEvents]).
  Stream<MiniAppEvent> on(String name) =>
      events.where((event) => event.name == name);

  /// The app became visible again.
  Stream<void> get activated => on(MiniAppEvents.activated);

  /// The app was minimized or hidden.
  Stream<void> get deactivated => on(MiniAppEvents.deactivated);

  /// The new theme, on each change.
  Stream<MiniAppThemeParams> get themeChanged =>
      on(MiniAppEvents.themeChanged).map((_) => themeParams);

  /// Whether the visible area has settled, on each change of it.
  Stream<bool> get viewportChanged => on(
    MiniAppEvents.viewportChanged,
  ).map((event) => event.payload['isStateStable'] == true);

  /// The device's new safe area.
  Stream<MiniAppInsets> get safeAreaChanged =>
      on(MiniAppEvents.safeAreaChanged).map((_) => safeAreaInset);

  /// The new safe area of Telegram's controls.
  Stream<MiniAppInsets> get contentSafeAreaChanged =>
      on(MiniAppEvents.contentSafeAreaChanged).map((_) => contentSafeAreaInset);

  /// Whether the app is fullscreen, on each change.
  Stream<bool> get fullscreenChanged =>
      on(MiniAppEvents.fullscreenChanged).map((_) => isFullscreen);

  /// Why fullscreen failed (`UNSUPPORTED`, `ALREADY_FULLSCREEN`).
  Stream<String> get fullscreenFailed => on(
    MiniAppEvents.fullscreenFailed,
  ).map((event) => '${event.payload['error']}');

  /// An invoice closed.
  Stream<MiniAppInvoiceClosed> get invoiceClosed =>
      on(MiniAppEvents.invoiceClosed).map(
        (event) => MiniAppInvoiceClosed(
          '${event.payload['url'] ?? ''}',
          MiniAppInvoiceStatus.parse(event.payload['status'] as String?),
        ),
      );

  /// The id of the button that closed a popup; `null` when none did.
  Stream<String?> get popupClosed => on(
    MiniAppEvents.popupClosed,
  ).map((event) => event.payload['button_id'] as String?);

  /// The text of a QR code the scanner read.
  Stream<String> get qrTextReceived => on(
    MiniAppEvents.qrTextReceived,
  ).map((event) => '${event.payload['data'] ?? ''}');

  /// The clipboard's text; `null` when it could not be read.
  Stream<String?> get clipboardTextReceived => on(
    MiniAppEvents.clipboardTextReceived,
  ).map((event) => event.payload['data'] as String?);

  /// Whether the user allowed the bot to write, on each answer.
  Stream<bool> get writeAccessRequested => on(
    MiniAppEvents.writeAccessRequested,
  ).map((event) => event.payload['status'] == 'allowed');

  /// The user's answer to a contact request.
  Stream<MiniAppContact> get contactRequested =>
      on(MiniAppEvents.contactRequested).map(
        (event) => MiniAppContact.fromResponse(
          event.payload['status'] as String?,
          event.payload['response'] as String?,
        ),
      );

  /// A prepared message was shared.
  Stream<void> get shareMessageSent => on(MiniAppEvents.shareMessageSent);

  /// Why sharing a prepared message failed.
  Stream<String> get shareMessageFailed => on(
    MiniAppEvents.shareMessageFailed,
  ).map((event) => '${event.payload['error']}');
}
