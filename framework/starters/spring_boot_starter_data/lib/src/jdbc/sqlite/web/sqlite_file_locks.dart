import 'dart:async';

/// The locks SQLite takes on a file, between the connections of one page.
///
/// SQLite coordinates its connections through locks of the file, which the
/// operating system keeps on other platforms; the in-memory files of
/// `package:sqlite3/wasm.dart` keep none, so two connections of a pool would
/// overwrite each other's changes. The generated file system asks here
/// instead. The levels are SQLite's: [none], [shared] (reading), [reserved]
/// (about to write, one at a time, beside the readers), [pending] (waiting
/// for the readers to leave) and [exclusive] (writing the file).
///
/// Nothing can wait inside SQLite's synchronous call, so a lock that is not
/// free is refused at once; the engine then waits for [changed] and runs the
/// statement again. The one that waits longest writes next: a connection
/// that just committed would else be faster every time.
///
/// While the changes of a commit are on their way to IndexedDB ([storing])
/// no connection may write: a change made meanwhile would be stored without
/// the one before it, should that one fail.
final class SqliteFileLocks {
  /// No lock.
  static const none = 0;

  /// Held while reading.
  static const shared = 1;

  /// Held by the one connection that will write.
  static const reserved = 2;

  /// Held by the writer while the last readers leave: no new one comes.
  static const pending = 3;

  /// Held while the file is written.
  static const exclusive = 4;

  // The level each open file handle holds, by path.
  final _held = <String, Map<Object, int>>{};

  // The connections that wait, the longest first, with what wakes each.
  final _waiting = <Object, Completer<void>>{};

  // The connection whose statement runs now, and the handles that began to
  // read in it.
  Object? _running;
  final _newReaders = <Object>{};

  bool _storing = false;
  int _writes = 0;
  bool _refusedReader = false;

  /// Says that a statement of [connection] runs now: the locks are asked for
  /// in its name.
  void starts(Object connection) {
    _running = connection;
    _newReaders.clear();
  }

  /// How many times a file was written, created, cut or deleted: a
  /// connection whose statement left it as it was has nothing to store.
  int get writes => _writes;

  /// Says that a file changed.
  void wrote() => _writes++;

  /// Whether the last refusal cannot end by waiting: the connection read
  /// before this statement (in its transaction) and asks to write while
  /// another one is about to, which waits for the readers to leave. SQLite
  /// fails at once then.
  bool get refusedReader => _refusedReader;

  /// Whether a connection holds [exclusive]: a file may have a part of a
  /// transaction.
  bool get writing =>
      _held.values.any((levels) => levels.containsValue(exclusive));

  /// Whether changes are being stored.
  bool get storing => _storing;

  set storing(bool value) {
    _storing = value;
    if (!value) {
      _notify();
    }
  }

  /// Raises the lock of [handle], an open file at [path], to [level], or
  /// returns false when another connection is in the way. A refused
  /// [exclusive] leaves [pending] behind, as SQLite expects.
  bool lock(Object handle, String path, int level) {
    final held = _held[path] ??= {};
    final current = held[handle] ?? none;
    if (current >= level) {
      return true;
    }
    final others = held.entries
        .where((entry) => !identical(entry.key, handle))
        .fold(none, (most, entry) => entry.value > most ? entry.value : most);
    final writing = others >= reserved;
    // A connection that read before is let through: the one before it waits
    // for that very reader.
    final outOfTurn =
        _newReaders.contains(handle) &&
        _waiting.isNotEmpty &&
        !identical(_waiting.keys.first, _running);
    if (level == shared
        ? others >= pending
        : _storing || writing || outOfTurn) {
      _refusedReader =
          current == shared &&
          writing &&
          !_storing &&
          !_newReaders.contains(handle);
      return false;
    }
    if (level == exclusive && others >= shared) {
      held[handle] = pending;
      _refusedReader = false;
      return false;
    }
    if (current == none) {
      _newReaders.add(handle);
    }
    held[handle] = level;
    return true;
  }

  /// Lowers the lock of [handle], an open file at [path], to [level].
  void unlock(Object handle, String path, int level) {
    final held = _held[path];
    final current = held?[handle];
    if (held == null || current == null || current <= level) {
      return;
    }
    if (level == none) {
      held.remove(handle);
    } else {
      held[handle] = level;
    }
    // A refused statement leaves as the reader it became: no news to the
    // others, which would try and be refused in turn, for ever.
    if (current >= reserved || !_newReaders.contains(handle)) {
      _notify();
    }
  }

  /// Whether a connection is about to write the file at [path].
  bool isReserved(String path) =>
      _held[path]?.values.any((level) => level >= reserved) ?? false;

  /// Lets [connection] wait until a lock is lowered or the changes are
  /// stored, at most [timeout]; false when nothing did. It keeps its place
  /// among those that wait until [done].
  Future<bool> changed(Object connection, Duration timeout) {
    final next = _waiting[connection] = Completer<void>();
    return next.future
        .then((_) => true)
        .timeout(timeout, onTimeout: () => false);
  }

  /// Ends the wait of [connection]: it has its lock, or gave up.
  void done(Object connection) {
    if (_waiting.remove(connection) != null) {
      _notify();
    }
  }

  void _notify() {
    for (final waiting in _waiting.values) {
      if (!waiting.isCompleted) {
        waiting.complete();
      }
    }
  }
}
