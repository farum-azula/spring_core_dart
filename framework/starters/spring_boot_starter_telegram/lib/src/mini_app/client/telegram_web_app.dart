import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_events.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app_stub.dart'
    if (dart.library.js_interop) 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app_js.dart'
    as bridge;

/// Telegram's Mini App API (`window.Telegram.WebApp`) in Dart: the fields,
/// methods, buttons, storages and events of the page Telegram opened the
/// app in.
///
/// ```dart
/// final app = TelegramWebApp.current();
/// app.expand();
/// app.mainButton
///   ..setText('Save')
///   ..show();
/// app.mainButton.clicks.listen((_) => save());
/// ```
///
/// [TelegramWebApp.current] is the page's bridge in a browser (JavaScript or
/// WebAssembly); `FakeTelegramWebApp` stands in for it in tests.
///
/// **Versions.** The user's Telegram app supports the Bot API up to
/// [version]. A member it is too old for never reaches Telegram's script
/// (which would throw a JavaScript error): a command (a method returning
/// nothing) does nothing, a method that answers (a `Future`) fails with
/// [MiniAppUnsupportedError] naming the version it needs. The members
/// below give their version; [MiniAppVersions] lists them for
/// [isVersionAtLeast]. Reading a field is always safe: an older app reads
/// Telegram's default.
///
/// **Arguments.** Values past Telegram's limits ([MiniAppLimits]) throw an
/// [ArgumentError] before the call.
abstract interface class TelegramWebApp {
  /// The bridge of this page: `globalThis.Telegram.WebApp`, the same
  /// object on each call.
  ///
  /// Throws a [StateError] when the page has not loaded Telegram's script
  /// ([isAvailable] is `false`), and an [UnsupportedError] outside a
  /// browser.
  factory TelegramWebApp.current() => bridge.currentTelegramWebApp();

  /// Whether this page has loaded Telegram's script
  /// (`telegram-web-app.js`); `false` outside a browser.
  ///
  /// The script defines `Telegram.WebApp` in an ordinary browser too
  /// (with an empty [initData] and the [platform] `unknown`).
  static bool get isAvailable => bridge.isTelegramWebAppAvailable();

  /// The raw init data (a query string) for the bot's server to verify
  /// (`Authorization: tma <initData>`); empty for apps opened by a
  /// keyboard button or from inline mode.
  String get initData;

  /// The start parameter of the link that opened the app
  /// (`initDataUnsafe.start_param`, `startapp=`); untrusted.
  String? get startParam;

  /// The Bot API version the user's Telegram app supports (Bot API 6.1).
  String get version;

  /// The user's Telegram app: `android`, `ios`, `tdesktop`, `macos`,
  /// `weba`, `webk`, ..., `unknown` outside Telegram (Bot API 6.4).
  String get platform;

  /// Whether Telegram's theme is light or dark.
  MiniAppColorScheme get colorScheme;

  /// The colors of Telegram's theme.
  MiniAppThemeParams get themeParams;

  /// Whether the app is visible, not minimized (Bot API 8.0; `true` on
  /// older apps).
  bool get isActive;

  /// Whether the app takes the whole height Telegram gives it.
  bool get isExpanded;

  /// The visible height in logical pixels, changing while the user drags
  /// the app.
  double get viewportHeight;

  /// The height once settled: what the app's layout follows.
  double get viewportStableHeight;

  /// The device's safe area (notch, home indicator) (Bot API 8.0).
  MiniAppInsets get safeAreaInset;

  /// The area Telegram's own controls cover in fullscreen (Bot API 8.0).
  MiniAppInsets get contentSafeAreaInset;

  /// The header's color (ARGB); `null` when Telegram gave none.
  int? get headerColor;

  /// The background color (ARGB).
  int? get backgroundColor;

  /// The bottom bar's color (ARGB) (Bot API 7.10).
  int? get bottomBarColor;

  /// Whether closing the app asks the user first (Bot API 6.2).
  bool get isClosingConfirmationEnabled;

  /// Whether a vertical swipe collapses or closes the app (Bot API 7.7).
  bool get isVerticalSwipesEnabled;

  /// Whether the app is fullscreen (Bot API 8.0).
  bool get isFullscreen;

  /// Whether the orientation is locked (Bot API 8.0).
  bool get isOrientationLocked;

  /// Whether the user's Telegram app supports Bot API [version].
  ///
  /// ```dart
  /// if (app.isVersionAtLeast('7.7')) app.disableVerticalSwipes();
  /// ```
  bool isVersionAtLeast(String version);

  /// Tells Telegram the app is ready: it hides its placeholder.
  void ready();

  /// Gives the app the whole height Telegram can.
  void expand();

  /// Closes the app; with [returnBack], to the chat it came from
  /// (Bot API 7.6, ignored before).
  void close({bool returnBack = false});

