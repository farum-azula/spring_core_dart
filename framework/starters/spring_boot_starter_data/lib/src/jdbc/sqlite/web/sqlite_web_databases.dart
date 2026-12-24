import 'dart:async';

import 'package:spring_boot_starter_data/src/jdbc/driver_failure.dart';
import 'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_binding.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_file_locks.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_web_binding.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/web_page.dart';

/// The modules of SQLite and the databases open in this page.
///
/// Every connection of the page to one database shares them, whatever pool
/// or application context it belongs to: one module, one copy of the file,
/// one lock against the other tabs. The first connection opens them, the
/// last one to close lets go of them; an open that failed leaves nothing
/// behind.
final class SqliteWebDatabases {
  /// Nothing open yet, in the page [page].
  SqliteWebDatabases(this.page);

  /// Those of the running page.
  static final SqliteWebDatabases ofPage = SqliteWebDatabases(WebPage.current);

  /// The page.
  final WebPage page;

  final _modules = <String, _Shared<SqliteWebModule>>{};
  final _databases = <String, _Shared<SqliteWebDatabase>>{};

  /// The module [key], loaded by [load] unless a connection has it already.
  /// The caller gives it back with [ModuleUse.release].
  Future<ModuleUse> useModule(
    String key,
    Future<SqliteWebModule> Function() load,
  ) async {
    final shared = _modules[key] ??= _Shared(
      load,
      close: (_) async {},
      forget: (shared) => _forget(_modules, key, shared),
    );
    return ModuleUse._(await shared.use(), shared.release);
  }

  /// The database at [path] (absolute, normalized), opened with the module
  /// [key] unless a connection has it already. The lock of another tab is
  /// waited for at most [timeout], then the open fails with a [SqlError].
  /// The caller gives it back with [SqliteWebDatabase.release].
  Future<SqliteWebDatabase> useDatabase(
    String path, {
    required String key,
    required Future<SqliteWebModule> Function() load,
    required Duration timeout,
  }) {
    final known = _databases[path];
    if (known != null) {
      return known.use();
    }
    late final _Shared<SqliteWebDatabase> shared;
    shared = _databases[path] = _Shared(
      () => _open(
        path,
        key,
        load,
        timeout,
        forget: () => _forget(_databases, path, shared),
        release: () => shared.release(),
      ),
      close: (database) => database._close(),
      forget: (shared) => _forget(_databases, path, shared),
    );
    return shared.use();
  }

  static void _forget<T>(
    Map<String, _Shared<T>> entries,
    String key,
    _Shared<T> shared,
  ) {
    if (identical(entries[key], shared)) {
      entries.remove(key);
    }
  }

  Future<SqliteWebDatabase> _open(
    String path,
    String key,
    Future<SqliteWebModule> Function() load,
    Duration timeout, {
    required void Function() forget,
    required Future<void> Function() release,
  }) async {
    final name = 'sqlite:${path.substring(1)}';
    _checkPage(name);
    final module = await useModule(key, load);
    WebPageLock? lock;
    try {
      lock = await _lockPage(name, timeout) ?? (throw _inUse(name, timeout));
      final locks = SqliteFileLocks();
      return SqliteWebDatabase._(
        path,
        await _openFiles(module.module, name, locks),
        locks,
        lock,
        module,
        forget: forget,
        release: release,
      );
    } on Object {
      await lock?.release();
      await module.release();
      rethrow;
    }
  }

  Future<WebPageLock?> _lockPage(String name, Duration timeout) async {
    try {
      return await page.lock(name, timeout);
    } on Object catch (error) {
      throw _error(
        DriverFailure(
          'The browser did not let this page lock its database "$name": '
          '$error',
          action:
              'Check that the browser may store data for this site: a setting '
              'that blocks site data refuses it, and so does a sandboxed '
              'frame (<iframe sandbox>) without allow-same-origin.',
        ),
      );
    }
  }

  static Future<SqliteWebFiles> _openFiles(
    SqliteWebModule module,
    String name,
    SqliteFileLocks locks,
  ) async {
    try {
      return await module.openFiles(name, locks);
    } on Object catch (error) {
      throw _error(
        DriverFailure(
          'The browser did not open its IndexedDB database "$name": $error',
          action:
              'Check that the browser may store data for this site: a private '
              'window, a full disk or a setting that blocks site data refuses '
              'it.',
        ),
      );
    }
  }

