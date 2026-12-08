import 'dart:convert';

import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';

/// The Bot API versions the members of `Telegram.WebApp` appeared in, as
/// Telegram's script checks them, and the comparison it uses.
///
/// A member the user's Telegram app is too old for never reaches the
/// script: a command (a method returning nothing) does nothing, a method
/// that answers (a `Future`) fails with [MiniAppUnsupportedError].
///
/// ```dart
/// if (app.isVersionAtLeast(MiniAppVersions.fullscreen)) {
///   app.requestFullscreen();
/// }
/// ```
abstract final class MiniAppVersions {
  /// `BackButton`.
  static const String backButton = '6.1';

  /// `HapticFeedback`.
  static const String hapticFeedback = '6.1';

  /// `setHeaderColor` (with a theme key) and `setBackgroundColor`.
  static const String colors = '6.1';

  /// `openInvoice`.
  static const String invoice = '6.1';

  /// `showPopup`, `showAlert` and `showConfirm`.
  static const String popup = '6.2';

  /// `enableClosingConfirmation` and `disableClosingConfirmation`.
  static const String closingConfirmation = '6.2';

  /// `switchInlineQuery`.
  static const String switchInlineQuery = '6.6';

  /// `setHeaderColor` with an RGB color.
  static const String headerRgbColor = '6.9';

  /// `requestWriteAccess`.
  static const String writeAccess = '6.9';

  /// `requestContact`.
  static const String contact = '6.9';

  /// `CloudStorage`.
  static const String cloudStorage = '6.9';

  /// `SettingsButton` (Bot API 7.0, which Telegram's script still calls
  /// 6.10).
  static const String settingsButton = '6.10';

  /// `enableVerticalSwipes` and `disableVerticalSwipes`.
  static const String verticalSwipes = '7.7';

  /// `setBottomBarColor`.
  static const String bottomBarColor = '7.10';

  /// `SecondaryButton`.
  static const String secondaryButton = '7.10';

  /// `requestFullscreen` and `exitFullscreen`.
  static const String fullscreen = '8.0';

  /// `lockOrientation` and `unlockOrientation`.
  static const String orientationLock = '8.0';

  /// `shareMessage`.
  static const String shareMessage = '8.0';

  /// `DeviceStorage`.
  static const String deviceStorage = '9.0';

  /// `SecureStorage`.
  static const String secureStorage = '9.0';

  /// `hideKeyboard`.
  static const String hideKeyboard = '9.1';

  /// Compares two versions as Telegram's script does: numbers between
  /// the dots, a missing or non-numeric part read as `0`. Negative when
  /// [a] is older than [b], `0` when equal, positive when newer.
  ///
  /// ```dart
  /// MiniAppVersions.compare('6.10', '6.9'); // > 0
  /// MiniAppVersions.compare('7.0', '7');    // 0
  /// ```
  static int compare(String a, String b) {
    final left = a.trim().split('.');
    final right = b.trim().split('.');
    final length = left.length > right.length ? left.length : right.length;
    for (var index = 0; index < length; index++) {
      final x = index < left.length ? _number(left[index]) : 0;
      final y = index < right.length ? _number(right[index]) : 0;
      if (x != y) {
        return x > y ? 1 : -1;
      }
    }
    return 0;
  }

  static int _number(String part) =>
      int.tryParse(RegExp(r'^\d+').stringMatch(part.trim()) ?? '') ?? 0;
}

/// Telegram's limits on what a Mini App gives its methods, checked before
/// the call: a value past one throws an [ArgumentError] instead of
/// reaching Telegram's script, which would throw a JavaScript error.
///
/// ```dart
/// MiniAppLimits.checkSendData(payload); // throws past 4096 bytes
/// ```
abstract final class MiniAppLimits {
  /// The longest popup title.
  static const int popupTitleMaxLength = 64;

  /// The longest popup message.
  static const int popupMessageMaxLength = 256;

