import 'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';

/// The names of the settings of a SQLite data source (the keys below
/// `spring.datasource.sqlite.`) and how their text is read, for the drivers
/// of every platform.
abstract final class SqliteSettings {
  /// `base-directory`: where relative files are.
  static const baseDirectory = 'base-directory';

  /// `isolate`: whether each connection runs on a worker isolate.
  static const isolate = 'isolate';

  /// `busy-timeout`: how long a lock is waited for, in milliseconds.
  static const busyTimeoutName = 'busy-timeout';

  /// `web.module`: the WebAssembly module of SQLite, in a browser.
  static const webModule = 'web.module';

  /// The keys of [webModule] written as a block: its `location` and the
  /// `sha256` that pins it.
  static const webModuleLocation = '$webModule.location';

  /// See [webModuleLocation].
  static const webModuleSha256 = '$webModule.sha256';

  /// What only a browser reads. The other platforms accept the names, so
  /// that one configuration serves them all.
  static const List<String> webPropertyNames = [
    webModule,
    webModuleLocation,
    webModuleSha256,
  ];

  /// The default of [busyTimeoutName].
  static const defaultBusyTimeout = Duration(milliseconds: 5000);

  /// The [isolate] switch of [settings]; null when it is not set.
  static bool? onIsolate(ConnectionSettings settings) =>
      switch (settings.properties[isolate]?.trim().toLowerCase()) {
        null => null,
        'true' => true,
        'false' => false,
        _ => throw ArgumentError.value(
          settings.properties[isolate],
          isolate,
          'Must be true or false',
        ),
      };

  /// The [busyTimeoutName] of [settings].
  static Duration busyTimeout(ConnectionSettings settings) {
    final text = settings.properties[busyTimeoutName];
    if (text == null) {
      return defaultBusyTimeout;
    }
    final millis = int.tryParse(text.trim());
    if (millis == null || millis < 0) {
      throw ArgumentError.value(
        text,
        busyTimeoutName,
        'Must be a number of milliseconds, zero or more',
      );
    }
    return Duration(milliseconds: millis);
  }
}
