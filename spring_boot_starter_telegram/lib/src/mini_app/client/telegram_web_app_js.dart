import 'dart:async';
import 'dart:js_interop';

import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_events.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

_JsTelegramWebApp? _current;

/// In a browser: the bridge over `globalThis.Telegram.WebApp`, made once
/// per object.
TelegramWebApp currentTelegramWebApp() {
  final webApp = _telegram?.webApp;
  if (webApp == null) {
    throw StateError(
      'Telegram.WebApp is not on this page: web/index.html must load '
      'https://telegram.org/js/telegram-web-app.js before the app',
    );
  }
  final current = _current;
  if (current != null && current._webApp.strictEquals(webApp).toDart) {
    return current;
  }
  return _current = _JsTelegramWebApp(webApp);
}

/// Whether the page has `globalThis.Telegram.WebApp`.
bool isTelegramWebAppAvailable() => _telegram?.webApp != null;

final class _JsTelegramWebApp implements TelegramWebApp {
  _JsTelegramWebApp(this._webApp);

  final _WebApp _webApp;

  final Map<String, JSFunction> _handlers = {};
  late final StreamController<MiniAppEvent> _events =
      StreamController<MiniAppEvent>.broadcast(
        onListen: _listen,
        onCancel: _cancel,
      );

  // The script opens one popup at a time and throws for a second one.
  Future<void> _popups = Future<void>.value();

  void _listen() {
    for (final name in MiniAppEvents.all) {
      final handler = (([JSAny? payload]) {
        _events.add(MiniAppEvent(name, _map(payload)));
      }).toJS;
      _handlers[name] = handler;
      _webApp.onEvent(name, handler);
    }
  }

  void _cancel() {
    _handlers.forEach((name, handler) => _webApp.offEvent(name, handler));
    _handlers.clear();
  }

  void _command(String member, String? since, void Function() call) {
    if (since != null && !isVersionAtLeast(since)) {
      return;
    }
    try {
      call();
    } on Object catch (error) {
      throw StateError('Telegram.WebApp.$member failed: $error');
    }
  }

  Future<T> _request<T>(
    String member,
    String? since,
    void Function(Completer<T> answer) send,
  ) {
    if (since != null && !isVersionAtLeast(since)) {
      return Future.error(MiniAppUnsupportedError(member, since, version));
    }
    final answer = Completer<T>();
    try {
      send(answer);
    } on Object catch (error) {
      return Future.error(StateError('Telegram.WebApp.$member failed: $error'));
    }
    return answer.future;
  }