  /// The most buttons of a popup.
  static const int popupMaxButtons = 3;

  /// The longest id and text of a popup's button.
  static const int popupButtonMaxLength = 64;

  /// The most bytes (UTF-8) `sendData` takes.
  static const int sendDataMaxBytes = 4096;

  /// The longest query of `switchInlineQuery`.
  static const int inlineQueryMaxLength = 256;

  /// The longest text of the main or secondary button.
  static const int bottomButtonTextMaxLength = 64;

  /// The longest key of `CloudStorage`.
  static const int cloudKeyMaxLength = 128;

  /// The longest value of `CloudStorage`.
  static const int cloudValueMaxLength = 4096;

  /// The most items `CloudStorage` keeps for a bot and a user.
  static const int cloudMaxItems = 1024;

  /// The most bytes `DeviceStorage` keeps for a bot (keys and values,
  /// UTF-8).
  static const int deviceStorageMaxBytes = 5 * 1024 * 1024;

  /// The most items `SecureStorage` keeps for a bot.
  static const int secureStorageMaxItems = 10;

  static final RegExp _cloudKey = RegExp(r'^[A-Za-z0-9_-]+$');
  static final RegExp _customEmojiId = RegExp(r'^[0-9]{10,20}$');

  /// Checks [params] as `showPopup` does: the title up to 64 characters,
  /// the message 1 to 256 (both trimmed), 1 to 3 buttons, each id up to
  /// 64 and each needed text 1 to 64.
  static void checkPopup(MiniAppPopupParams params) {
    final title = params.title?.trim() ?? '';
    if (title.length > popupTitleMaxLength) {
      throw ArgumentError.value(
        params.title,
        'title',
        'A popup title has at most $popupTitleMaxLength characters',
      );
    }
    checkPopupMessage(params.message);
    final buttons = params.buttons;
    if (buttons.isEmpty || buttons.length > popupMaxButtons) {
      throw ArgumentError.value(
        buttons.length,
        'buttons',
        'A popup has 1 to $popupMaxButtons buttons',
      );
    }
    for (final button in buttons) {
      if (button.id.length > popupButtonMaxLength) {
        throw ArgumentError.value(
          button.id,
          'id',
          'A popup button id has at most $popupButtonMaxLength characters',
        );
      }
      final text = button.text?.trim() ?? '';
      if (button.type.hasText &&
          (text.isEmpty || text.length > popupButtonMaxLength)) {
        throw ArgumentError.value(
          button.text,
          'text',
          'A ${button.type.value} popup button has a text of 1 to '
              '$popupButtonMaxLength characters',
        );
      }
    }
  }

  /// Checks a popup's [message]: 1 to 256 characters, trimmed.
  static void checkPopupMessage(String message) {
    final length = message.trim().length;
    if (length == 0 || length > popupMessageMaxLength) {
      throw ArgumentError.value(
        message,
        'message',
        'A popup message has 1 to $popupMessageMaxLength characters',
      );
    }
  }

  /// Checks `sendData`'s [data]: 1 to 4096 bytes in UTF-8.
  static void checkSendData(String data) {
    final bytes = utf8.encode(data).length;
    if (bytes == 0 || bytes > sendDataMaxBytes) {
      throw ArgumentError.value(
        '$bytes bytes',
        'data',
        'sendData takes 1 to $sendDataMaxBytes bytes',
      );
    }
  }

  /// Checks `switchInlineQuery`'s [query]: up to 256 characters.
  static void checkInlineQuery(String query) {
    if (query.length > inlineQueryMaxLength) {
      throw ArgumentError.value(
        query,
        'query',
        'An inline query has at most $inlineQueryMaxLength characters',
      );
    }
  }

