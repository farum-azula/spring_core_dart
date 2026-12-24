import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';
import 'package:spring_boot_starter_data/src/jdbc/sql_dialect.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_connection.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_dialect.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_engine.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_settings.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_target.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_module_source.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_web_binding.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_web_databases.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_web_engine.dart';

/// The driver of SQLite in a browser, written on a [SqliteWebBinding] (the
/// generator wires one over `package:sqlite3/wasm.dart`).
///
/// It opens the URLs of the `SqliteJdbcDriver` of the other platforms:
///
/// - `sqlite:file:books.db` is kept in an IndexedDB database of the site,
///   `sqlite:books.db`, and survives a reload; `base-directory` is a prefix
///   of its name. `?mode=ro` and `?mode=rw` mean what they do elsewhere;
/// - `sqlite::memory:` is gone with the page. Each connection gets its own,
///   as on every platform.
///
/// SQLite itself is a WebAssembly module the application serves:
/// `sqlite3.wasm` beside the page, or the place `web.module` names.
///
/// A commit, and a statement outside a transaction, completes once the
/// browser has stored the change; when it does not, the call fails. One tab
/// at a time has a database: the next one waits `busy-timeout` for it, then
/// fails to open it.
///
/// The queries run on the page's thread. `isolate` and the parameters of a
/// SQLite URI other than `mode` have no meaning here: they are ignored,
/// with a warning.
final class SqliteWebJdbcDriver implements JdbcDriver {
  /// A driver over [binding], reading the module through [locations] and,
  /// a file beside the page, through [loader]. [databases] is what is open
  /// in the page: the connections of one application share it.
  SqliteWebJdbcDriver(
    this.binding, {
    ResourceLoader? loader,
    ResourceLocations? locations,
    SqliteWebDatabases? databases,
  }) : _loader = loader ?? DefaultResourceLoader(),
       _locations =
           locations ?? ResourceLocations(loader ?? DefaultResourceLoader()),
       _databases = databases ?? SqliteWebDatabases.ofPage;

  /// The driver of an application: it reads the module as the context of
  /// [beans] reads any location of the configuration.
  SqliteWebJdbcDriver.inContext(
    SqliteWebBinding binding,
    DependencyResolver beans,
  ) : this(
        binding,
        loader: beans.optionalDependency<ResourceLoader>(),
        locations: beans.optionalDependency<ResourceLocations>(),
      );

  static const _log = SpringLog('spring.jdbc.sqlite');

  /// What loads SQLite and opens the databases.
  final SqliteWebBinding binding;

  final ResourceLoader _loader;
  final ResourceLocations _locations;
  final SqliteWebDatabases _databases;

  // The data sources that were told what is ignored.
  final _told = <String>{};

  @override
  String get name => 'sqlite3';

  @override
  List<String> get schemes => const ['sqlite'];

  @override
  SqlDialect get dialect => const SqliteDialect();

  @override
  List<String> get propertyNames => const [
    SqliteSettings.baseDirectory,
    SqliteSettings.isolate,
    SqliteSettings.busyTimeoutName,
    ...SqliteSettings.webPropertyNames,
  ];

  @override
  Future<JdbcConnection> connect(ConnectionSettings settings) async {
    final target = SqliteTarget.parse(
      settings.url,
      settings.properties[SqliteSettings.baseDirectory],
    );
    final busyTimeout = SqliteSettings.busyTimeout(settings);
    _tellIgnored(settings);
    final source = SqliteModuleSource.of(settings);
    Future<SqliteWebModule> load() => source.load(
      binding,
      page: _databases.page,
      loader: _loader,
      locations: _locations,
    );
    final engine = target.memory
        ? await _openMemory(source.key, load)
        : await _openFile(source.key, load, target, busyTimeout);
    _log.debug(
      () =>
          'Opened ${settings.safeUrl} in the browser (busy timeout '
          '${busyTimeout.inMilliseconds} ms)',
    );
    return SqliteConnection(engine);
  }

  Future<SqliteEngine> _openMemory(
    String key,
    Future<SqliteWebModule> Function() load,
  ) async {
    final module = await _databases.useModule(key, load);
    try {
      return SqliteWebMemoryEngine(
        module,
        const SqliteOpenRequest(
          filename: ':memory:',
          mode: .readWriteCreate,
          uri: false,
          wal: false,
          busyTimeout: Duration.zero,
        ),
      );
    } on Object {
      await module.release();
      rethrow;
    }
  }

  Future<SqliteEngine> _openFile(
    String key,
    Future<SqliteWebModule> Function() load,
    SqliteTarget target,
    Duration busyTimeout,
  ) async {
    final database = await _databases.useDatabase(
      _absolute(target.path),
      key: key,
      load: load,
      timeout: busyTimeout,
    );
    try {
      return await SqliteWebEngine.open(
        database,
        mode: target.mode,
        busyTimeout: busyTimeout,
      );
    } on Object {
      await database.release();
      rethrow;
    }
  }

  // `data/./books.db` and `/data/books.db` are one file: the path as
  // SQLite's file system makes it absolute.
  static String _absolute(String path) {
    final segments = <String>[];
    for (final segment in path.split('/')) {
      if (segment == '..') {
        if (segments.isNotEmpty) {
          segments.removeLast();
        }
      } else if (segment.isNotEmpty && segment != '.') {
        segments.add(segment);
      }
    }
    return '/${segments.join('/')}';
  }

  void _tellIgnored(ConnectionSettings settings) {
    final ignored = [
      if (SqliteSettings.onIsolate(settings) ?? false)
        '${settings.propertyPrefix}sqlite.${SqliteSettings.isolate}',
      for (final name in settings.url.queryParameters.keys)
        if (name != 'mode') '"$name" of ${settings.propertyPrefix}url',
    ];
    if (ignored.isNotEmpty && _told.add(settings.propertyPrefix)) {
      _log.warning(
        () =>
            'Ignored in a browser: ${ignored.join(', ')}. SQLite runs on the '
            "page's thread, on a file kept in IndexedDB",
      );
    }
  }
}