  Future<T> _popup<T>(
    String member,
    void Function(Completer<T> answer) send,
  ) {
    if (!isVersionAtLeast(MiniAppVersions.popup)) {
      return Future.error(
        MiniAppUnsupportedError(member, MiniAppVersions.popup, version),
      );
    }
    final result = _popups.then((_) => _request(member, null, send));
    _popups = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  String get initData => _string(_webApp.initData) ?? '';

  @override
  String? get startParam => _string(_webApp.initDataUnsafe?.startParam);

  @override
  String get version => _string(_webApp.version) ?? '6.0';

  @override
  String get platform => _string(_webApp.platform) ?? 'unknown';

  @override
  MiniAppColorScheme get colorScheme =>
      MiniAppColorScheme.parse(_string(_webApp.colorScheme));

  @override
  MiniAppThemeParams get themeParams =>
      MiniAppThemeParams.fromMap(_map(_webApp.themeParams));

  @override
  bool get isActive => _bool(_webApp.isActive) ?? true;

  @override
  bool get isExpanded => _bool(_webApp.isExpanded) ?? false;

  @override
  double get viewportHeight => _number(_webApp.viewportHeight) ?? 0;

  @override
  double get viewportStableHeight => _number(_webApp.viewportStableHeight) ?? 0;

  @override
  MiniAppInsets get safeAreaInset =>
      MiniAppInsets.fromMap(_map(_webApp.safeAreaInset));

  @override
  MiniAppInsets get contentSafeAreaInset =>
      MiniAppInsets.fromMap(_map(_webApp.contentSafeAreaInset));

  @override
  int? get headerColor =>
      MiniAppThemeParams.parseColor(_string(_webApp.headerColor));

  @override
  int? get backgroundColor =>
      MiniAppThemeParams.parseColor(_string(_webApp.backgroundColor));

  @override
  int? get bottomBarColor =>
      MiniAppThemeParams.parseColor(_string(_webApp.bottomBarColor));

  @override
  bool get isClosingConfirmationEnabled =>
      _bool(_webApp.isClosingConfirmationEnabled) ?? false;

  @override
  bool get isVerticalSwipesEnabled =>
      _bool(_webApp.isVerticalSwipesEnabled) ?? true;

  @override
  bool get isFullscreen => _bool(_webApp.isFullscreen) ?? false;

  @override
  bool get isOrientationLocked => _bool(_webApp.isOrientationLocked) ?? false;

  @override
  bool isVersionAtLeast(String version) => _webApp.isVersionAtLeast(version);

  @override
  void ready() => _command('ready', null, () => _webApp.ready());

  @override
  void expand() => _command('expand', null, () => _webApp.expand());

  @override
  void close({bool returnBack = false}) => _command(
    'close',
    null,
    () => _webApp.close({if (returnBack) 'return_back': true}.jsify()),
  );

  @override
  void setHeaderColor(MiniAppColor color) {
    MiniAppLimits.checkHeaderColor(color);
    _command(
      'setHeaderColor',
      color.argb == null
          ? MiniAppVersions.colors
          : MiniAppVersions.headerRgbColor,
      () => _webApp.setHeaderColor(color.value),
    );
  }

  @override
  void setBackgroundColor(MiniAppColor color) => _command(
    'setBackgroundColor',
    MiniAppVersions.colors,
    () => _webApp.setBackgroundColor(color.value),
  );

  @override
  void setBottomBarColor(MiniAppColor color) => _command(
    'setBottomBarColor',
    MiniAppVersions.bottomBarColor,
    () => _webApp.setBottomBarColor(color.value),
  );

  @override
  void enableClosingConfirmation() => _command(
    'enableClosingConfirmation',
    MiniAppVersions.closingConfirmation,
    () => _webApp.enableClosingConfirmation(),
  );

  @override
  void disableClosingConfirmation() => _command(
    'disableClosingConfirmation',
    MiniAppVersions.closingConfirmation,
    () => _webApp.disableClosingConfirmation(),
  );

  @override
  void enableVerticalSwipes() => _command(
    'enableVerticalSwipes',
    MiniAppVersions.verticalSwipes,
    () => _webApp.enableVerticalSwipes(),
  );

  @override
  void disableVerticalSwipes() => _command(
    'disableVerticalSwipes',
    MiniAppVersions.verticalSwipes,
    () => _webApp.disableVerticalSwipes(),
  );

  @override
  void requestFullscreen() => _command(
    'requestFullscreen',
    MiniAppVersions.fullscreen,
    () => _webApp.requestFullscreen(),
  );

  @override
  void exitFullscreen() => _command(
    'exitFullscreen',
    MiniAppVersions.fullscreen,
    () => _webApp.exitFullscreen(),
  );

  @override
  void lockOrientation() => _command(
    'lockOrientation',
    MiniAppVersions.orientationLock,
    () => _webApp.lockOrientation(),
  );

  @override
  void unlockOrientation() => _command(
    'unlockOrientation',
    MiniAppVersions.orientationLock,
    () => _webApp.unlockOrientation(),
  );

  @override
  void hideKeyboard() => _command(
    'hideKeyboard',
    MiniAppVersions.hideKeyboard,
    () => _webApp.hideKeyboard(),
  );

  @override
  void sendData(String data) {
    MiniAppLimits.checkSendData(data);
    _command('sendData', null, () => _webApp.sendData(data));
  }

  @override
  void switchInlineQuery(
    String query, {
    List<MiniAppChatType> chooseChatTypes = const [],
  }) {
    MiniAppLimits.checkInlineQuery(query);
    _command(
      'switchInlineQuery',
      MiniAppVersions.switchInlineQuery,
      () => _webApp.switchInlineQuery(
        query,
        [for (final type in chooseChatTypes) type.name].jsify(),
      ),
    );
  }

  @override
  void openLink(String url, {bool tryInstantView = false}) {
    MiniAppLimits.checkLink(url);
    _command(
      'openLink',
      null,
      () => _webApp.openLink(
        url,
        {if (tryInstantView) 'try_instant_view': true}.jsify(),
      ),
    );
  }

  @override
  void openTelegramLink(String url) {
    MiniAppLimits.checkTelegramLink(url);
    _command('openTelegramLink', null, () => _webApp.openTelegramLink(url));
  }

  @override
  Future<MiniAppInvoiceStatus> openInvoice(String url) {
    MiniAppLimits.checkInvoiceUrl(url);
    return _request(
      'openInvoice',
      MiniAppVersions.invoice,
      (answer) => _webApp.openInvoice(
        url,
        (([JSAny? status]) {
          answer.complete(MiniAppInvoiceStatus.parse(_string(status)));
        }).toJS,
      ),
    );
  }

  @override
  Future<bool> shareMessage(String preparedMessageId) => _request(
    'shareMessage',
    MiniAppVersions.shareMessage,
    (answer) => _webApp.shareMessage(
      preparedMessageId,
      (([JSAny? sent]) {
        answer.complete(_bool(sent) ?? false);
      }).toJS,
    ),
  );

  @override
  Future<bool> requestWriteAccess() => _request(
    'requestWriteAccess',
    MiniAppVersions.writeAccess,
    (answer) => _webApp.requestWriteAccess(
      (([JSAny? allowed]) {
        answer.complete(_bool(allowed) ?? false);
      }).toJS,
    ),
  );

  @override
  Future<MiniAppContact> requestContact() => _request(
    'requestContact',
    MiniAppVersions.contact,
    (answer) => _webApp.requestContact(
      (([JSAny? sent, JSAny? event]) {
        final payload = _map(event);
        answer.complete(
          MiniAppContact.fromResponse(
            payload['status'] as String? ??
                ((_bool(sent) ?? false) ? 'sent' : 'cancelled'),
            payload['response'] as String?,
          ),
        );
      }).toJS,
    ),
  );

  @override
  Future<String?> showPopup(MiniAppPopupParams params) {
    MiniAppLimits.checkPopup(params);
    return _popup(
      'showPopup',
      (answer) => _webApp.showPopup(
        params.toJson().jsify(),
        (([JSAny? buttonId]) {
          answer.complete(_string(buttonId));
        }).toJS,
      ),
    );
  }

  @override
  Future<void> showAlert(String message) {
    MiniAppLimits.checkPopupMessage(message);
    return _popup<void>(
      'showAlert',
      (answer) => _webApp.showAlert(
        message,
        (() {
          answer.complete();
        }).toJS,
      ),
    );
  }

  @override
  Future<bool> showConfirm(String message) {
    MiniAppLimits.checkPopupMessage(message);
    return _popup(
      'showConfirm',
      (answer) => _webApp.showConfirm(
        message,
        (([JSAny? ok]) {
          answer.complete(_bool(ok) ?? false);
        }).toJS,
      ),
    );
  }

  @override
  late final TelegramBackButton backButton = _JsHeaderButton(
    this,
    'BackButton',
    _webApp.backButton,
    MiniAppVersions.backButton,
    MiniAppEvents.backButtonClicked,
  );

  @override
  late final TelegramSettingsButton settingsButton = _JsHeaderButton(
    this,
    'SettingsButton',
    _webApp.settingsButton,
    MiniAppVersions.settingsButton,
    MiniAppEvents.settingsButtonClicked,
  );

  @override
  late final TelegramBottomButton mainButton = _JsBottomButton(
    this,
    'main',
    _webApp.mainButton,
    null,
    MiniAppEvents.mainButtonClicked,
  );

  @override
  late final TelegramBottomButton secondaryButton = _JsBottomButton(
    this,
    'secondary',
    _webApp.secondaryButton,
    MiniAppVersions.secondaryButton,
    MiniAppEvents.secondaryButtonClicked,
  );

  @override
  late final TelegramHapticFeedback hapticFeedback = _JsHapticFeedback(
    this,
    _webApp.hapticFeedback,
  );

  @override
  late final TelegramCloudStorage cloudStorage = _JsCloudStorage(
    this,
    _webApp.cloudStorage,
  );

  @override
  late final TelegramDeviceStorage deviceStorage = _JsDeviceStorage(
    this,
    _webApp.deviceStorage,
  );

  @override
  late final TelegramSecureStorage secureStorage = _JsSecureStorage(
    this,
    _webApp.secureStorage,
  );

  @override
  Stream<MiniAppEvent> get events => _events.stream;
}

final class _JsHeaderButton
    implements TelegramBackButton, TelegramSettingsButton {
  _JsHeaderButton(
    this._app,
    this._name,
    this._button,
    this._since,
    this._event,
  );

  final _JsTelegramWebApp _app;
  final String _name;
  final _HeaderButton? _button;
  final String _since;
  final String _event;

  @override
  bool get isVisible => _bool(_button?.isVisible) ?? false;

  @override
  void show() => _app._command('$_name.show', _since, () => _button!.show());

  @override
  void hide() => _app._command('$_name.hide', _since, () => _button!.hide());

  @override
  Stream<void> get clicks => _app.on(_event);
}

final class _JsBottomButton implements TelegramBottomButton {
  _JsBottomButton(this._app, this.type, this._button, this._since, this._event);