  // Neither is worked around: without IndexedDB the data would be lost with
  // the page, without the lock two tabs would damage it.
  void _checkPage(String name) {
    if (!page.hasIndexedDb) {
      throw _error(
        const DriverFailure(
          'There is no IndexedDB here to keep a SQLite database in: it is a '
          'storage of browsers, which other JavaScript platforms (an edge '
          'function, Node.js) do not have.',
          action:
              'Run the application in a browser, or use a database in memory '
              '(sqlite::memory: with pool.max-size: 1).',
        ),
      );
    }
    if (!page.hasLocks) {
      throw _error(
        DriverFailure(
          'The browser offers no Web Locks API (navigator.locks) to this '
          'page, so nothing would keep a second tab from damaging the '
          'database "$name".',
          action:
              'Serve the application over https:// (or from localhost): '
              'browsers offer the locks to secure pages only. A database in '
              'memory (sqlite::memory: with pool.max-size: 1) needs none.',
        ),
      );
    }
  }

  // SQLITE_BUSY, as SQLite answers for a file another process holds.
  static SqlError _inUse(String name, Duration timeout) => _error(
    DriverFailure(
      'The database "$name" is open in another tab or window of this site, '
      'which did not close it within ${timeout.inMilliseconds} ms. One at a '
      'time can have it: each would write its own copy over the other.',
      action:
          'Close the other tab, or wait longer for it with '
          'sqlite.busy-timeout (milliseconds) of the data source.',
    ),
    code: 5,
  );

  static SqlError _error(DriverFailure failure, {int? code}) =>
      SqlError(failure.message, vendorCode: code, cause: failure);
}

/// A connection's use of a shared module.
final class ModuleUse {
  ModuleUse._(this.module, this._release);

  /// The module.
  final SqliteWebModule module;

  final Future<void> Function() _release;

  /// Gives the module back; called once.
  Future<void> release() => _release();
}

/// One database of the page, shared by the connections to it.
final class SqliteWebDatabase {
  SqliteWebDatabase._(
    this.path,
    this._files,
    this.locks,
    this._pageLock,
    this._module, {
    required this._forget,
    required this._release,
  }) {
    unawaited(_pageLock.taken.then((_) => _loseToNextRun()));
  }

  /// Its file, absolute.
  final String path;

  /// The locks its connections take on the file.
  final SqliteFileLocks locks;

  final SqliteWebFiles _files;
  final WebPageLock _pageLock;
  final ModuleUse _module;
  final void Function() _forget;
  final Future<void> Function() _release;
  SqlError? _lost;
  int _flushes = 0;

  /// Opens a connection's own handle through [SqliteBinding.open].
  SqliteBinding get binding => _files;

  /// Why the database can no longer be used in this page; null while it can.
  SqlError? get lost => _lost;

  /// Stores what the connections changed in IndexedDB.
  ///
  /// When the browser refuses, the copy in memory is ahead of the stored
  /// one: no connection may go on with it. All of them are lost ([lost]),
  /// and the next one starts from what is stored.
  Future<void> flush() async {
    if (_lost case final lost?) {
      throw lost;
    }
    _flushes++;
    locks.storing = true;
    try {
      await _files.flush();
    } on Object catch (error) {
      throw _lost ?? _loseToBrowser(error);
    } finally {
      _flushes--;
      locks.storing = _flushes > 0;
    }
  }

  // The browser reports most failures of a write as an InvalidStateError of
  // the transaction they ended, which says nothing of the reason.
  SqlError _loseToBrowser(Object error) {
    final reason = '$error'.startsWith('InvalidStateError')
        ? 'the browser refused it, as it does when no space is left or the '
              "site's data was cleared"
        : '$error';
    return _lose(
      'The browser did not store the last change of "$path" in IndexedDB '
      '($reason): it is not kept, and the connections to the database are '
      'closed',
    );
  }

  void _loseToNextRun() {
    if (_lost == null) {
      _lose(
        'The program was restarted in this page, and the new run has the '
        'database "$path": the connections of the run before it are closed',
      );
    }
  }

  SqlError _lose(String message) {
    final lost = _lost = SqlError(message, connectionLost: true);
    _forget();
    unawaited(_pageLock.release());
    return lost;
  }

  /// Gives back one connection's use of the database; called once for each
  /// [SqliteWebDatabases.useDatabase].
  Future<void> release() => _release();

  Future<void> _close() async {
    try {
      if (_lost == null) {
        await _files.close();
      } else {
        _files.discard();
      }
    } finally {
      await _pageLock.release();
      await _module.release();
    }
  }
}

// What the connections of a page share: opened for the first, closed with
// the last.
final class _Shared<T> {
  _Shared(
    this._open, {
    required this._close,
    required this._forget,
  });

  final Future<T> Function() _open;
  final Future<void> Function(T value) _close;
  final void Function(_Shared<T> shared) _forget;

  late final Future<T> _value = _open();
  int _users = 0;

  Future<T> use() async {
    _users++;
    try {
      return await _value;
    } on Object {
      // The next one tries again.
      _users--;
      _forget(this);
      rethrow;
    }
  }

  Future<void> release() async {
    if (--_users == 0) {
      _forget(this);
      await _close(await _value);
    }
  }
}
