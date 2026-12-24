import 'dart:async';

import 'package:spring_boot_starter_data/src/jdbc/jdbc_driver.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_dialect.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_engine.dart';
import 'package:spring_boot_starter_data/src/jdbc/statement_mutex.dart';
import 'package:spring_boot_starter_data/src/transaction/transaction_definition.dart';
import 'package:spring_boot_starter_data/src/transaction/transaction_exceptions.dart';

/// One connection to a SQLite database, over the [SqliteEngine] that runs its
/// commands: in the isolate that asks, on a worker isolate or in a browser.
final class SqliteConnection implements JdbcConnection {
  /// A connection over an engine whose database is open.
  SqliteConnection(this._engine);

  final SqliteEngine _engine;
  final _mutex = StatementMutex();
  bool _closed = false;

  // Runs [command] when it is this call's turn.
  Future<T> _run<T>(SqliteCommand<T> command) {
    if (_closed) {
      throw const SqlError('The connection is closed', connectionLost: true);
    }
    return _engine.run(command);
  }

  @override
  bool get isClosed => _closed || _engine.isBroken;

  @override
  Future<JdbcResult> query(
    String sql, [
    List<Object?> parameters = const [],
  ]) => _mutex.run(() async {
    final result = await _run(SelectCommand(sql, parameters));
    return JdbcResult(result.columns, result.rows);
  });

  @override
  Stream<JdbcRow> queryStream(
    String sql, [
    List<Object?> parameters = const [],
  ]) async* {
    // The cursor is live on the connection until the stream ends or is
    // cancelled: nothing else runs meanwhile.
    final release = await _mutex.acquire();
    try {
      await _run(OpenCursorCommand(sql, parameters));
      var done = false;
      while (!done) {
        final batch = await _run(FetchCommand(_engine.fetchSize));
        done = batch.done;
        for (final row in batch.rows) {
          yield JdbcRow(batch.columns, row);
        }
      }
    } finally {
      try {
        await _run(const CloseCursorCommand());
      } finally {
        release();
      }
    }
  }

  @override
  Future<JdbcUpdate> update(
    String sql, [
    List<Object?> parameters = const [],
    bool returnGeneratedKey = false,
    String? keyColumn,
  ]) => _mutex.run(
    () => _run(UpdateCommand(sql, parameters, returnGeneratedKey, keyColumn)),
  );

  @override
  Future<List<int>> batchUpdate(String sql, List<List<Object?>> batch) =>
      _mutex.run(() => _run(BatchCommand(sql, batch)));

  @override
  Future<void> execute(String sql) =>
      _mutex.run(() => _run(ExecuteCommand(sql)));

  @override
  Future<void> begin({
    Isolation isolation = Isolation.defaultLevel,
    bool readOnly = false,
    bool lockForWrite = false,
  }) async {
    const dialect = SqliteDialect();
    if (!dialect.isolationLevels.contains(isolation)) {
      throw InvalidIsolationLevelException(
        'SQLite offers only the serializable isolation level, not '
        '${isolation.name}',
      );
    }
    await _mutex.run(
      () => _run(BeginCommand(readOnly: readOnly, lockForWrite: lockForWrite)),
    );
  }

  @override
  Future<void> commit() => _mutex.run(() => _run(const CommitCommand()));

  @override
  Future<void> rollback() => _mutex.run(() => _run(const RollbackCommand()));

  @override
  Future<void> savepoint(String name) =>
      _mutex.run(() => _run(ExecuteCommand('SAVEPOINT ${_quote(name)}')));

  @override
  Future<void> rollbackToSavepoint(String name) =>
      _mutex.run(() => _run(ExecuteCommand('ROLLBACK TO ${_quote(name)}')));

  @override
  Future<void> releaseSavepoint(String name) =>
      _mutex.run(() => _run(ExecuteCommand('RELEASE ${_quote(name)}')));

  static String _quote(String name) => '"${name.replaceAll('"', '""')}"';

  /// Ignored: the `sqlite3` package has no way to interrupt a statement
  /// (no `sqlite3_interrupt`, no progress handler), and its calls are
  /// synchronous, so nothing could run to cancel one. A statement past a
  /// timeout runs to its end; only the `busy_timeout` bounds waiting for a
  /// lock.
  @override
  Future<void> setStatementTimeout(Duration? timeout) async {}

  @override
  Future<bool> isValid() async {
    if (isClosed) {
      return false;
    }
    try {
      await _mutex.run(() => _run(const SelectCommand('SELECT 1')));
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> close() async {
    if (_closed) {
      return;
    }
    // After the statement running now.
    await _mutex.run(() {
      if (_closed) {
        return null;
      }
      _closed = true;
      return _engine.close();
    });
  }
}