  final _JsTelegramWebApp _app;
  final _BottomButton? _button;
  final String? _since;
  final String _event;

  @override
  final String type;

  String get _name => type == 'main' ? 'MainButton' : 'SecondaryButton';

  void _command(String method, void Function() call) =>
      _app._command('$_name.$method', _since, call);

  @override
  String get text => _string(_button?.text) ?? '';

  @override
  int? get color => MiniAppThemeParams.parseColor(_string(_button?.color));

  @override
  int? get textColor =>
      MiniAppThemeParams.parseColor(_string(_button?.textColor));

  @override
  bool get isVisible => _bool(_button?.isVisible) ?? false;

  @override
  bool get isActive => _bool(_button?.isActive) ?? true;

  @override
  bool get isProgressVisible => _bool(_button?.isProgressVisible) ?? false;

  @override
  bool get hasShineEffect => _bool(_button?.hasShineEffect) ?? false;

  @override
  MiniAppButtonPosition? get position => type == 'main'
      ? null
      : MiniAppButtonPosition.parse(_string(_button?.position));

  @override
  String? get iconCustomEmojiId {
    final id = _string(_button?.iconCustomEmojiId);
    return id == null || id.isEmpty ? null : id;
  }

  @override
  void setText(String text) => setParams(MiniAppBottomButtonParams(text: text));

