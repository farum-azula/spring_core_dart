import 'dart:convert';

/// The color scheme of the Telegram app the Mini App is opened in
/// (`Telegram.WebApp.colorScheme`).
///
/// ```dart
/// final dark = app.colorScheme == MiniAppColorScheme.dark;
/// ```
enum MiniAppColorScheme {
  /// A light theme.
  light,

  /// A dark theme.
  dark;

  /// The scheme Telegram names [value]; [light] for anything else.
  static MiniAppColorScheme parse(String? value) =>
      value == 'dark' ? dark : light;
}

/// The colors of the user's Telegram theme (`Telegram.WebApp.themeParams`):
/// the 15 keys of the Bot API as ARGB colors (`0xFFRRGGBB`), `null` for a
/// key the client did not send, and the [raw] values as Telegram gave
/// them.
///
/// ```dart
/// final theme = MiniAppThemeParams.fromMap({'bg_color': '#17212b'});
/// theme.bgColor;   // 0xFF17212B
/// theme.textColor; // null
/// ```
final class MiniAppThemeParams {
  /// Theme params with the given colors (ARGB) and [raw] values.
  const MiniAppThemeParams({
    this.bgColor,
    this.textColor,
    this.hintColor,
    this.linkColor,
    this.buttonColor,
    this.buttonTextColor,
    this.secondaryBgColor,
    this.headerBgColor,
    this.bottomBarBgColor,
    this.accentTextColor,
    this.sectionBgColor,
    this.sectionHeaderTextColor,
    this.sectionSeparatorColor,
    this.subtitleTextColor,
    this.destructiveTextColor,
    this.raw = const {},
  });

  /// The theme params of Telegram's object: each key's `#RRGGBB` (or
  /// `#RGB`) value parsed by [parseColor]; other values are kept in [raw]
  /// only.
  factory MiniAppThemeParams.fromMap(Map<String, Object?> map) {
    final raw = <String, String>{
      for (final MapEntry(:key, :value) in map.entries)
        if (value is String) key: value,
    };
    int? color(String key) => parseColor(raw[key]);
    return MiniAppThemeParams(
      bgColor: color('bg_color'),
      textColor: color('text_color'),
      hintColor: color('hint_color'),
      linkColor: color('link_color'),
      buttonColor: color('button_color'),
      buttonTextColor: color('button_text_color'),
      secondaryBgColor: color('secondary_bg_color'),
      headerBgColor: color('header_bg_color'),
      bottomBarBgColor: color('bottom_bar_bg_color'),
      accentTextColor: color('accent_text_color'),
      sectionBgColor: color('section_bg_color'),
      sectionHeaderTextColor: color('section_header_text_color'),
      sectionSeparatorColor: color('section_separator_color'),
      subtitleTextColor: color('subtitle_text_color'),
      destructiveTextColor: color('destructive_text_color'),
      raw: Map.unmodifiable(raw),
    );
  }

  /// The ARGB color of a CSS hex color: `#RRGGBB` or `#RGB`, any case,
  /// surrounding spaces ignored, opaque; `null` for anything else.
  ///
  /// ```dart
  /// MiniAppThemeParams.parseColor('#2481cc'); // 0xFF2481CC
  /// MiniAppThemeParams.parseColor('#fff');    // 0xFFFFFFFF
  /// ```
  static int? parseColor(String? value) {
    final match = _hexColor.firstMatch(value?.trim() ?? '');
    if (match == null) {
      return null;
    }
    var digits = match[1]!;
    if (digits.length == 3) {
      digits = [for (final digit in digits.split('')) '$digit$digit'].join();
    }
    return 0xFF000000 | int.parse(digits, radix: 16);
  }

  static final RegExp _hexColor = RegExp(
    r'^#([0-9a-fA-F]{6}|[0-9a-fA-F]{3})$',
  );

  /// `bg_color`: the background.
  final int? bgColor;

  /// `text_color`: the main text.
  final int? textColor;

  /// `hint_color`: hints.
  final int? hintColor;

  /// `link_color`: links.
  final int? linkColor;

  /// `button_color`: buttons.
  final int? buttonColor;

  /// `button_text_color`: the text of buttons.
  final int? buttonTextColor;

  /// `secondary_bg_color`: the secondary background.
  final int? secondaryBgColor;

  /// `header_bg_color`: the header's background (Bot API 7.0).
  final int? headerBgColor;

