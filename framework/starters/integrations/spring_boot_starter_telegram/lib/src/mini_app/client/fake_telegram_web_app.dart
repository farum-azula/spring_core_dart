import 'dart:async';

import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_events.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

/// A call that reached a [FakeTelegramWebApp]: the [method] (`expand`,
/// `MainButton.show`, `CloudStorage.setItem`) and its [arguments].
///
/// ```dart
/// expect(fake.calls.last, const TelegramWebAppCall('sendData', ['done']));
/// ```
final class TelegramWebAppCall {
  /// A call of [method] with [arguments].
  const TelegramWebAppCall(this.method, [this.arguments = const []]);

  /// The method, prefixed with its object's name for an object's method.
  final String method;

  /// The arguments, in order.
  final List<Object?> arguments;

  @override
  bool operator ==(Object other) {
    if (other is! TelegramWebAppCall ||
        other.method != method ||
        other.arguments.length != arguments.length) {
      return false;
    }
    for (var index = 0; index < arguments.length; index++) {
      if (other.arguments[index] != arguments[index]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(method, Object.hashAll(arguments));

  @override
  String toString() => '$method(${arguments.join(', ')})';
}

/// A [TelegramWebApp] for tests, without a browser: its fields are
/// settable, the calls that reach it are recorded in order, events are
/// fired by [emit], and popups, invoices, contact and write access
/// requests and shares are answered by settable functions.
///
/// ```dart
/// final telegram = FakeTelegramWebApp(version: '7.6')
///   ..popupAnswer = (params) => 'delete';
///
/// MiniAppStart(telegram).start();
/// expect(telegram.methods, ['expand']); // 7.6 has no disableVerticalSwipes
///
/// await telegram.emit(MiniAppEvents.activated);
/// ```
///
/// It keeps the bridge's rules: a command the [version] is too old for
/// does nothing and is not recorded, a request it is too old for fails
/// with [MiniAppUnsupportedError], and values past Telegram's limits
/// throw an [ArgumentError]. What Telegram would change, the fake changes
/// too ([expand] sets [isExpanded], [requestFullscreen] sets
/// [isFullscreen] and fires `fullscreenChanged`, an answered popup fires
/// `popupClosed`, ...).
final class FakeTelegramWebApp implements TelegramWebApp {
  /// A fake of a Telegram app supporting Bot API [version], with the
  /// given fields.
  FakeTelegramWebApp({
    this.version = '10.1',
    this.platform = 'android',
    this.initData = '',
    this.startParam,
    this.colorScheme = MiniAppColorScheme.light,
    this.themeParams = const MiniAppThemeParams(),
    this.isActive = true,
    this.isExpanded = false,
    this.viewportHeight = 640,
    this.viewportStableHeight = 640,
    this.safeAreaInset = MiniAppInsets.zero,
    this.contentSafeAreaInset = MiniAppInsets.zero,
    this.headerColor,
    this.backgroundColor,
    this.bottomBarColor,
    this.isClosingConfirmationEnabled = false,
    this.isVerticalSwipesEnabled = true,
    this.isFullscreen = false,
    this.isOrientationLocked = false,
  });

  @override
  String version;

  @override
  String platform;

  @override
  String initData;

  @override
  String? startParam;

  @override
  MiniAppColorScheme colorScheme;

  @override
  MiniAppThemeParams themeParams;

  @override
  bool isActive;

  @override
  bool isExpanded;

  @override
  double viewportHeight;

  @override
  double viewportStableHeight;

  @override
  MiniAppInsets safeAreaInset;

  @override
  MiniAppInsets contentSafeAreaInset;

  @override
  int? headerColor;

  @override
  int? backgroundColor;

  @override
  int? bottomBarColor;

  @override
  bool isClosingConfirmationEnabled;

  @override
  bool isVerticalSwipesEnabled;

  @override
  bool isFullscreen;

  @override
  bool isOrientationLocked;

  /// Whether [ready] was called.
  bool isReady = false;

  /// Whether [close] or [sendData] closed the app.
  bool isClosed = false;

  /// The calls that reached the fake, in order.
  final List<TelegramWebAppCall> calls = [];

  /// The methods of [calls], in order.
  List<String> get methods => [for (final call in calls) call.method];

  /// Answers a popup: the id of the pressed button, `null` for none. By
  /// default the first button is pressed (so `showConfirm` is `true`).
  /// Return a pending future to keep the popup open.
  FutureOr<String?> Function(MiniAppPopupParams params) popupAnswer =
      _firstButton;

  /// Answers `openInvoice`; [MiniAppInvoiceStatus.cancelled] by default.
  FutureOr<MiniAppInvoiceStatus> Function(String url) invoiceAnswer =
      _cancelledInvoice;

  /// Answers `requestWriteAccess`; `false` by default.
  FutureOr<bool> Function() writeAccessAnswer = _no;

  /// Answers `requestContact`; declined by default
  /// ([MiniAppContact.shared] makes a shared one).
  FutureOr<MiniAppContact> Function() contactAnswer = MiniAppContact.cancelled;

  /// Answers `shareMessage`; `false` (not sent) by default.
  FutureOr<bool> Function(String preparedMessageId) shareMessageAnswer =
      _notShared;

  static String? _firstButton(MiniAppPopupParams params) =>
      params.buttons.first.id;

  static MiniAppInvoiceStatus _cancelledInvoice(String url) =>
      MiniAppInvoiceStatus.cancelled;

  static bool _no() => false;

  static bool _notShared(String preparedMessageId) => false;

  final StreamController<MiniAppEvent> _events =
      StreamController<MiniAppEvent>.broadcast();

  Future<void> _popups = Future<void>.value();

  /// Fires the event [name] with [payload], as Telegram would; the
  /// future completes once the listeners have it. Set the fields the
  /// event reports first ([themeParams] before `themeChanged`).
  ///
  /// ```dart
  /// await telegram.emit(MiniAppEvents.viewportChanged, {
  ///   'isStateStable': true,
  /// });
  /// ```
  Future<void> emit(String name, [Map<String, Object?> payload = const {}]) {
    _events.add(MiniAppEvent(name, payload));
    return Future<void>.microtask(() {});
  }

  void _record(String method, [List<Object?> arguments = const []]) {
    calls.add(TelegramWebAppCall(method, arguments));
  }

  bool _command(
    String method,
    String? since, [
    List<Object?> arguments = const [],
  ]) {
    if (since != null && !isVersionAtLeast(since)) {
      return false;
    }
    _record(method, arguments);
    return true;
  }

  Future<T> _request<T>(
    String method,
    String? since,
    List<Object?> arguments,
    FutureOr<T> Function() answer,
  ) {
    if (since != null && !isVersionAtLeast(since)) {
      return Future.error(MiniAppUnsupportedError(method, since, version));
    }
    _record(method, arguments);
    return Future.sync(answer);
  }

  Future<String?> _popup(
    String method,
    List<Object?> arguments,
    MiniAppPopupParams params,
  ) {
    if (!isVersionAtLeast(MiniAppVersions.popup)) {
      return Future.error(
        MiniAppUnsupportedError(method, MiniAppVersions.popup, version),
      );
    }
    final result = _popups.then(
      (_) => _request(method, null, arguments, () async {
        final buttonId = await popupAnswer(params);
        unawaited(emit(MiniAppEvents.popupClosed, {'button_id': buttonId}));
        return buttonId;
      }),
    );
    _popups = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  bool isVersionAtLeast(String version) =>
      MiniAppVersions.compare(this.version, version) >= 0;

  @override
  void ready() {
    if (_command('ready', null)) {
      isReady = true;
    }
  }

  @override
  void expand() {
    if (_command('expand', null)) {
      isExpanded = true;
    }
  }

  @override
  void close({bool returnBack = false}) {
    if (_command('close', null, [if (returnBack) 'returnBack'])) {
      isClosed = true;
    }
  }

  int? _resolve(MiniAppColor color) => switch (color.themeKey) {
    'bg_color' => themeParams.bgColor,
    'secondary_bg_color' => themeParams.secondaryBgColor,
    'bottom_bar_bg_color' =>
      themeParams.bottomBarBgColor ?? themeParams.secondaryBgColor,
    _ => color.argb == null ? null : 0xFF000000 | color.argb!,
  };

  @override
  void setHeaderColor(MiniAppColor color) {
    MiniAppLimits.checkHeaderColor(color);
    final since = color.argb == null
        ? MiniAppVersions.colors
        : MiniAppVersions.headerRgbColor;
    if (_command('setHeaderColor', since, [color.value])) {
      headerColor = _resolve(color);
    }
  }

  @override
  void setBackgroundColor(MiniAppColor color) {
    if (_command('setBackgroundColor', MiniAppVersions.colors, [
      color.value,
    ])) {
      backgroundColor = _resolve(color);
    }
  }

  @override
  void setBottomBarColor(MiniAppColor color) {
    if (_command('setBottomBarColor', MiniAppVersions.bottomBarColor, [
      color.value,
    ])) {
      bottomBarColor = _resolve(color);
    }
  }

  @override
  void enableClosingConfirmation() {
    if (_command(
      'enableClosingConfirmation',
      MiniAppVersions.closingConfirmation,
    )) {
      isClosingConfirmationEnabled = true;
    }
  }

  @override
  void disableClosingConfirmation() {
    if (_command(
      'disableClosingConfirmation',
      MiniAppVersions.closingConfirmation,
    )) {
      isClosingConfirmationEnabled = false;
    }
  }

  @override
  void enableVerticalSwipes() {
    if (_command('enableVerticalSwipes', MiniAppVersions.verticalSwipes)) {
      isVerticalSwipesEnabled = true;
    }
  }

  @override
  void disableVerticalSwipes() {
    if (_command('disableVerticalSwipes', MiniAppVersions.verticalSwipes)) {
      isVerticalSwipesEnabled = false;
    }
  }

  @override
  void requestFullscreen() {
    if (!_command('requestFullscreen', MiniAppVersions.fullscreen)) {
      return;
    }
    if (isFullscreen) {
      unawaited(
        emit(MiniAppEvents.fullscreenFailed, {'error': 'ALREADY_FULLSCREEN'}),
      );
    } else {
      isFullscreen = true;
      unawaited(emit(MiniAppEvents.fullscreenChanged));
    }
  }

  @override
  void exitFullscreen() {
    if (_command('exitFullscreen', MiniAppVersions.fullscreen) &&
        isFullscreen) {
      isFullscreen = false;
      unawaited(emit(MiniAppEvents.fullscreenChanged));
    }
  }

  @override
  void lockOrientation() {
    if (_command('lockOrientation', MiniAppVersions.orientationLock)) {
      isOrientationLocked = true;
    }
  }

  @override
  void unlockOrientation() {
    if (_command('unlockOrientation', MiniAppVersions.orientationLock)) {
      isOrientationLocked = false;
    }
  }

  @override
  void hideKeyboard() {
    _command('hideKeyboard', MiniAppVersions.hideKeyboard);
  }

  @override
  void sendData(String data) {
    MiniAppLimits.checkSendData(data);
    if (_command('sendData', null, [data])) {
      isClosed = true;
    }
  }

  @override
  void switchInlineQuery(
    String query, {
    List<MiniAppChatType> chooseChatTypes = const [],
  }) {
    MiniAppLimits.checkInlineQuery(query);
    _command('switchInlineQuery', MiniAppVersions.switchInlineQuery, [
      query,
      ...chooseChatTypes,
    ]);
  }

  @override
  void openLink(String url, {bool tryInstantView = false}) {
    MiniAppLimits.checkLink(url);
    _command('openLink', null, [url, if (tryInstantView) 'tryInstantView']);
  }

  @override
  void openTelegramLink(String url) {
    MiniAppLimits.checkTelegramLink(url);
    _command('openTelegramLink', null, [url]);
  }

  @override
  Future<MiniAppInvoiceStatus> openInvoice(String url) {
    MiniAppLimits.checkInvoiceUrl(url);
    return _request('openInvoice', MiniAppVersions.invoice, [url], () async {
      final status = await invoiceAnswer(url);
      unawaited(
        emit(MiniAppEvents.invoiceClosed, {'url': url, 'status': status.name}),
      );
      return status;
    });
  }

  @override
  Future<bool> shareMessage(String preparedMessageId) => _request(
    'shareMessage',
    MiniAppVersions.shareMessage,
    [preparedMessageId],
    () async {
      final sent = await shareMessageAnswer(preparedMessageId);
      unawaited(
        sent
            ? emit(MiniAppEvents.shareMessageSent)
            : emit(MiniAppEvents.shareMessageFailed, {
                'error': 'USER_DECLINED',
              }),
      );
      return sent;
    },
  );

  @override
  Future<bool> requestWriteAccess() => _request(
    'requestWriteAccess',
    MiniAppVersions.writeAccess,
    const [],
    () async {
      final allowed = await writeAccessAnswer();
      unawaited(
        emit(MiniAppEvents.writeAccessRequested, {
          'status': allowed ? 'allowed' : 'cancelled',
        }),
      );
      return allowed;
    },
  );

  @override
  Future<MiniAppContact> requestContact() =>
      _request('requestContact', MiniAppVersions.contact, const [], () async {
        final contact = await contactAnswer();
        unawaited(
          emit(MiniAppEvents.contactRequested, {
            'status': contact.status,
            if (contact.response != null) 'response': contact.response,
          }),
        );
        return contact;
      });

  @override
  Future<String?> showPopup(MiniAppPopupParams params) {
    MiniAppLimits.checkPopup(params);
    return _popup('showPopup', [params], params);
  }

  @override
  Future<void> showAlert(String message) {
    MiniAppLimits.checkPopupMessage(message);
    return _popup('showAlert', [message], MiniAppPopupParams(message: message));
  }

  @override
  Future<bool> showConfirm(String message) {
    MiniAppLimits.checkPopupMessage(message);
    return _popup(
      'showConfirm',
      [message],
      MiniAppPopupParams(
        message: message,
        buttons: const [MiniAppPopupButton.ok(), MiniAppPopupButton.cancel('')],
      ),
    ).then((buttonId) => buttonId == 'ok');
  }

  @override
  late final FakeTelegramHeaderButton backButton = FakeTelegramHeaderButton._(
    this,
    'BackButton',
    MiniAppVersions.backButton,
    MiniAppEvents.backButtonClicked,
  );

  @override
  late final FakeTelegramHeaderButton settingsButton =
      FakeTelegramHeaderButton._(
        this,
        'SettingsButton',
        MiniAppVersions.settingsButton,
        MiniAppEvents.settingsButtonClicked,
      );

  @override
  late final FakeTelegramBottomButton mainButton = FakeTelegramBottomButton._(
    this,
    'main',
  );

  @override
  late final FakeTelegramBottomButton secondaryButton =
      FakeTelegramBottomButton._(this, 'secondary');

  @override
  late final TelegramHapticFeedback hapticFeedback = _FakeHapticFeedback(this);

  @override
  late final FakeTelegramCloudStorage cloudStorage = FakeTelegramCloudStorage._(
    this,
  );

  @override
  late final FakeTelegramDeviceStorage deviceStorage =
      FakeTelegramDeviceStorage._(this);

  @override
  late final FakeTelegramSecureStorage secureStorage =
      FakeTelegramSecureStorage._(this);

  @override
  Stream<MiniAppEvent> get events => _events.stream;
}

/// The back button or the settings item of a [FakeTelegramWebApp].
final class FakeTelegramHeaderButton
    implements TelegramBackButton, TelegramSettingsButton {
  FakeTelegramHeaderButton._(this._app, this._name, this._since, this._event);

  final FakeTelegramWebApp _app;
  final String _name;
  final String _since;
  final String _event;

  @override
  bool isVisible = false;

  @override
  void show() {
    if (_app._command('$_name.show', _since)) {
      isVisible = true;
    }
  }

  @override
  void hide() {
    if (_app._command('$_name.hide', _since)) {
      isVisible = false;
    }
  }

  @override
  Stream<void> get clicks => _app.on(_event);

  /// Presses it as the user would: only while it is shown.
  Future<void> click() => isVisible ? _app.emit(_event) : Future<void>.value();
}

/// The main or secondary button of a [FakeTelegramWebApp].
final class FakeTelegramBottomButton implements TelegramBottomButton {
  FakeTelegramBottomButton._(this._app, this.type)
    : text = type == 'main' ? 'Continue' : 'Cancel',
      position = type == 'main' ? null : MiniAppButtonPosition.left;

  final FakeTelegramWebApp _app;

  @override
  final String type;

  String get _name => type == 'main' ? 'MainButton' : 'SecondaryButton';

  String? get _since => type == 'main' ? null : MiniAppVersions.secondaryButton;

  bool _command(String method, [List<Object?> arguments = const []]) =>
      _app._command('$_name.$method', _since, arguments);

  String get _event => type == 'main'
      ? MiniAppEvents.mainButtonClicked
      : MiniAppEvents.secondaryButtonClicked;

  @override
  String text;

  @override
  int? color;

  @override
  int? textColor;

  @override
  bool isVisible = false;

  @override
  bool isActive = true;

  @override
  bool isProgressVisible = false;

  @override
  bool hasShineEffect = false;

  @override
  MiniAppButtonPosition? position;

  @override
  String? iconCustomEmojiId;

  @override
  void setText(String text) {
    MiniAppLimits.checkBottomButton(
      MiniAppBottomButtonParams(text: text),
      currentIcon: iconCustomEmojiId,
    );
    if (_command('setText', [text])) {
      this.text = text.trim();
    }
  }

  @override
  void show() {
    if (_command('show')) {
      isVisible = true;
    }
  }

  @override
  void hide() {
    if (_command('hide')) {
      isVisible = false;
    }
  }

  @override
  void enable() {
    if (_command('enable')) {
      isActive = true;
    }
  }

  @override
  void disable() {
    if (_command('disable')) {
      isActive = false;
    }
  }

  @override
  void showProgress({bool leaveActive = false}) {
    if (_command('showProgress', [if (leaveActive) 'leaveActive'])) {
      isProgressVisible = true;
      isActive = leaveActive;
    }
  }

  @override
  void hideProgress() {
    if (_command('hideProgress')) {
      isProgressVisible = false;
      isActive = true;
    }
  }

  @override
  void setParams(MiniAppBottomButtonParams params) {
    MiniAppLimits.checkBottomButton(params, currentIcon: iconCustomEmojiId);
    if (!_command('setParams', [params])) {
      return;
    }
    text = params.text?.trim() ?? text;
    color = params.color ?? color;
    textColor = params.textColor ?? textColor;
    isActive = params.isActive ?? isActive;
    isVisible = params.isVisible ?? isVisible;
    hasShineEffect = params.hasShineEffect ?? hasShineEffect;
    if (type != 'main') {
      position = params.position ?? position;
    }
    final icon = params.iconCustomEmojiId;
    if (icon != null) {
      iconCustomEmojiId = icon.isEmpty ? null : icon;
    }
  }

  @override
  Stream<void> get clicks => _app.on(_event);

  /// Presses it as the user would: only while it is shown and active.
  Future<void> click() =>
      isVisible && isActive ? _app.emit(_event) : Future<void>.value();
}

final class _FakeHapticFeedback implements TelegramHapticFeedback {
  _FakeHapticFeedback(this._app);

  final FakeTelegramWebApp _app;

  @override
  void impactOccurred(MiniAppImpactStyle style) => _app._command(
    'HapticFeedback.impactOccurred',
    MiniAppVersions.hapticFeedback,
    [style],
  );

  @override
  void notificationOccurred(MiniAppNotificationType type) => _app._command(
    'HapticFeedback.notificationOccurred',
    MiniAppVersions.hapticFeedback,
    [type],
  );

  @override
  void selectionChanged() => _app._command(
    'HapticFeedback.selectionChanged',
    MiniAppVersions.hapticFeedback,
  );
}

/// The cloud storage of a [FakeTelegramWebApp]: [items] in memory.
final class FakeTelegramCloudStorage implements TelegramCloudStorage {
  FakeTelegramCloudStorage._(this._app);

  static const String _name = 'CloudStorage';

  final FakeTelegramWebApp _app;

  /// What is stored.
  final Map<String, String> items = {};

  /// When set, every call fails with a [MiniAppStorageException] of
  /// this text, as a refusal of Telegram's.
  String? error;

  Future<T> _request<T>(
    String method,
    List<Object?> arguments,
    T Function() answer,
  ) => _app._request(
    '$_name.$method',
    MiniAppVersions.cloudStorage,
    arguments,
    () {
      final refusal = error;
      if (refusal != null) {
        throw MiniAppStorageException(_name, refusal);
      }
      return answer();
    },
  );

  @override
  Future<void> setItem(String key, String value) {
    MiniAppLimits.checkCloudKey(key);
    MiniAppLimits.checkCloudValue(value);
    return _request('setItem', [key, value], () {
      items[key] = value;
    });
  }

  @override
  Future<String?> getItem(String key) {
    MiniAppLimits.checkCloudKey(key);
    return _request('getItem', [key], () => items[key] ?? '');
  }

  @override
  Future<Map<String, String>> getItems(List<String> keys) {
    keys.forEach(MiniAppLimits.checkCloudKey);
    return _request('getItems', [...keys], () {
      return {for (final key in keys) key: items[key] ?? ''};
    });
  }

  @override
  Future<void> removeItem(String key) {
    MiniAppLimits.checkCloudKey(key);
    return _request('removeItem', [key], () {
      items.remove(key);
    });
  }

  @override
  Future<void> removeItems(List<String> keys) {
    keys.forEach(MiniAppLimits.checkCloudKey);
    return _request('removeItems', [...keys], () {
      keys.forEach(items.remove);
    });
  }

  @override
  Future<List<String>> getKeys() =>
      _request('getKeys', const [], () => [...items.keys]);
}

/// The device storage of a [FakeTelegramWebApp]: [items] in memory.
final class FakeTelegramDeviceStorage implements TelegramDeviceStorage {
  FakeTelegramDeviceStorage._(this._app);

  static const String _name = 'DeviceStorage';

  final FakeTelegramWebApp _app;

  /// What is stored.
  final Map<String, String> items = {};

  /// When set, every call fails with a [MiniAppStorageException] of
  /// this text.
  String? error;

  Future<T> _request<T>(
    String method,
    List<Object?> arguments,
    T Function() answer,
  ) => _app._request(
    '$_name.$method',
    MiniAppVersions.deviceStorage,
    arguments,
    () {
      final refusal = error;
      if (refusal != null) {
        throw MiniAppStorageException(_name, refusal);
      }
      return answer();
    },
  );

  @override
  Future<void> setItem(String key, String value) {
    MiniAppLimits.checkDeviceItem(key, value);
    return _request('setItem', [key, value], () {
      items[key] = value;
    });
  }

  @override
  Future<String?> getItem(String key) =>
      _request('getItem', [key], () => items[key]);

  @override
  Future<void> removeItem(String key) => _request('removeItem', [key], () {
    items.remove(key);
  });

  @override
  Future<void> clear() => _request('clear', const [], items.clear);
}

/// The secure storage of a [FakeTelegramWebApp]: [items] in memory, and
/// [restorable] values this device lost that `restoreItem` brings back.
final class FakeTelegramSecureStorage implements TelegramSecureStorage {
  FakeTelegramSecureStorage._(this._app);

  static const String _name = 'SecureStorage';

  final FakeTelegramWebApp _app;

  /// What is stored on this device.
  final Map<String, String> items = {};

  /// What another of the user's devices could restore.
  final Map<String, String> restorable = {};

  /// When set, every call fails with a [MiniAppStorageException] of
  /// this text.
  String? error;

  Future<T> _request<T>(
    String method,
    List<Object?> arguments,
    T Function() answer,
  ) => _app._request(
    '$_name.$method',
    MiniAppVersions.secureStorage,
    arguments,
    () {
      final refusal = error;
      if (refusal != null) {
        throw MiniAppStorageException(_name, refusal);
      }
      return answer();
    },
  );

  @override
  Future<void> setItem(String key, String value) =>
      _request('setItem', [key, value], () {
        items[key] = value;
      });

  @override
  Future<TelegramSecureStorageItem> getItem(String key) => _request(
    'getItem',
    [key],
    () => TelegramSecureStorageItem(
      items[key],
      canBeRestored: !items.containsKey(key) && restorable.containsKey(key),
    ),
  );

  @override
  Future<String?> restoreItem(String key) => _request('restoreItem', [key], () {
    final value = restorable.remove(key);
    if (value != null) {
      items[key] = value;
    }
    return value;
  });

  @override
  Future<void> removeItem(String key) => _request('removeItem', [key], () {
    items.remove(key);
  });

  @override
  Future<void> clear() => _request('clear', const [], items.clear);
}