  @override
  void show() => _command('show', () => _button!.show());

  @override
  void hide() => _command('hide', () => _button!.hide());

  @override
  void enable() => _command('enable', () => _button!.enable());

  @override
  void disable() => _command('disable', () => _button!.disable());

  @override
  void showProgress({bool leaveActive = false}) =>
      _command('showProgress', () => _button!.showProgress(leaveActive));

  @override
  void hideProgress() =>
      _command('hideProgress', () => _button!.hideProgress());

  @override
  void setParams(MiniAppBottomButtonParams params) {
    MiniAppLimits.checkBottomButton(params, currentIcon: iconCustomEmojiId);
    _command('setParams', () => _button!.setParams(params.toJson().jsify()));
  }

  @override
  Stream<void> get clicks => _app.on(_event);
}

final class _JsHapticFeedback implements TelegramHapticFeedback {
  _JsHapticFeedback(this._app, this._haptics);

  final _JsTelegramWebApp _app;
  final _HapticFeedback? _haptics;

  @override
  void impactOccurred(MiniAppImpactStyle style) => _app._command(
    'HapticFeedback.impactOccurred',
    MiniAppVersions.hapticFeedback,
    () => _haptics!.impactOccurred(style.name),
  );

  @override
  void notificationOccurred(MiniAppNotificationType type) => _app._command(
    'HapticFeedback.notificationOccurred',
    MiniAppVersions.hapticFeedback,
    () => _haptics!.notificationOccurred(type.name),
  );