  /// `bottom_bar_bg_color`: the bottom bar's background (Bot API 7.10).
  final int? bottomBarBgColor;

  /// `accent_text_color`: accented text (Bot API 7.0).
  final int? accentTextColor;

  /// `section_bg_color`: the background of a section (Bot API 7.0).
  final int? sectionBgColor;

  /// `section_header_text_color`: the header of a section (Bot API 7.0).
  final int? sectionHeaderTextColor;

  /// `section_separator_color`: separators of sections (Bot API 7.6).
  final int? sectionSeparatorColor;

  /// `subtitle_text_color`: subtitles (Bot API 7.0).
  final int? subtitleTextColor;

  /// `destructive_text_color`: destructive actions (Bot API 7.0).
  final int? destructiveTextColor;

  /// Every key of Telegram's object with a text value, as given.
  final Map<String, String> raw;

  List<int?> get _colors => [
    bgColor,
    textColor,
    hintColor,
    linkColor,
    buttonColor,
    buttonTextColor,
    secondaryBgColor,
    headerBgColor,
    bottomBarBgColor,
    accentTextColor,
    sectionBgColor,
    sectionHeaderTextColor,
    sectionSeparatorColor,
    subtitleTextColor,
    destructiveTextColor,
  ];

  @override
  bool operator ==(Object other) {
    if (other is! MiniAppThemeParams || other.raw.length != raw.length) {
      return false;
    }
    final colors = _colors;
    final otherColors = other._colors;
    for (var index = 0; index < colors.length; index++) {
      if (colors[index] != otherColors[index]) {
        return false;
      }
    }
    return raw.entries.every((entry) => other.raw[entry.key] == entry.value);
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(_colors),
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in raw.entries) Object.hash(key, value),
    ]),
  );

  @override
  String toString() => 'MiniAppThemeParams($raw)';
}

/// Insets in logical pixels (`Telegram.WebApp.safeAreaInset` and
/// `contentSafeAreaInset`, Bot API 8.0).
///
/// ```dart
/// final top = app.contentSafeAreaInset.top + app.safeAreaInset.top;
/// ```
final class MiniAppInsets {
  /// Insets of the given sides.
  const MiniAppInsets({
    this.top = 0,
    this.bottom = 0,
    this.left = 0,
    this.right = 0,
  });

  /// The insets of Telegram's object; a missing side is `0`.
  factory MiniAppInsets.fromMap(Map<String, Object?> map) {
    double side(String name) => switch (map[name]) {
      final num value => value.toDouble(),
      _ => 0,
    };
    return MiniAppInsets(
      top: side('top'),
      bottom: side('bottom'),
      left: side('left'),
      right: side('right'),
    );
  }

  /// No insets.
  static const MiniAppInsets zero = MiniAppInsets();

  /// The top inset.
  final double top;

  /// The bottom inset.
  final double bottom;

  /// The left inset.
  final double left;

  /// The right inset.
  final double right;

  @override
  bool operator ==(Object other) =>
      other is MiniAppInsets &&
      other.top == top &&
      other.bottom == bottom &&
      other.left == left &&
      other.right == right;

  @override
  int get hashCode => Object.hash(top, bottom, left, right);

  @override
  String toString() =>
      'MiniAppInsets(top: $top, bottom: $bottom, left: $left, right: $right)';
}

/// A color given to the header, the background or the bottom bar: an RGB
/// color, or a key of the theme that Telegram keeps in step with the
/// theme.
///
/// ```dart
/// app.setHeaderColor(const MiniAppColor.rgb(0xFF17212B));
/// app.setBottomBarColor(MiniAppColor.secondaryBackground);
/// ```
final class MiniAppColor {
  /// The opaque color [argb] (its alpha is ignored).
  const MiniAppColor.rgb(int this.argb) : themeKey = null;

  const MiniAppColor._key(String this.themeKey) : argb = null;

  /// The theme's `bg_color`.
  static const MiniAppColor background = MiniAppColor._key('bg_color');

  /// The theme's `secondary_bg_color`.
  static const MiniAppColor secondaryBackground = MiniAppColor._key(
    'secondary_bg_color',
  );

  /// The theme's `bottom_bar_bg_color` (background and bottom bar only).
  static const MiniAppColor bottomBarBackground = MiniAppColor._key(
    'bottom_bar_bg_color',
  );

  /// The RGB color; `null` for a theme key.
  final int? argb;

  /// The key of the theme; `null` for an RGB color.
  final String? themeKey;