  /// Sets the header's color: an RGB color (Bot API 6.9), or
  /// [MiniAppColor.background] or [MiniAppColor.secondaryBackground]
  /// (Bot API 6.1).
  void setHeaderColor(MiniAppColor color);

  /// Sets the background color (Bot API 6.1).
  void setBackgroundColor(MiniAppColor color);

  /// Sets the bottom bar's color (Bot API 7.10).
  void setBottomBarColor(MiniAppColor color);

  /// Asks the user before the app closes (Bot API 6.2).
  void enableClosingConfirmation();

  /// Closes the app without asking (Bot API 6.2).
  void disableClosingConfirmation();

  /// Lets a vertical swipe collapse or close the app (Bot API 7.7).
  void enableVerticalSwipes();

  /// Keeps a vertical swipe inside the app (Bot API 7.7); the header can
  /// still be dragged.
  void disableVerticalSwipes();

  /// Asks for fullscreen (Bot API 8.0): `fullscreenChanged` or
  /// `fullscreenFailed` follows.
  void requestFullscreen();

  /// Leaves fullscreen (Bot API 8.0).
  void exitFullscreen();

  /// Locks the current orientation (Bot API 8.0).
  void lockOrientation();

  /// Unlocks the orientation (Bot API 8.0).
  void unlockOrientation();

  /// Hides the on-screen keyboard (Bot API 9.1).
  void hideKeyboard();

  /// Sends [data] (1 to 4096 bytes) to the bot as `web_app_data` and
  /// closes the app; only for apps opened by a keyboard button.
  void sendData(String data);

  /// Puts `@bot` and [query] (up to 256 characters) in the input field of
  /// a chat the user picks among [chooseChatTypes] (the current chat when
  /// empty); needs the bot's inline mode (Bot API 6.6).
  void switchInlineQuery(
    String query, {
    List<MiniAppChatType> chooseChatTypes = const [],
  });

  /// Opens the `http(s)` [url] in the user's browser, as Instant View
  /// when [tryInstantView] and possible; the app stays open.
  void openLink(String url, {bool tryInstantView = false});

  /// Opens the `https://t.me/` [url] inside Telegram.
  void openTelegramLink(String url);

  /// Opens the invoice of [url] (`createInvoiceLink`) and completes with
  /// how it closed (Bot API 6.1).
  Future<MiniAppInvoiceStatus> openInvoice(String url);

  /// Lets the user share the prepared message [preparedMessageId]
  /// (`savePreparedInlineMessage`); `true` when it was sent (Bot API 8.0).
  Future<bool> shareMessage(String preparedMessageId);

  /// Asks the user to let the bot write to them; `true` when allowed
  /// (Bot API 6.9).
  Future<bool> requestWriteAccess();

  /// Asks the user for their phone number (Bot API 6.9).
  Future<MiniAppContact> requestContact();

  /// Shows a native popup and completes with the id of the pressed
  /// button, `null` when it closed without one (Bot API 6.2). Popups
  /// open one after another.
  Future<String?> showPopup(MiniAppPopupParams params);

  /// Shows [message] with a "Close" button (Bot API 6.2).
  Future<void> showAlert(String message);

  /// Shows [message] with "OK" and "Cancel"; `true` for "OK"
  /// (Bot API 6.2).
  Future<bool> showConfirm(String message);

  /// The back button in the header (Bot API 6.1).
  TelegramBackButton get backButton;

  /// The main button at the bottom.
  TelegramBottomButton get mainButton;

  /// The secondary button at the bottom (Bot API 7.10).
  TelegramBottomButton get secondaryButton;

  /// The settings item of the app's menu (Bot API 7.0).
  TelegramSettingsButton get settingsButton;

  /// Haptic feedback (Bot API 6.1).
  TelegramHapticFeedback get hapticFeedback;

  /// Storage in Telegram's cloud, per bot and user (Bot API 6.9).
  TelegramCloudStorage get cloudStorage;

  /// Storage on the device (Bot API 9.0).
  TelegramDeviceStorage get deviceStorage;

  /// Storage in the device's Keychain or Keystore (Bot API 9.0).
  TelegramSecureStorage get secureStorage;

  /// Every event of the app ([MiniAppEvents]); typed streams of the
  /// common ones are in [TelegramWebAppEvents].
  Stream<MiniAppEvent> get events;
}

/// The back button in the header of the app (`BackButton`, Bot API 6.1).
///
/// ```dart
/// app.backButton.show();
/// app.backButton.clicks.listen((_) => navigator.pop());
/// ```
abstract interface class TelegramBackButton {
  /// Whether it is shown.
  bool get isVisible;

  /// Shows it.
  void show();

  /// Hides it.
  void hide();

  /// Its presses (`backButtonClicked`).
  Stream<void> get clicks;
}