  @override
  void selectionChanged() => _app._command(
    'HapticFeedback.selectionChanged',
    MiniAppVersions.hapticFeedback,
    () => _haptics!.selectionChanged(),
  );
}

// A storage's callback: `(error, result)`, `error` a text or null.
JSFunction _storageCallback<T>(
  Completer<T> answer,
  String storage,
  T Function(JSAny? result) convert,
) => (([JSAny? error, JSAny? result]) {
  if (error != null) {
    answer.completeError(MiniAppStorageException(storage, _text(error)));
  } else {
    answer.complete(convert(result));
  }
}).toJS;

final class _JsCloudStorage implements TelegramCloudStorage {
  _JsCloudStorage(this._app, this._storage);

  static const String _name = 'CloudStorage';

  final _JsTelegramWebApp _app;
  final _CloudStorage? _storage;

  Future<T> _request<T>(
    String method,
    void Function(_CloudStorage storage, Completer<T> answer) send,
  ) => _app._request(
    '$_name.$method',
    MiniAppVersions.cloudStorage,
    (answer) => send(_storage!, answer),
  );

  @override
  Future<void> setItem(String key, String value) {
    MiniAppLimits.checkCloudKey(key);
    MiniAppLimits.checkCloudValue(value);
    return _request<void>(
      'setItem',
      (storage, answer) => storage.setItem(
        key,
        value,
        _storageCallback<void>(answer, _name, (_) {}),
      ),
    );
  }

  @override
  Future<String?> getItem(String key) {
    MiniAppLimits.checkCloudKey(key);
    return _request(
      'getItem',
      (storage, answer) =>
          storage.getItem(key, _storageCallback(answer, _name, _string)),
    );
  }

  @override
  Future<Map<String, String>> getItems(List<String> keys) {
    keys.forEach(MiniAppLimits.checkCloudKey);
    return _request(
      'getItems',
      (storage, answer) => storage.getItems(
        keys.jsify(),
        _storageCallback(answer, _name, (result) {
          final values = _map(result);
          return {for (final key in keys) key: '${values[key] ?? ''}'};
        }),
      ),
    );
  }

  @override
  Future<void> removeItem(String key) {
    MiniAppLimits.checkCloudKey(key);
    return _request<void>(
      'removeItem',
      (storage, answer) => storage.removeItem(
        key,
        _storageCallback<void>(answer, _name, (_) {}),
      ),
    );
  }

  @override
  Future<void> removeItems(List<String> keys) {
    keys.forEach(MiniAppLimits.checkCloudKey);
    return _request<void>(
      'removeItems',
      (storage, answer) => storage.removeItems(
        keys.jsify(),
        _storageCallback<void>(answer, _name, (_) {}),
      ),
    );
  }

  @override
  Future<List<String>> getKeys() => _request(
    'getKeys',
    (storage, answer) => storage.getKeys(
      _storageCallback(answer, _name, (result) {
        final keys = result.dartify();
        return keys is List ? [for (final key in keys) '$key'] : <String>[];
      }),
    ),
  );
}

final class _JsDeviceStorage implements TelegramDeviceStorage {
  _JsDeviceStorage(this._app, this._storage);

  static const String _name = 'DeviceStorage';

  final _JsTelegramWebApp _app;
  final _DeviceStorage? _storage;

  Future<T> _request<T>(
    String method,
    void Function(_DeviceStorage storage, Completer<T> answer) send,
  ) => _app._request(
    '$_name.$method',
    MiniAppVersions.deviceStorage,
    (answer) => send(_storage!, answer),
  );