  /// What Telegram's method takes: the key, or `#rrggbb`.
  String get value => themeKey ?? hex(argb!);

  /// [argb] as `#rrggbb`.
  ///
  /// ```dart
  /// MiniAppColor.hex(0xFF2481CC); // '#2481cc'
  /// ```
  static String hex(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  bool operator ==(Object other) =>
      other is MiniAppColor && other.argb == argb && other.themeKey == themeKey;

  @override
  int get hashCode => Object.hash(argb, themeKey);

  @override
  String toString() => 'MiniAppColor($value)';
}

/// The kind of a popup's button (`PopupButton.type`).
enum MiniAppPopupButtonType {
  /// Telegram's `default`: a button with the given text.
  normal('default'),

  /// "OK", in the user's language.
  ok('ok'),

  /// "Close", in the user's language.
  close('close'),

  /// "Cancel", in the user's language.
  cancel('cancel'),

  /// A destructive action with the given text (shown in red).
  destructive('destructive');

  MiniAppPopupButtonType(this.value);

  /// The type as Telegram names it.
  final String value;

  /// Whether the button needs a text (the others are named by Telegram).
  bool get hasText => this == normal || this == destructive;
}

/// A button of a popup (`PopupButton`): [id] comes back when it is
/// pressed.
///
/// ```dart
/// const MiniAppPopupButton('later', 'Remind me later');
/// const MiniAppPopupButton.destructive('delete', 'Delete');
/// const MiniAppPopupButton.cancel();
/// ```
final class MiniAppPopupButton {
  /// A button labelled [text] (1 to 64 characters) answering [id] (up to
  /// 64 characters).
  const MiniAppPopupButton(this.id, String this.text)
    : type = MiniAppPopupButtonType.normal;

  /// A destructive button (shown in red) labelled [text].
  const MiniAppPopupButton.destructive(this.id, String this.text)
    : type = MiniAppPopupButtonType.destructive;

  /// An "OK" button.
  const MiniAppPopupButton.ok([this.id = 'ok'])
    : text = null,
      type = MiniAppPopupButtonType.ok;

  /// A "Close" button.
  const MiniAppPopupButton.close([this.id = ''])
    : text = null,
      type = MiniAppPopupButtonType.close;

  /// A "Cancel" button.
  const MiniAppPopupButton.cancel([this.id = 'cancel'])
    : text = null,
      type = MiniAppPopupButtonType.cancel;

  /// What the popup's future completes with when this button is pressed.
  final String id;

  /// The label; `null` for the types Telegram names itself.
  final String? text;

  /// The kind of button.
  final MiniAppPopupButtonType type;

  /// The button as Telegram's method takes it.
  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.value,
    if (text != null) 'text': text,
  };

  @override
  String toString() => 'MiniAppPopupButton(${toJson()})';
}

/// What a popup shows (`PopupParams`): [message] (1 to 256 characters),
/// an optional [title] (up to 64) and 1 to 3 [buttons].
///
/// ```dart
/// const MiniAppPopupParams(
///   title: 'Delete the note?',
///   message: 'It cannot be restored.',
///   buttons: [
///     MiniAppPopupButton.destructive('delete', 'Delete'),
///     MiniAppPopupButton.cancel(),
///   ],
/// );
/// ```
final class MiniAppPopupParams {
  /// A popup of [message] with [title] and [buttons] (a "Close" button
  /// by default).
  const MiniAppPopupParams({
    required this.message,
    this.title,
    this.buttons = const [MiniAppPopupButton.close()],
  });

  /// The title; none when `null` or empty.
  final String? title;

  /// The message.
  final String message;

  /// The buttons.
  final List<MiniAppPopupButton> buttons;

  /// The params as Telegram's method takes them.
  Map<String, Object?> toJson() => {
    if (title != null && title!.isNotEmpty) 'title': title,
    'message': message,
    'buttons': [for (final button in buttons) button.toJson()],
  };

  @override
  String toString() => 'MiniAppPopupParams(${toJson()})';
}

/// How an invoice opened by `openInvoice` was closed (the `invoiceClosed`
/// event's `status`).
///
/// The bot learns of a payment from its `successful_payment` update;
/// this status is what the app shows meanwhile.
enum MiniAppInvoiceStatus {
  /// Paid.
  paid,

  /// Closed by the user without paying.
  cancelled,

  /// The payment failed.
  failed,

  /// The payment is being processed.
  pending;

