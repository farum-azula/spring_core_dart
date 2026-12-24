// What the browser's SQLite driver promises of the stored data, over the
// generated code, a real IndexedDB and real Web Locks: when a write is there,
// what a refused one does, and that what is stored is a whole database.
//
//   dart run tool/sqlite_wasm.dart      # from the root: the module
//   dart test -p chrome -c dart2js,dart2wasm test/sqlite/web
@TestOn('browser')
library;

import 'dart:async';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_data/sqlite_web.dart';
import 'package:spring_boot_starter_data/src/jdbc/driver_failure.dart';
import 'package:test/test.dart';

import 'indexed_db.dart';
import 'support.dart';

void main() {
  late SqliteWebJdbcDriver driver;

  setUpAll(() async => driver = await webDriver());

  // A connection to the new database [name] with a table of notes.
  Future<JdbcConnection> notes(String name) async {
    final connection = await driver.connect(settingsOf(name));
    addTearDown(connection.close);
    await connection.execute('CREATE TABLE notes (title TEXT)');
    return connection;
  }

  Future<List<List<Object?>>> storedTitles(String name) =>
      stored(driver.binding, name, 'SELECT title FROM notes ORDER BY rowid');

  // More than a page: a block IndexedDB does not have yet.
  final long = 'x' * 20000;

  group('a write', () {
    test('returns after the browser has stored it', () async {
      final connection = await notes(newName());
      final events = <String>[];
      await watchingWrites(() => events.add('stored'), () async {
        await connection.update("INSERT INTO notes VALUES ('a')");
        events.add('updated');
        await connection.begin();
        await connection.update("INSERT INTO notes VALUES ('b')");
        events.add('in a transaction');
        await connection.commit();
        events.add('committed');
      });
      expect(events, [
        'stored',
        'updated',
        'in a transaction',
        'stored',
        'committed',
      ]);
    });

    test('the browser refuses fails, and the next connection reads what is '
        'stored', () async {
      final name = newName();
      final connection = await notes(name);
      await connection.update("INSERT INTO notes VALUES ('a')");
      await connection.begin();
      await connection.update('INSERT INTO notes VALUES (?)', [long]);
      final error = await whileBlocksAreRefused(
        () => failureOf(connection.commit),
      );
      expect(error, isA<SqlError>());
      error as SqlError;
      expect(error.connectionLost, isTrue);
      expect(error.message, contains('no space left'));
      expect(connection.isClosed, isTrue);
      final next = await driver.connect(settingsOf(name));
      addTearDown(next.close);
      final rows = await next.query('SELECT title FROM notes');
      expect(rows.rows.map((row) => row.values), [
        ['a'],
      ]);
    });

    test('whose request fails is one error, which says what happened, and '
        'none escapes', () async {
      final connection = await notes(newName());
      final escaped = <Object>[];
      final failed = Completer<Object>();
      unawaited(
        runZonedGuarded(
          () async => failed.complete(
            await whileBlockRequestsFail(
              () => failureOf(
                () => connection.update('INSERT INTO notes VALUES (?)', [long]),
              ),
            ),
          ),
          (error, _) => escaped.add(error),
        ),
      );
      final error = await failed.future;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(escaped, isEmpty);
      expect(error, isA<SqlError>());
      expect(
        (error as SqlError).message,
        allOf(contains('the browser refused it'), isNot(contains('abort'))),
      );
    });
  });

  group('what is done of a command that fails', () {
    test('is stored: the rows of a batch before the wrong one', () async {
      final name = newName();
      final connection = await notes(name);
      final error = await failureOf(
        () => connection.batchUpdate('INSERT INTO notes VALUES (?)', [
          ['a'],
          ['b'],
          ['c', 'one value too many'],
        ]),
      );
      expect(error, isA<ArgumentError>());
      expect(await storedTitles(name), [
        ['a'],
        ['b'],
      ]);
    });

    test('is stored: a script that committed and began again', () async {
      final name = newName();
      final connection = await notes(name);
      await connection.execute(
        "BEGIN; INSERT INTO notes VALUES ('kept'); COMMIT; BEGIN",
      );
      await connection.rollback();
      expect(await storedTitles(name), [
        ['kept'],
      ]);
    });

    test('is not stored while its transaction is open, though SQLite wrote '
        'the file already', () async {
      final name = newName();
      final connection = await notes(name);
      await connection.execute('PRAGMA cache_spill = ON');
      await connection.execute('PRAGMA cache_size = 5');
      await connection.begin();
      await connection.batchUpdate('INSERT INTO notes VALUES (?)', [
        for (var i = 0; i < 50; i++) [long],
      ]);
      expect(await storedTitles(name), isEmpty);
      await connection.commit();
      expect(await storedTitles(name), hasLength(50));
    });
  });

  group('the stored file', () {
    for (final size in [512, 1024, 2048, 4096, 8192]) {
      test('of pages of $size bytes is whole after VACUUM cut it', () async {
        final name = newName();
        final connection = await driver.connect(settingsOf(name));
        addTearDown(connection.close);
        await connection.execute('PRAGMA page_size = $size');
        await connection.execute('CREATE TABLE notes (title TEXT)');
        for (var kept = 1; kept <= 8; kept++) {
          await connection.batchUpdate('INSERT INTO notes VALUES (?)', [
            for (var i = 0; i < 40; i++) ['note $i ${'x' * 300}'],
          ]);
          await connection.update(
            'DELETE FROM notes WHERE rowid > ?',
            [kept * 3],
          );
          await connection.execute('VACUUM');
          expect(
            await stored(driver.binding, name, 'PRAGMA integrity_check'),
            [
              ['ok'],
            ],
            reason: 'round $kept',
          );
        }
      });
    }

    test('has nothing left of a deleted row after VACUUM', () async {
      final name = newName();
      final connection = await notes(name);
      Future<bool> found(String text) async {
        final blocks = await storedBlocks('sqlite:$name');
        return blocks.any(
          (block) => String.fromCharCodes(block).contains(text),
        );
      }

      await connection.batchUpdate('INSERT INTO notes VALUES (?)', [
        for (var i = 0; i < 200; i++) ['private $i ${'x' * 100}'],
      ]);
      expect(await found('private 7 '), isTrue);
      await connection.update('DELETE FROM notes');
      await connection.execute('VACUUM');
      expect(await found('private'), isFalse);
    });
  });

  group('a script that has to wait for another connection', () {
    test('does each statement once', () async {
      final name = newName();
      final first = await notes(name);
      final second = await driver.connect(settingsOf(name));
      addTearDown(second.close);
      for (final connection in [first, second]) {
        await connection.execute("ATTACH DATABASE 'archive.db' AS archive");
      }
      await first.execute('CREATE TABLE archive.old (title TEXT)');
      await first.begin();
      await first.update("INSERT INTO archive.old VALUES ('first')");
      await second.begin();
      final waiting = second.execute(
        "INSERT INTO notes VALUES ('second'); "
        "INSERT INTO archive.old VALUES ('second')",
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await first.commit();
      await waiting;
      await second.commit();
      final titles = await second.query('SELECT title FROM notes');
      expect(titles.rows.map((row) => row.values), [
        ['second'],
      ]);
      final old = await second.query('SELECT title FROM archive.old');
      expect(old.rows.map((row) => row.values), [
        ['first'],
        ['second'],
      ]);
    });

    test('does each statement once for every row of a batch', () async {
      final name = newName();
      final first = await notes(name);
      final second = await driver.connect(settingsOf(name));
      addTearDown(second.close);
      await second.execute('CREATE TEMP TABLE draft (title TEXT)');
      await first.begin(lockForWrite: true);
      final waiting = second.batchUpdate(
        "INSERT INTO draft VALUES ('a'); INSERT INTO notes VALUES ('b')",
        [[], []],
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await first.commit();
      expect(await waiting, [1, 1]);
      final drafts = await second.query('SELECT title FROM draft');
      expect(drafts.rows, hasLength(2));
      expect(await storedTitles(name), hasLength(2));
    });

    test('goes on after what is done: a temporary table', () async {
      final name = newName();
      final first = await notes(name);
      final second = await driver.connect(settingsOf(name));
      addTearDown(second.close);
      await first.begin(lockForWrite: true);
      final waiting = second.update(
        'CREATE TEMP TABLE draft (title TEXT); '
        "INSERT INTO draft VALUES ('a'); "
        'INSERT INTO notes SELECT title FROM draft',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await first.commit();
      final update = await waiting;
      expect(update.affectedRows, 1);
      expect(await storedTitles(name), [
        ['a'],
      ]);
    });

    test('fails when the wait is over, with what is done stored', () async {
      final name = newName();
      final first = await notes(name);
      final second = await driver.connect(settingsOf(name));
      addTearDown(second.close);
      for (final connection in [first, second]) {
        await connection.execute("ATTACH DATABASE 'archive.db' AS archive");
      }
      await first.execute('CREATE TABLE archive.old (title TEXT)');
      await first.begin();
      await first.update("INSERT INTO archive.old VALUES ('first')");
      final error = await failureOf(
        () => second.execute(
          "INSERT INTO notes VALUES ('second'); "
          "INSERT INTO archive.old VALUES ('second')",
        ),
      );
      expect((error as SqlError).vendorCode, 5);
      expect(await storedTitles(name), [
        ['second'],
      ]);
      await first.rollback();
    });
  });

  group('the page', () {
    test('restarted in development takes the database: the connections of '
        'the run before it write nothing more', () async {
      final name = newName();
      final connection = await notes(name);
      await connection.update("INSERT INTO notes VALUES ('a')");
      restartedProgramTakes('sqlite:$name');
      final error = await failureOf(
        () => connection.update("INSERT INTO notes VALUES ('b')"),
      );
      expect((error as SqlError).connectionLost, isTrue);
      expect(error.message, contains('restarted'));
      expect(connection.isClosed, isTrue);
      final lock = await WebPage.current.lock(
        'sqlite:$name',
        const Duration(milliseconds: 300),
      );
      expect(lock, isNotNull);
      await lock!.release();
      expect(await storedTitles(name), [
        ['a'],
      ]);
    });

    test('the browser denies its locks to is told what to change', () async {
      final error = await whileLocksAreDenied(
        () => failureOf(() => driver.connect(settingsOf(newName()))),
      );
      expect(error, isA<SqlError>());
      final failure = (error as SqlError).cause!;
      expect(failure, isA<DriverFailure>());
      failure as DriverFailure;
      expect(failure.message, contains('SecurityError'));
      expect(failure.action, contains('sandbox'));
    });
  });
}