  @override
  Future<void> setItem(String key, String value) {
    MiniAppLimits.checkDeviceItem(key, value);
    return _request<void>(
      'setItem',
      (storage, answer) => storage.setItem(
        key,
        value,
        _storageCallback<void>(answer, _name, (_) {}),
      ),
    );
  }

  @override
  Future<String?> getItem(String key) => _request(
    'getItem',
    (storage, answer) =>
        storage.getItem(key, _storageCallback(answer, _name, _string)),
  );

  @override
  Future<void> removeItem(String key) => _request<void>(
    'removeItem',
    (storage, answer) => storage.removeItem(
      key,
      _storageCallback<void>(answer, _name, (_) {}),
    ),
  );

  @override
  Future<void> clear() => _request<void>(
    'clear',
    (storage, answer) =>
        storage.clear(_storageCallback<void>(answer, _name, (_) {})),
  );
}

final class _JsSecureStorage implements TelegramSecureStorage {
  _JsSecureStorage(this._app, this._storage);

  static const String _name = 'SecureStorage';

  final _JsTelegramWebApp _app;
  final _SecureStorage? _storage;

  Future<T> _request<T>(
    String method,
    void Function(_SecureStorage storage, Completer<T> answer) send,
  ) => _app._request(
    '$_name.$method',
    MiniAppVersions.secureStorage,
    (answer) => send(_storage!, answer),
  );

  @override
  Future<void> setItem(String key, String value) => _request<void>(
    'setItem',
    (storage, answer) => storage.setItem(
      key,
      value,
      _storageCallback<void>(answer, _name, (_) {}),
    ),
  );

  @override
  Future<TelegramSecureStorageItem> getItem(String key) => _request(
    'getItem',
    (storage, answer) => storage.getItem(
      key,
      (([JSAny? error, JSAny? value, JSAny? canRestore]) {
        if (error != null) {
          answer.completeError(MiniAppStorageException(_name, _text(error)));
        } else {
          answer.complete(
            TelegramSecureStorageItem(
              _string(value),
              canBeRestored: _bool(canRestore) ?? false,
            ),
          );
        }
      }).toJS,
    ),
  );

  @override
  Future<String?> restoreItem(String key) => _request(
    'restoreItem',
    (storage, answer) =>
        storage.restoreItem(key, _storageCallback(answer, _name, _string)),
  );

  @override
  Future<void> removeItem(String key) => _request<void>(
    'removeItem',
    (storage, answer) => storage.removeItem(
      key,
      _storageCallback<void>(answer, _name, (_) {}),
    ),
  );

  @override
  Future<void> clear() => _request<void>(
    'clear',
    (storage, answer) =>
        storage.clear(_storageCallback<void>(answer, _name, (_) {})),
  );
}

String? _string(JSAny? value) =>
    value != null && value.isA<JSString>() ? (value as JSString).toDart : null;

bool? _bool(JSAny? value) => value != null && value.isA<JSBoolean>()
    ? (value as JSBoolean).toDart
    : null;

double? _number(JSAny? value) => value != null && value.isA<JSNumber>()
    ? (value as JSNumber).toDartDouble
    : null;

String _text(JSAny value) => '${value.dartify()}';

Map<String, Object?> _map(JSAny? value) {
  final dart = value.dartify();
  if (dart is! Map) {
    return const {};
  }
  return {for (final MapEntry(:key, :value) in dart.entries) '$key': value};
}

@JS('Telegram')
external _Telegram? get _telegram;

extension type _Telegram._(JSObject _) implements JSObject {
  @JS('WebApp')
  external _WebApp? get webApp;
}

extension type _InitDataUnsafe._(JSObject _) implements JSObject {
  @JS('start_param')
  external JSAny? get startParam;
}

extension type _WebApp._(JSObject _) implements JSObject {
  external JSAny? get initData;
  external _InitDataUnsafe? get initDataUnsafe;
  external JSAny? get version;
  external JSAny? get platform;
  external JSAny? get colorScheme;
  external JSAny? get themeParams;
  external JSAny? get isActive;
  external JSAny? get isExpanded;
  external JSAny? get viewportHeight;
  external JSAny? get viewportStableHeight;
  external JSAny? get safeAreaInset;
  external JSAny? get contentSafeAreaInset;
  external JSAny? get headerColor;
  external JSAny? get backgroundColor;
  external JSAny? get bottomBarColor;
  external JSAny? get isClosingConfirmationEnabled;
  external JSAny? get isVerticalSwipesEnabled;
  external JSAny? get isFullscreen;
  external JSAny? get isOrientationLocked;

