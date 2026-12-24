import 'dart:typed_data';

import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_binding.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_file_locks.dart';

/// What the SQLite driver of a browser needs from
/// `package:sqlite3/wasm.dart`, and nothing more: the counterpart of
/// [SqliteBinding] on the web, implemented by the generated code.
///
/// Every method throws a `SqlError` for an error of SQLite, as a
/// [SqliteBinding] does.
abstract interface class SqliteWebBinding {
  /// Compiles and starts the WebAssembly module of SQLite whose bytes are
  /// [module]; throws whatever the browser throws for a file that is none.
  Future<SqliteWebModule> load(Uint8List module);
}

/// A running module of SQLite. As a [SqliteBinding] it opens in-memory
/// databases (`:memory:`).
abstract interface class SqliteWebModule implements SqliteBinding {
  /// Opens the files kept in the IndexedDB database [name], reading them
  /// into memory. Every access of SQLite to them goes through [locks].
  Future<SqliteWebFiles> openFiles(String name, SqliteFileLocks locks);
}

/// The files of one IndexedDB database. As a [SqliteBinding] it opens the
/// databases among them.
///
/// SQLite reads and writes them in memory; [flush] stores what changed.
abstract interface class SqliteWebFiles implements SqliteBinding {
  /// Writes what changed since the last call to IndexedDB, in one
  /// transaction of the browser: all of it, or nothing and an error.
  Future<void> flush();

  /// Closes the files, once no database on them is open.
  Future<void> close();

  /// Lets go of the files without writing anything, once no database on
  /// them is open: after a [flush] that failed.
  void discard();
}