/// The settings item of the app's menu (`SettingsButton`, Bot API 7.0).
///
/// ```dart
/// app.settingsButton.show();
/// app.settingsButton.clicks.listen((_) => openSettings());
/// ```
abstract interface class TelegramSettingsButton {
  /// Whether it is shown.
  bool get isVisible;

  /// Shows it.
  void show();

  /// Hides it.
  void hide();

  /// Its presses (`settingsButtonClicked`).
  Stream<void> get clicks;
}

/// The main or secondary button at the bottom of the app (`MainButton`,
/// `SecondaryButton`).
///
/// ```dart
/// app.mainButton.setParams(
///   const MiniAppBottomButtonParams(text: 'Pay', isVisible: true),
/// );
/// app.mainButton.clicks.listen((_) => pay());
/// ```
abstract interface class TelegramBottomButton {
  /// `main` or `secondary`.
  String get type;

  /// Its label.
  String get text;

  /// Its color (ARGB).
  int? get color;

  /// Its label's color (ARGB).
  int? get textColor;

  /// Whether it is shown.
  bool get isVisible;

  /// Whether it can be pressed.
  bool get isActive;

  /// Whether it shows a progress indicator.
  bool get isProgressVisible;

  /// Whether it shines (Bot API 7.10).
  bool get hasShineEffect;

  /// Where the secondary button stands; `null` for the main one
  /// (Bot API 7.10).
  MiniAppButtonPosition? get position;

  /// The custom emoji before its label; `null` for none (Bot API 9.5).
  String? get iconCustomEmojiId;

  /// Sets its label (1 to 64 characters).
  void setText(String text);

  /// Shows it.
  void show();

  /// Hides it.
  void hide();

  /// Lets it be pressed.
  void enable();

  /// Stops it being pressed.
  void disable();

  /// Shows a progress indicator; it stays pressable when [leaveActive].
  void showProgress({bool leaveActive = false});

  /// Hides the progress indicator.
  void hideProgress();

  /// Changes the given fields at once.
  void setParams(MiniAppBottomButtonParams params);

  /// Its presses (`mainButtonClicked`, `secondaryButtonClicked`).
  Stream<void> get clicks;
}

/// Haptic feedback (`HapticFeedback`, Bot API 6.1).
///
/// ```dart
/// app.hapticFeedback.impactOccurred(MiniAppImpactStyle.light);
/// ```
abstract interface class TelegramHapticFeedback {
  /// An impact of [style].
  void impactOccurred(MiniAppImpactStyle style);

  /// A notification of [type].
  void notificationOccurred(MiniAppNotificationType type);

  /// A change of selection.
  void selectionChanged();
}

/// Storage in Telegram's cloud, per bot and user (`CloudStorage`,
/// Bot API 6.9): up to 1024 items, keys of 1 to 128 characters of
/// `A-Za-z0-9_-`, values up to 4096 characters. Telegram's refusals fail
/// with [MiniAppStorageException].
///
/// ```dart
/// await app.cloudStorage.setItem('draft', text);
/// ```
abstract interface class TelegramCloudStorage {
  /// Stores [value] under [key].
  Future<void> setItem(String key, String value);

  /// The value of [key]; empty or `null` when there is none.
  Future<String?> getItem(String key);

  /// The values of [keys] (empty for a missing key).
  Future<Map<String, String>> getItems(List<String> keys);

  /// Removes [key].
  Future<void> removeItem(String key);

  /// Removes [keys].
  Future<void> removeItems(List<String> keys);

  /// Every key.
  Future<List<String>> getKeys();
}

/// Storage on the user's device (`DeviceStorage`, Bot API 9.0), up to
/// 5 MB per bot. Telegram's refusals fail with [MiniAppStorageException].
///
/// ```dart
/// await app.deviceStorage.setItem('cache', json);
/// ```
abstract interface class TelegramDeviceStorage {
  /// Stores [value] under [key].
  Future<void> setItem(String key, String value);

  /// The value of [key]; `null` when there is none.
  Future<String?> getItem(String key);

  /// Removes [key].
  Future<void> removeItem(String key);

  /// Removes every item.
  Future<void> clear();
}

/// Storage in the device's Keychain or Keystore (`SecureStorage`,
/// Bot API 9.0), up to 10 items per bot. Telegram's refusals fail with
/// [MiniAppStorageException].
///
/// ```dart
/// await app.secureStorage.setItem('token', token);
/// ```
abstract interface class TelegramSecureStorage {
  /// Stores [value] under [key].
  Future<void> setItem(String key, String value);

  /// The value of [key], or whether it can be restored when this device
  /// lost it.
  Future<TelegramSecureStorageItem> getItem(String key);

  /// Restores [key] from another of the user's devices (the user
  /// confirms); `null` when it could not be.
  Future<String?> restoreItem(String key);

  /// Removes [key].
  Future<void> removeItem(String key);

  /// Removes every item.
  Future<void> clear();
}