  /// The status Telegram names [value]. A status newer than this enum
  /// reads as [failed]: as far as the app knows, it was not paid.
  static MiniAppInvoiceStatus parse(String? value) => switch (value) {
    'paid' => paid,
    'cancelled' => cancelled,
    'pending' => pending,
    _ => failed,
  };
}

/// What an invoice's closing reported (the `invoiceClosed` event).
final class MiniAppInvoiceClosed {
  /// The invoice of [url] closed with [status].
  const MiniAppInvoiceClosed(this.url, this.status);

  /// The invoice's link, as given to `openInvoice`.
  final String url;

  /// How it was closed.
  final MiniAppInvoiceStatus status;

  @override
  String toString() => 'MiniAppInvoiceClosed($url, ${status.name})';
}

/// What `requestContact` answered: whether the user shared the phone
/// number, and the contact.
///
/// [response] is Telegram's signed answer (a query string with `contact`,
/// `auth_date` and `hash`): send it to the bot's server to trust the
/// number; the parsed fields are untrusted, as `initDataUnsafe` is.
///
/// ```dart
/// final contact = await app.requestContact();
/// if (contact.isShared) {
///   await api.savePhone(contact.response!);
/// }
/// ```
final class MiniAppContact {
  /// A contact answer of [status] with Telegram's [response].
  const MiniAppContact({
    required this.status,
    this.response,
    this.userId,
    this.phoneNumber,
    this.firstName,
    this.lastName,
  });

  /// The answer of a declined request.
  const MiniAppContact.cancelled() : this(status: 'cancelled');

  /// A shared contact, as Telegram's signed [response] would carry it
  /// (the fake's answer; `hash` is not a real signature).
  factory MiniAppContact.shared({
    required String phoneNumber,
    required String firstName,
    int? userId,
    String? lastName,
  }) {
    final contact = jsonEncode({
      'user_id': ?userId,
      'phone_number': phoneNumber,
      'first_name': firstName,
      'last_name': ?lastName,
    });
    return MiniAppContact.fromResponse(
      'sent',
      'contact=${Uri.encodeQueryComponent(contact)}&auth_date=0&hash=fake',
    );
  }

  /// The answer of [status] (`sent` or `cancelled`) with Telegram's raw
  /// [response], whose `contact` JSON gives the fields.
  factory MiniAppContact.fromResponse(String? status, String? response) {
    var contact = const <String, Object?>{};
    if (response != null && response.isNotEmpty) {
      try {
        final value = Uri.splitQueryString(response)['contact'];
        if (value != null) {
          contact = (jsonDecode(value) as Map).cast<String, Object?>();
        }
      } on FormatException {
        contact = const {};
      }
    }
    return MiniAppContact(
      status: status ?? 'cancelled',
      response: response == null || response.isEmpty ? null : response,
      userId: switch (contact['user_id']) {
        final num id => id.toInt(),
        _ => null,
      },
      phoneNumber: contact['phone_number'] as String?,
      firstName: contact['first_name'] as String?,
      lastName: contact['last_name'] as String?,
    );
  }

  /// Telegram's status: `sent` or `cancelled`.
  final String status;

  /// Telegram's signed answer, for the server to verify.
  final String? response;

  /// The user's id (untrusted).
  final int? userId;

  /// The phone number (untrusted).
  final String? phoneNumber;

  /// The first name (untrusted).
  final String? firstName;

  /// The last name (untrusted).
  final String? lastName;

  /// Whether the user shared the number.
  bool get isShared => status == 'sent';

  @override
  String toString() => 'MiniAppContact($status, $phoneNumber)';
}

/// A kind of chat `switchInlineQuery` lets the user choose.
enum MiniAppChatType {
  /// Private chats with users.
  users,

  /// Private chats with bots.
  bots,

  /// Groups and supergroups.
  groups,

  /// Channels.
  channels,
}

/// The strength of a haptic impact (`HapticFeedback.impactOccurred`).
enum MiniAppImpactStyle {
  /// A light impact.
  light,

  /// A medium impact.
  medium,

  /// A heavy impact.
  heavy,

  /// A rigid impact.
  rigid,

  /// A soft impact.
  soft,
}

/// The kind of a haptic notification
/// (`HapticFeedback.notificationOccurred`).
enum MiniAppNotificationType {
  /// A task failed.
  error,

  /// A task succeeded.
  success,

  /// A warning.
  warning,
}

/// Where the secondary button stands next to the main one (Bot API 7.10).
enum MiniAppButtonPosition {
  /// Left of the main button.
  left,