  @JS('BackButton')
  external _HeaderButton? get backButton;

  @JS('SettingsButton')
  external _HeaderButton? get settingsButton;

  @JS('MainButton')
  external _BottomButton? get mainButton;

  @JS('SecondaryButton')
  external _BottomButton? get secondaryButton;

  @JS('HapticFeedback')
  external _HapticFeedback? get hapticFeedback;

  @JS('CloudStorage')
  external _CloudStorage? get cloudStorage;

  @JS('DeviceStorage')
  external _DeviceStorage? get deviceStorage;

  @JS('SecureStorage')
  external _SecureStorage? get secureStorage;

  external bool isVersionAtLeast(String version);
  external void ready();
  external void expand();
  external void close(JSAny? options);
  external void setHeaderColor(String color);
  external void setBackgroundColor(String color);
  external void setBottomBarColor(String color);
  external void enableClosingConfirmation();
  external void disableClosingConfirmation();
  external void enableVerticalSwipes();
  external void disableVerticalSwipes();
  external void requestFullscreen();
  external void exitFullscreen();
  external void lockOrientation();
  external void unlockOrientation();
  external void hideKeyboard();
  external void sendData(String data);
  external void switchInlineQuery(String query, JSAny? chooseChatTypes);
  external void openLink(String url, JSAny? options);
  external void openTelegramLink(String url);
  external void openInvoice(String url, JSFunction callback);
  external void shareMessage(String id, JSFunction callback);
  external void requestWriteAccess(JSFunction callback);
  external void requestContact(JSFunction callback);
  external void showPopup(JSAny? params, JSFunction callback);
  external void showAlert(String message, JSFunction callback);
  external void showConfirm(String message, JSFunction callback);
  external void onEvent(String eventType, JSFunction callback);
  external void offEvent(String eventType, JSFunction callback);
}

extension type _HeaderButton._(JSObject _) implements JSObject {
  external JSAny? get isVisible;
  external void show();
  external void hide();
}

extension type _BottomButton._(JSObject _) implements JSObject {
  external JSAny? get text;
  external JSAny? get color;
  external JSAny? get textColor;
  external JSAny? get isVisible;
  external JSAny? get isActive;
  external JSAny? get isProgressVisible;
  external JSAny? get hasShineEffect;
  external JSAny? get position;
  external JSAny? get iconCustomEmojiId;
  external void show();
  external void hide();
  external void enable();
  external void disable();
  external void showProgress(bool leaveActive);
  external void hideProgress();
  external void setParams(JSAny? params);
}

extension type _HapticFeedback._(JSObject _) implements JSObject {
  external void impactOccurred(String style);
  external void notificationOccurred(String type);
  external void selectionChanged();
}

extension type _CloudStorage._(JSObject _) implements JSObject {
  external void setItem(String key, String value, JSFunction callback);
  external void getItem(String key, JSFunction callback);
  external void getItems(JSAny? keys, JSFunction callback);
  external void removeItem(String key, JSFunction callback);
  external void removeItems(JSAny? keys, JSFunction callback);
  external void getKeys(JSFunction callback);
}

extension type _DeviceStorage._(JSObject _) implements JSObject {
  external void setItem(String key, String value, JSFunction callback);
  external void getItem(String key, JSFunction callback);
  external void removeItem(String key, JSFunction callback);
  external void clear(JSFunction callback);
}

extension type _SecureStorage._(JSObject _) implements JSObject {
  external void setItem(String key, String value, JSFunction callback);
  external void getItem(String key, JSFunction callback);
  external void restoreItem(String key, JSFunction callback);
  external void removeItem(String key, JSFunction callback);
  external void clear(JSFunction callback);
}