  /// Checks `openLink`'s [url]: `http` or `https`.
  static void checkLink(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ArgumentError.value(url, 'url', 'openLink takes http(s) links');
    }
  }

  /// Checks `openTelegramLink`'s [url]: `http` or `https` on `t.me` or
  /// `telegram.me`.
  static void checkTelegramLink(String url) {
    if (!_isTelegramLink(Uri.tryParse(url))) {
      throw ArgumentError.value(
        url,
        'url',
        'openTelegramLink takes https://t.me/ links',
      );
    }
  }

  /// Checks `openInvoice`'s [url]: `https://t.me/$<slug>` or
  /// `https://t.me/invoice/<slug>` (`createInvoiceLink`'s links).
  static void checkInvoiceUrl(String url) {
    final uri = Uri.tryParse(url);
    if (!_isTelegramLink(uri) ||
        !RegExp(r'^/(\$|invoice/)[A-Za-z0-9\-_=]+$').hasMatch(uri!.path)) {
      throw ArgumentError.value(
        url,
        'url',
        'openInvoice takes the links of createInvoiceLink',
      );
    }
  }

  static bool _isTelegramLink(Uri? uri) =>
      uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      (uri.host == 't.me' || uri.host == 'telegram.me');

  /// Checks `setHeaderColor`'s [color]: an RGB color, the background or
  /// the secondary background (not the bottom bar's).
  static void checkHeaderColor(MiniAppColor color) {
    if (color == MiniAppColor.bottomBarBackground) {
      throw ArgumentError.value(
        color.value,
        'color',
        'The header takes an RGB color, background or secondaryBackground',
      );
    }
  }

  /// Checks the main or secondary button's [params]: a text of 1 to 64
  /// characters (empty with an icon), an icon of 10 to 20 digits.
  static void checkBottomButton(
    MiniAppBottomButtonParams params, {
    String? currentIcon,
  }) {
    final icon = params.iconCustomEmojiId;
    if (icon != null && icon.isNotEmpty && !_customEmojiId.hasMatch(icon)) {
      throw ArgumentError.value(
        icon,
        'iconCustomEmojiId',
        'A custom emoji id has 10 to 20 digits',
      );
    }
    final text = params.text?.trim();
    final hasIcon = (icon ?? currentIcon ?? '').isNotEmpty;
    if (text != null &&
        ((text.isEmpty && !hasIcon) ||
            text.length > bottomButtonTextMaxLength)) {
      throw ArgumentError.value(
        params.text,
        'text',
        'A button text has 1 to $bottomButtonTextMaxLength characters',
      );
    }
  }

  /// Checks a `CloudStorage` [key]: 1 to 128 characters of
  /// `A-Za-z0-9_-`.
  static void checkCloudKey(String key) {
    if (key.isEmpty ||
        key.length > cloudKeyMaxLength ||
        !_cloudKey.hasMatch(key)) {
      throw ArgumentError.value(
        key,
        'key',
        'A CloudStorage key has 1 to $cloudKeyMaxLength characters of '
            'A-Z, a-z, 0-9, _ and -',
      );
    }
  }

  /// Checks a `CloudStorage` [value]: up to 4096 characters.
  static void checkCloudValue(String value) {
    if (value.length > cloudValueMaxLength) {
      throw ArgumentError.value(
        '${value.length} characters',
        'value',
        'A CloudStorage value has at most $cloudValueMaxLength characters',
      );
    }
  }

  /// The bytes a `DeviceStorage` item takes: its key and value in UTF-8.
  static int deviceItemBytes(String key, String value) =>
      utf8.encode(key).length + utf8.encode(value).length;

  /// Checks a `DeviceStorage` item alone: no more than the whole storage.
  static void checkDeviceItem(String key, String value) {
    final bytes = deviceItemBytes(key, value);
    if (bytes > deviceStorageMaxBytes) {
      throw ArgumentError.value(
        '$bytes bytes',
        'value',
        'DeviceStorage keeps at most $deviceStorageMaxBytes bytes',
      );
    }
  }
}
