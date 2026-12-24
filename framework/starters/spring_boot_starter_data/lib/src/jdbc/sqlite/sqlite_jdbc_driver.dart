import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';
import 'package:spring_boot_starter_data/src/jdbc/sql_dialect.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_binding.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_connection.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_dialect.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_engine.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_settings.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_target.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_worker_web.dart'
    if (dart.library.io) 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_worker.dart';

/// The driver of SQLite, written on a [SqliteBinding] (the generator wires
/// one over the `sqlite3` package when the application lists it).
///
/// The URLs it opens:
///
/// - `sqlite:file:books.db`: a file, relative to the `base-directory` of
///   the data source's [ConnectionSettings.properties]
///   (`spring.datasource.sqlite.base-directory`), else to [baseDirectory],
///   else to the working directory; `sqlite:books.db` is the same;
/// - `sqlite:file:/var/data/books.db`: an absolute path;
/// - `sqlite::memory:`: a private in-memory database. **Each connection
///   gets its own**, empty, database, so a data source on it must have one
///   connection (`maximum-pool-size: 1`), or a second connection sees none
///   of the tables of the first. A shared-cache URI
///   (`sqlite:file:name?mode=memory&cache=shared`) is passed on too, but
///   the SQLite that the `sqlite3` package bundles is built without shared
///   cache, so it does not share anything: use one connection, or a file
///   (in a temporary directory) when connections must share a database;
/// - `?mode=ro` (read only), `?mode=rw` (must exist), `?mode=rwc` (create,
///   the default) after a file; any other query (`cache`, `vfs`,
///   `immutable`...) makes the part after `sqlite:` a SQLite URI, passed on
///   as it is.
///
/// When it connects it registers `spring_lower` (a `lower` that folds
/// every letter, which SQLite's own does for ASCII ones only; the dialect
/// uses it for `ignoreCase`) and runs `PRAGMA foreign_keys = ON` (SQLite
/// does not check foreign keys by default), `journal_mode = WAL` for a
/// file that can be written (readers do not block the writer), and
/// `busy_timeout`: how long a connection waits for a lock another one
/// holds before it fails with `SQLITE_BUSY`, 5000 ms or the `busy-timeout` of
/// [ConnectionSettings.properties] (milliseconds). The wait is spent in
/// the driver's synchronous call, so it blocks the isolate: keep it short
/// in an interface, or give each connection an isolate of its own.
///
/// **A worker isolate.** SQLite's calls are synchronous: on Flutter they
/// hold the UI isolate, on a server the event loop. With `isolate: true`
/// (the data source's `spring.datasource.sqlite.isolate`, or the [isolate]
/// option) each connection opens its database inside an isolate of its own
/// and every statement is a message to it: a long query or a busy wait
/// holds that isolate only. The behaviour is the same: transactions,
/// savepoints, read-only mode, streams (read in batches, the cursor closed
/// when the stream is cancelled), the errors with their types. What
/// changes: values are copied between the isolates (a very large result
/// costs a copy), the parameters must be what SQLite stores (`int`,
/// `double`, `String`, `bool`, bytes, `null`; the dialect converts the
/// rest), the [binding] must be sendable (the generated one is), and a
/// connection must be closed, which ends its isolate (the pool does it
/// when the application closes). If the isolate dies, the pending and the
/// later statements fail with a `SqlError` whose `connectionLost` is true.
///
/// **In a browser** the generated code uses another driver, over
/// `package:sqlite3/wasm.dart`, on the same URLs (`sqlite_web.dart`); this
/// one leaves its `web.*` settings alone.
///
/// Spring (Java): `org.sqlite.JDBC` (xerial's `sqlite-jdbc`), with Spring
/// Boot's `DataSourceProperties` choosing it by the URL.
final class SqliteJdbcDriver implements JdbcDriver {
  /// A driver over [binding]; [baseDirectory] is where relative file names
  /// are looked for; with [isolate], each connection runs on a worker
  /// isolate.
  SqliteJdbcDriver(this.binding, {this.baseDirectory, this.isolate = false});

  /// What opens the databases.
  final SqliteBinding binding;

  /// The directory relative paths (`sqlite:file:books.db`) are resolved
  /// against; null keeps the working directory.
  ///
  /// This is the hook for platforms without a usable working directory;
  /// the Flutter starter sets the property `base-directory` of its data
  /// sources to the application's directory.
  String? baseDirectory;

  /// Whether each connection runs on a worker isolate; the data source's
  /// property `isolate` wins.
  bool isolate;

  static const _log = SpringLog('spring.jdbc.sqlite');

  /// The key of the base directory in [ConnectionSettings.properties]
  /// (`spring.datasource.sqlite.base-directory`): the directory of one data
  /// source, which wins over [baseDirectory].
  static const String baseDirectoryProperty = SqliteSettings.baseDirectory;

  /// The key of the worker isolate switch in
  /// [ConnectionSettings.properties] (`spring.datasource.sqlite.isolate`,
  /// `true` or `false`): it wins over [isolate].
  static const String isolateProperty = SqliteSettings.isolate;

  /// The key of the busy timeout, in milliseconds, in
  /// [ConnectionSettings.properties] (`spring.datasource.sqlite.busy-timeout`).
  static const String busyTimeoutProperty = SqliteSettings.busyTimeoutName;

  /// The default `busy_timeout`.
  static const Duration defaultBusyTimeout = SqliteSettings.defaultBusyTimeout;

  @override
  String get name => 'sqlite3';

  @override
  List<String> get schemes => const ['sqlite'];

  @override
  SqlDialect get dialect => const SqliteDialect();

  @override
  List<String> get propertyNames => const [
    baseDirectoryProperty,
    isolateProperty,
    busyTimeoutProperty,
    ...SqliteSettings.webPropertyNames,
  ];

  @override
  Future<JdbcConnection> connect(ConnectionSettings settings) async {
    final target = SqliteTarget.parse(
      settings.url,
      settings.properties[baseDirectoryProperty] ?? baseDirectory,
    );
    final busyTimeout = SqliteSettings.busyTimeout(settings);
    final onWorker = SqliteSettings.onIsolate(settings) ?? isolate;
    final request = SqliteOpenRequest(
      filename: target.filename,
      mode: target.mode,
      uri: target.uri,
      wal: target.writable && !target.memory,
      busyTimeout: busyTimeout,
    );
    final engine = onWorker
        ? await startSqliteWorker(binding, request)
        : LocalSqliteEngine(binding, request);
    _log.debug(
      () =>
          'Opened ${settings.safeUrl} (busy timeout '
          '${busyTimeout.inMilliseconds} ms'
          '${engine is LocalSqliteEngine ? '' : ', on a worker isolate'})',
    );
    return SqliteConnection(engine);
  }
}