  /// Right of the main button.
  right,

  /// Above the main button.
  top,

  /// Below the main button.
  bottom;

  /// The position Telegram names [value]; `null` for anything else.
  static MiniAppButtonPosition? parse(String? value) {
    for (final position in values) {
      if (position.name == value) {
        return position;
      }
    }
    return null;
  }
}

/// What `setParams` changes on the main or secondary button: only the
/// given fields.
///
/// ```dart
/// app.mainButton.setParams(
///   const MiniAppBottomButtonParams(text: 'Save', isVisible: true),
/// );
/// ```
final class MiniAppBottomButtonParams {
  /// Params changing the given fields.
  const MiniAppBottomButtonParams({
    this.text,
    this.color,
    this.textColor,
    this.isActive,
    this.isVisible,
    this.hasShineEffect,
    this.position,
    this.iconCustomEmojiId,
  });

  /// The label, 1 to 64 characters (may be empty with an icon).
  final String? text;

  /// The button's color (ARGB).
  final int? color;

  /// The label's color (ARGB).
  final int? textColor;

  /// Whether it can be pressed.
  final bool? isActive;

  /// Whether it is shown.
  final bool? isVisible;

  /// Whether it shines (Bot API 7.10).
  final bool? hasShineEffect;

  /// Where the secondary button stands (Bot API 7.10).
  final MiniAppButtonPosition? position;

  /// The custom emoji shown before the label, 10 to 20 digits; empty
  /// removes it (Bot API 9.5).
  final String? iconCustomEmojiId;

  /// The params as Telegram's method takes them.
  Map<String, Object?> toJson() => {
    'text': ?text,
    if (color != null) 'color': MiniAppColor.hex(color!),
    if (textColor != null) 'text_color': MiniAppColor.hex(textColor!),
    'is_active': ?isActive,
    'is_visible': ?isVisible,
    'has_shine_effect': ?hasShineEffect,
    if (position != null) 'position': position!.name,
    'icon_custom_emoji_id': ?iconCustomEmojiId,
  };

  @override
  String toString() => 'MiniAppBottomButtonParams(${toJson()})';
}

/// What `SecureStorage.getItem` answered: the [value], or, when this
/// device has lost it, whether it [canBeRestored] from another device.
final class TelegramSecureStorageItem {
  /// An answer of [value] and [canBeRestored].
  const TelegramSecureStorageItem(this.value, {this.canBeRestored = false});

  /// The stored value; `null` when there is none on this device.
  final String? value;

  /// Whether `restoreItem` can bring it back.
  final bool canBeRestored;

  @override
  String toString() =>
      'TelegramSecureStorageItem($value, canBeRestored: $canBeRestored)';
}

/// A member of `Telegram.WebApp` the user's Telegram app is too old for,
/// called through a method that answers (a `Future`): the future fails
/// with this error instead of reaching Telegram's script. A command (a
/// method returning nothing) does nothing instead.
///
/// ```dart
/// if (app.isVersionAtLeast(MiniAppVersions.popup)) {
///   await app.showAlert('Saved');
/// }
/// ```
final class MiniAppUnsupportedError extends UnsupportedError {
  /// [member] needs [requiredVersion]; the client is [clientVersion].
  MiniAppUnsupportedError(this.member, this.requiredVersion, this.clientVersion)
    : super(
        'Telegram.WebApp.$member needs Bot API $requiredVersion; the '
        "user's Telegram app supports $clientVersion",
      );

  /// The member, as `showPopup` or `CloudStorage.setItem`.
  final String member;

  /// The Bot API version it appeared in.
  final String requiredVersion;

  /// The version of the user's Telegram app.
  final String clientVersion;
}

/// Telegram refused a storage call ([error] is Telegram's text), or the
/// call would pass a limit of the storage that can be checked before it.
///
/// ```dart
/// try {
///   await cloud.write('draft', text);
/// } on MiniAppStorageException catch (error) {
///   await popups.alert('Not saved: ${error.error}');
/// }
/// ```
final class MiniAppStorageException implements Exception {
  /// A refusal of [storage] (`CloudStorage`, `DeviceStorage` or
  /// `SecureStorage`) with [error].
  const MiniAppStorageException(this.storage, this.error);

  /// The storage.
  final String storage;

  /// Telegram's error text, or which limit the call would pass.
  final String error;

  @override
  String toString() => 'MiniAppStorageException($storage): $error';
}
