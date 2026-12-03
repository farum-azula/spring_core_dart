import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_limits.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/mini_app_types.dart';
import 'package:spring_boot_starter_telegram/src/mini_app/client/telegram_web_app.dart';

/// A key-value store in Telegram's cloud, per bot and user, the same on
/// each of the user's devices (`CloudStorage`, Bot API 6.9).
///
/// ```dart
/// await cloud.write('draft', text);
/// final draft = await cloud.read('draft'); // null when there is none
/// ```
///
/// Telegram's limits are checked before the call: a key of 1 to 128
/// characters of `A-Za-z0-9_-` and a value up to 4096 characters (an
/// [ArgumentError]), and up to 1024 items (a [MiniAppStorageException]:
/// the keys are read once, on the first write, and kept up to date by
/// this store; past the limit they are read again, as another device may
/// have removed some). Telegram's own refusals fail with
/// [MiniAppStorageException]; an older Telegram app with
/// [MiniAppUnsupportedError] ([isSupported]).
final class MiniAppCloudStorage {
  /// The cloud storage of the app's bridge.
  MiniAppCloudStorage(this._app);

  static const String _name = 'CloudStorage';

  final TelegramWebApp _app;

  Set<String>? _keys;

  TelegramCloudStorage get _storage => _app.cloudStorage;

  /// Whether the user's Telegram app has it (Bot API 6.9).
  bool get isSupported => _app.isVersionAtLeast(MiniAppVersions.cloudStorage);

  /// Stores [value] under [key].
  Future<void> write(String key, String value) {
    MiniAppLimits.checkCloudKey(key);
    MiniAppLimits.checkCloudValue(value);
    return _write(key, value);
  }

  Future<void> _write(String key, String value) async {
    var keys = _keys ??= await _readKeys();
    if (_full(keys, key)) {
      keys = _keys = await _readKeys();
      if (_full(keys, key)) {
        throw MiniAppStorageException(
          _name,
          'it holds ${MiniAppLimits.cloudMaxItems} items, the most Telegram '
          'keeps: remove one before adding "$key"',
        );
      }
    }
    await _storage.setItem(key, value);
    keys.add(key);
  }

  bool _full(Set<String> keys, String key) =>
      !keys.contains(key) && keys.length >= MiniAppLimits.cloudMaxItems;

  Future<Set<String>> _readKeys() async => {...await _storage.getKeys()};

  /// The value of [key]; `null` when there is none (Telegram does not
  /// tell an empty value from a missing one).
  Future<String?> read(String key) {
    MiniAppLimits.checkCloudKey(key);
    return _storage
        .getItem(key)
        .then((value) => value == null || value.isEmpty ? null : value);
  }

  /// The values of [keys] that are stored.
  Future<Map<String, String>> readAll(Iterable<String> keys) {
    final list = [...keys]..forEach(MiniAppLimits.checkCloudKey);
    return _storage
        .getItems(list)
        .then(
          (values) => {
            for (final MapEntry(:key, :value) in values.entries)
              if (value.isNotEmpty) key: value,
          },
        );
  }

  /// Removes [key].
  Future<void> remove(String key) {
    MiniAppLimits.checkCloudKey(key);
    return _storage.removeItem(key).then<void>((_) {
      _keys?.remove(key);
    });
  }

  /// Removes [keys].
  Future<void> removeAll(Iterable<String> keys) {
    final list = [...keys]..forEach(MiniAppLimits.checkCloudKey);
    return _storage.removeItems(list).then<void>((_) {
      _keys?.removeAll(list);
    });
  }

  /// Every stored key.
  Future<List<String>> keys() async {
    final keys = await _storage.getKeys();
    _keys = {...keys};
    return keys;
  }
}

/// A key-value store on the user's device (`DeviceStorage`, Bot API 9.0),
/// up to 5 MB per bot.
///
/// ```dart
/// await device.write('feed', json);
/// final feed = await device.read('feed');
/// ```
///
/// An item larger than the whole storage throws an [ArgumentError] before
/// the call. The total is checked as far as it can be: over the items
/// this store wrote or read since the app opened (Telegram does not list
/// the others), past 5 MB a write fails with [MiniAppStorageException]
/// before the call. Telegram's refusals fail the same way; an older
/// Telegram app with [MiniAppUnsupportedError] ([isSupported]).
final class MiniAppDeviceStorage {
  /// The device storage of the app's bridge.
  MiniAppDeviceStorage(this._app);

