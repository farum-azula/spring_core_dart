import 'dart:async';

import 'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_binding.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_engine.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_script.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_web_databases.dart';

/// The engine of one connection to a database kept in IndexedDB.
///
/// SQLite works on the copy in memory, in the page's thread. Three things
/// differ from a file on disk:
///
/// - a lock another connection holds is waited for here, between two tries
///   of the statement, as nothing can wait inside SQLite's synchronous call.
///   A script runs a statement at a time, so none is repeated that is done;
/// - a command that left a change behind (a commit, a statement outside a
///   transaction) completes once IndexedDB has it. A command that changed
///   nothing waits for nothing;
/// - a stream reads all its rows at once: an open cursor would hold the
///   lock that writers wait for.
final class SqliteWebEngine implements SqliteEngine {
  SqliteWebEngine._(this._database, this._session, this._busyTimeout);

  /// Opens a connection to [database]. The caller gives the database back
  /// when this fails; afterwards [close] does.
  static Future<SqliteWebEngine> open(
    SqliteWebDatabase database, {
    required SqliteOpenMode mode,
    required Duration busyTimeout,
  }) async {
    final session = SqliteSession(
      openSqliteDatabase(
        database.binding,
        SqliteOpenRequest(
          filename: database.path,
          mode: mode,
          uri: false,
          wal: false,
          busyTimeout: Duration.zero,
        ),
      ),
    );
    final engine = SqliteWebEngine._(database, session, busyTimeout);
    try {
      await engine.run(const ExecuteCommand(_setUp));
    } on Object {
      session.close();
      rethrow;
    }
    return engine;
  }

  // The file changes in a COMMIT only, and one flush stores all of it in one
  // transaction of the browser. So a journal on "disk" would protect
  // nothing, and would be stored with every commit.
  static const _setUp =
      'PRAGMA journal_mode = MEMORY; '
      'PRAGMA cache_spill = OFF; '
      'PRAGMA temp_store = MEMORY';

  // SQLITE_BUSY.
  static const _busy = 5;

  final SqliteWebDatabase _database;
  final SqliteSession _session;
  final Duration _busyTimeout;

  // The query of the open stream.
  OpenCursorCommand? _stream;

  // Whether a file has changes of this connection IndexedDB may not have.
  bool _unstored = false;
  bool _released = false;

  @override
  // All the rows; a number every platform holds exactly.
  int get fetchSize => 0x7fffffff;

  @override
  bool get isBroken => _database.lost != null;

  @override
  Future<T> run<T>(SqliteCommand<T> command) async {
    if (command case BatchCommand(:final sql, :final batch)
        when sqliteStatements(sql).length > 1) {
      final updated = <int>[];
      for (final parameters in batch) {
        final update = await run(UpdateCommand(sql, parameters, false));
        updated.add(update.affectedRows);
      }
      return updated as T;
    }
    try {
      final (earlier, last) = _cut(command);
      for (final statement in earlier) {
        await _runOne(statement);
      }
      return await _runOne(last);
    } finally {
      // Also after a failure: of several statements or rows, those before
      // the failed one are done.
      try {
        await _store();
      } finally {
        _database.locks.done(this);
      }
    }
  }

  // The statements of a script, one by one: only the one that was refused
  // may run again, as SQLite waits inside that one on other platforms.
  static (List<ExecuteCommand>, SqliteCommand<T>) _cut<T>(
    SqliteCommand<T> command,
  ) {
    final statements = switch (command) {
      ExecuteCommand(:final sql) => sqliteStatements(sql),
      // With the value of a column to return, it is one statement.
      UpdateCommand(
        :final sql,
        parameters: [],
        :final returnGeneratedKey,
        :final keyColumn,
      )
          when !returnGeneratedKey || keyColumn == null =>
        sqliteStatements(sql),
      _ => const <String>[],
    };
    if (statements.length < 2) {
      return (const [], command);
    }
    final last = statements.removeLast();
    return (
      [for (final statement in statements) ExecuteCommand(statement)],
      switch (command) {
        UpdateCommand(:final returnGeneratedKey) => UpdateCommand(
          last,
          const [],
          returnGeneratedKey,
        ),
        _ => ExecuteCommand(last),
      } as SqliteCommand<T>,
    );
  }

  // Runs [command], one statement, waiting while another connection is in
  // its way.
  Future<T> _runOne<T>(SqliteCommand<T> command) async {
    final waited = Stopwatch()..start();
    var again = false;
    while (true) {
      if (_database.lost case final lost?) {
        throw lost;
      }
      final locks = _database.locks..starts(this);
      final writes = locks.writes;
      final inTransaction = _session.inTransaction;
      try {
        if (again && command is FetchCommand) {
          // A refused first read ended the cursor: start it again.
          _stream?.run(_session);
        }
        final result = command.run(_session);
        _unstored = _unstored || locks.writes != writes;
        _remember(command);
        return result;
      } on Object catch (error) {
        // Read before anything is awaited: another connection writes then.
        final wrote = locks.writes != writes;
        _unstored = _unstored || wrote;
        final refused =
            error is SqlError &&
            error.vendorCode == _busy &&
            !wrote &&
            _session.inTransaction == inTransaction &&
            !locks.refusedReader;
        final left = _busyTimeout - waited.elapsed;
        if (!refused || left <= Duration.zero) {
          rethrow;
        }
        await locks.changed(this, left);
        again = true;
      }
    }
  }

  void _remember(SqliteCommand<Object?> command) {
    switch (command) {
      case OpenCursorCommand():
        _stream = command;
      case CloseCursorCommand():
        _stream = null;
    }
  }

  // Stores what was written since the last time. SQLite writes the file when
  // it commits, so an open transaction does not matter; but a cache too
  // small for the transaction is written before (`PRAGMA cache_spill`), under
  // the exclusive lock, and that waits for the commit.
  Future<void> _store() async {
    final uncommitted = _session.inTransaction && _database.locks.writing;
    if (_unstored && !uncommitted && _database.lost == null) {
      _unstored = false;
      await _database.flush();
    }
  }

  @override
  Future<void> close() async {
    if (_released) {
      return;
    }
    _released = true;
    try {
      _database.locks.starts(this);
      _session.close();
    } finally {
      await _database.release();
    }
  }
}

/// The engine of a database in memory: the plain one, which gives the
/// module of SQLite back when it closes.
final class SqliteWebMemoryEngine implements SqliteEngine {
  /// Opens the database of [request] with the module [_module] uses. The
  /// caller gives the module back when this fails; afterwards [close] does.
  SqliteWebMemoryEngine(this._module, SqliteOpenRequest request)
    : _engine = LocalSqliteEngine(_module.module, request);

  final ModuleUse _module;
  final LocalSqliteEngine _engine;
  bool _released = false;

  @override
  int get fetchSize => _engine.fetchSize;

  @override
  bool get isBroken => _engine.isBroken;

  @override
  Future<T> run<T>(SqliteCommand<T> command) => _engine.run(command);

  @override
  Future<void> close() async {
    if (_released) {
      return;
    }
    _released = true;
    try {
      await _engine.close();
    } finally {
      await _module.release();
    }
  }
}
