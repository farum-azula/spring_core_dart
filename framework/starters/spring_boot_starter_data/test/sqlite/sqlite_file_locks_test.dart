// The locks between the connections of one page (SqliteFileLocks), by the
// rules of SQLite: many readers, one writer that waits for them.
import 'package:spring_boot_starter_data/sqlite_web.dart';
import 'package:test/test.dart';

const _path = '/books.db';

void main() {
  late SqliteFileLocks locks;

  setUp(() => locks = SqliteFileLocks());

  bool lock(String handle, int level) {
    locks.starts(handle);
    return locks.lock(handle, _path, level);
  }

  void unlock(String handle, [int level = SqliteFileLocks.none]) {
    locks
      ..starts(handle)
      ..unlock(handle, _path, level);
  }

  test('readers share a file, beside the one about to write', () {
    expect(lock('a', SqliteFileLocks.shared), isTrue);
    expect(lock('b', SqliteFileLocks.shared), isTrue);
    expect(locks.isReserved(_path), isFalse);
    expect(lock('a', SqliteFileLocks.reserved), isTrue);
    expect(locks.isReserved(_path), isTrue);
    expect(lock('c', SqliteFileLocks.shared), isTrue);
  });

  test('one connection at a time is about to write', () {
    lock('a', SqliteFileLocks.shared);
    lock('a', SqliteFileLocks.reserved);
    lock('b', SqliteFileLocks.shared);
    expect(lock('b', SqliteFileLocks.reserved), isFalse);
    unlock('a');
    expect(lock('b', SqliteFileLocks.reserved), isTrue);
  });

  test('a writer waits for the readers, and no new one comes', () {
    lock('reader', SqliteFileLocks.shared);
    lock('writer', SqliteFileLocks.shared);
    lock('writer', SqliteFileLocks.reserved);
    expect(lock('writer', SqliteFileLocks.exclusive), isFalse);
    expect(lock('late', SqliteFileLocks.shared), isFalse);
    unlock('reader');
    expect(lock('writer', SqliteFileLocks.exclusive), isTrue);
    unlock('writer', SqliteFileLocks.shared);
    expect(lock('late', SqliteFileLocks.shared), isTrue);
  });

  test('files are locked apart', () {
    lock('a', SqliteFileLocks.shared);
    lock('a', SqliteFileLocks.reserved);
    locks.starts('b');
    expect(locks.lock('b', '/other.db', SqliteFileLocks.shared), isTrue);
    expect(locks.lock('b', '/other.db', SqliteFileLocks.reserved), isTrue);
  });

  test('while a change is stored, others read and none writes', () {
    locks.storing = true;
    expect(lock('a', SqliteFileLocks.shared), isTrue);
    expect(lock('a', SqliteFileLocks.reserved), isFalse);
    expect(locks.refusedReader, isFalse);
    locks.storing = false;
    expect(lock('a', SqliteFileLocks.reserved), isTrue);
  });

  test('tells the refusal that cannot end from the one that can', () {
    lock('writer', SqliteFileLocks.shared);
    lock('writer', SqliteFileLocks.reserved);
    // It began to read in the statement that is refused.
    locks
      ..starts('new')
      ..lock('new', _path, SqliteFileLocks.shared);
    expect(locks.lock('new', _path, SqliteFileLocks.reserved), isFalse);
    expect(locks.refusedReader, isFalse);
    // It read before, in its transaction: the writer waits for it.
    expect(lock('new', SqliteFileLocks.reserved), isFalse);
    expect(locks.refusedReader, isTrue);
  });

  test(
    'wakes who waits when a lock is lowered, else says it did not',
    () async {
      lock('a', SqliteFileLocks.shared);
      lock('a', SqliteFileLocks.reserved);
      final woken = locks.changed('b', const Duration(seconds: 5));
      unlock('a');
      expect(await woken, isTrue);
      expect(
        await locks.changed('b', const Duration(milliseconds: 1)),
        isFalse,
      );
    },
  );

  test('the one that waits longest writes next', () async {
    final first = locks.changed('first', const Duration(seconds: 5));
    final second = locks.changed('second', const Duration(seconds: 5));
    bool write(String name) {
      locks.starts(name);
      return locks.lock(name, _path, SqliteFileLocks.shared) &&
          locks.lock(name, _path, SqliteFileLocks.reserved);
    }

    expect(write('second'), isFalse);
    expect(write('new'), isFalse);
    expect(write('first'), isTrue);
    unlock('first');
    locks.done('first');
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(write('second'), isTrue);
  });
}