  final TelegramWebApp _app;

  final Map<String, int> _bytes = {};

  TelegramDeviceStorage get _storage => _app.deviceStorage;

  /// Whether the user's Telegram app has it (Bot API 9.0).
  bool get isSupported => _app.isVersionAtLeast(MiniAppVersions.deviceStorage);

  /// Stores [value] under [key].
  Future<void> write(String key, String value) {
    MiniAppLimits.checkDeviceItem(key, value);
    return _write(key, value);
  }

  Future<void> _write(String key, String value) async {
    final bytes = MiniAppLimits.deviceItemBytes(key, value);
    var others = 0;
    for (final MapEntry(key: known, value: size) in _bytes.entries) {
      if (known != key) {
        others += size;
      }
    }
    if (others + bytes > MiniAppLimits.deviceStorageMaxBytes) {
      throw MiniAppStorageException(
        'DeviceStorage',
        '"$key" takes $bytes bytes and the known items $others: more than '
            'the ${MiniAppLimits.deviceStorageMaxBytes} Telegram keeps',
      );
    }
    await _storage.setItem(key, value);
    _bytes[key] = bytes;
  }

  /// The value of [key]; `null` when there is none.
  Future<String?> read(String key) async {
    final value = await _storage.getItem(key);
    if (value == null) {
      _bytes.remove(key);
    } else {
      _bytes[key] = MiniAppLimits.deviceItemBytes(key, value);
    }
    return value;
  }

  /// Removes [key].
  Future<void> remove(String key) async {
    await _storage.removeItem(key);
    _bytes.remove(key);
  }

  /// Removes every item.
  Future<void> clear() async {
    await _storage.clear();
    _bytes.clear();
  }
}

/// A key-value store in the device's Keychain or Keystore
/// (`SecureStorage`, Bot API 9.0), up to 10 items per bot: tokens and
/// secrets.
///
/// ```dart
/// await secure.write('refresh_token', token);
/// final token = await secure.read('refresh_token', restore: true);
/// ```
///
/// The 10 items are checked as far as they can be: over the keys this
/// store wrote or read since the app opened (Telegram does not list the
/// others), an 11th fails with [MiniAppStorageException] before the call.
/// Telegram's refusals fail the same way; an older Telegram app with
/// [MiniAppUnsupportedError] ([isSupported]).
final class MiniAppSecureStorage {
  /// The secure storage of the app's bridge.
  MiniAppSecureStorage(this._app);

  final TelegramWebApp _app;

  final Set<String> _keys = {};

  TelegramSecureStorage get _storage => _app.secureStorage;

  /// Whether the user's Telegram app has it (Bot API 9.0).
  bool get isSupported => _app.isVersionAtLeast(MiniAppVersions.secureStorage);

  /// Stores [value] under [key].
  Future<void> write(String key, String value) async {
    if (!_keys.contains(key) &&
        _keys.length >= MiniAppLimits.secureStorageMaxItems) {
      throw MiniAppStorageException(
        'SecureStorage',
        'it holds ${MiniAppLimits.secureStorageMaxItems} items, the most '
            'Telegram keeps: remove one before adding "$key"',
      );
    }
    await _storage.setItem(key, value);
    _keys.add(key);
  }

  /// The value of [key]; `null` when this device has none. With
  /// [restore], a value this device lost is restored from another of the
  /// user's devices when it can be (the user confirms).
  Future<String?> read(String key, {bool restore = false}) async {
    final item = await _storage.getItem(key);
    final value = item.value;
    if (value != null) {
      _keys.add(key);
      return value;
    }
    _keys.remove(key);
    return restore && item.canBeRestored ? await this.restore(key) : null;
  }

  /// Whether [key], missing on this device, can be restored from another
  /// of the user's devices.
  Future<bool> canRestore(String key) async =>
      (await _storage.getItem(key)).canBeRestored;

  /// Restores [key] from another of the user's devices (the user
  /// confirms); `null` when it could not be.
  Future<String?> restore(String key) async {
    final value = await _storage.restoreItem(key);
    if (value != null) {
      _keys.add(key);
    }
    return value;
  }

  /// Removes [key].
  Future<void> remove(String key) async {
    await _storage.removeItem(key);
    _keys.remove(key);
  }

  /// Removes every item.
  Future<void> clear() async {
    await _storage.clear();
    _keys.clear();
  }
}
