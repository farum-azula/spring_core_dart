// The SQLite driver of the generated code in a real browser, over
// `package:sqlite3/wasm.dart`, IndexedDB and the Web Locks API:
//
//   dart run tool/sqlite_wasm.dart      # from the root: the module
//   dart test -p chrome -c dart2js,dart2wasm test/sqlite/web
@TestOn('browser')
library;

import 'dart:async';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_data/sqlite_web.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late SqliteWebJdbcDriver driver;

  setUpAll(() async => driver = await webDriver());

  // Opens the database [name], runs [action] and closes it.
  Future<T> using<T>(
    String name,
    Future<T> Function(JdbcConnection connection) action, {
    String query = '',
  }) async {
    final connection = await driver.connect(settingsOf(name, query: query));
    try {
      return await action(connection);
    } finally {
      await connection.close();
    }
  }

  Future<Object?> scalar(JdbcConnection connection, String sql) async {
    final result = await connection.query(sql);
    return result.rows.single.values.single;
  }

  Future<String> withTable([List<String> rows = const []]) async {
    final name = newName();
    await using(name, (connection) async {
      await connection.execute('CREATE TABLE notes (title TEXT)');
      await connection.batchUpdate(
        'INSERT INTO notes (title) VALUES (?)',
        [
          for (final row in rows) [row],
        ],
      );
    });
    return name;
  }

  group('a connection', () {
    test('creates, reads, updates and deletes', () async {
      final name = await withTable();
      await using(name, (connection) async {
        final inserted = await connection.update(
          'INSERT INTO notes (title) VALUES (?)',
          ['milk'],
          true,
        );
        expect(inserted.affectedRows, 1);
        expect(inserted.generatedKey, 1);
        final updated = await connection.update(
          'UPDATE notes SET title = ?',
          ['bread'],
        );
        expect(updated.affectedRows, 1);
        expect(await scalar(connection, 'SELECT title FROM notes'), 'bread');
        await connection.update('DELETE FROM notes');
        expect(await scalar(connection, 'SELECT count(*) FROM notes'), 0);
      });
    });

    test('keeps the values of every type', () async {
      await using(newName(), (connection) async {
        final result = await connection.query(
          'SELECT 1, 9007199254740991, -2.5, ?, ?, NULL',
          ['text', null],
        );
        expect(result.rows.single.values, [
          1,
          9007199254740991,
          -2.5,
          'text',
          null,
          null,
        ]);
      });
    });

    test('streams its rows', () async {
      final name = await withTable(['a', 'b', 'c']);
      await using(name, (connection) async {
        final rows = await connection
            .queryStream('SELECT title FROM notes ORDER BY title')
            .map((row) => row['title'])
            .toList();
        expect(rows, ['a', 'b', 'c']);
      });
    });

    test('reports an error of SQLite as elsewhere', () async {
      final name = newName();
      await using(name, (connection) async {
        await connection.execute('CREATE TABLE notes (title TEXT UNIQUE)');
        await connection.update("INSERT INTO notes VALUES ('a')");
        final error = await failureOf(
          () => connection.update("INSERT INTO notes VALUES ('a')"),
        );
        expect(error, isA<SqlError>());
        expect(
          const SqliteDialect().translate(error as SqlError),
          isA<DuplicateKeyException>(),
        );
      });
    });

    test('with mode=ro writes nothing, with mode=rw needs the file', () async {
      final name = await withTable(['a']);
      await using(name, query: '?mode=ro', (connection) async {
        expect(await scalar(connection, 'SELECT count(*) FROM notes'), 1);
        expect(
          await failureOf(() => connection.update('DELETE FROM notes')),
          isA<SqlError>(),
        );
      });
      expect(
        await failureOf(
          () => using(newName(), query: '?mode=rw', (connection) async => null),
        ),
        isA<SqlError>(),
      );
    });

    test('runs VACUUM and attaches a second database', () async {
      final name = await withTable(['a', 'b']);
      await using(name, (connection) async {
        await connection.execute('VACUUM');
        await connection.execute("ATTACH DATABASE 'archive.db' AS archive");
        await connection.execute(
          'CREATE TABLE archive.notes AS SELECT * FROM main.notes',
        );
      });
      await using(name, (connection) async {
        await connection.execute("ATTACH DATABASE 'archive.db' AS archive");
        expect(
          await scalar(connection, 'SELECT count(*) FROM archive.notes'),
          2,
        );
      });
    });
  });

  group('what is stored', () {
    test('is there after the connection closed and opened again', () async {
      final name = await withTable(['milk']);
      expect(
        await using(name, (c) => scalar(c, 'SELECT title FROM notes')),
        'milk',
      );
    });

    test('a commit completes with its rows in IndexedDB', () async {
      final name = await withTable();
      await using(name, (connection) async {
        await connection.begin();
        await connection.update("INSERT INTO notes VALUES ('a')");
        await connection.update("INSERT INTO notes VALUES ('b')");
        expect(
          await stored(driver.binding, name, 'SELECT count(*) FROM notes'),
          [
            [0],
          ],
        );
        await connection.commit();
        expect(
          await stored(driver.binding, name, 'SELECT count(*) FROM notes'),
          [
            [2],
          ],
        );
      });
    });

    test(
      'a write outside a transaction completes with its row there',
      () async {
        final name = await withTable();
        await using(name, (connection) async {
          await connection.update("INSERT INTO notes VALUES ('a')");
          expect(
            await stored(driver.binding, name, 'SELECT title FROM notes'),
            [
              ['a'],
            ],
          );
        });
      },
    );

    test('a rollback leaves nothing, a savepoint what was before', () async {
      final name = await withTable();
      await using(name, (connection) async {
        await connection.begin();
        await connection.update("INSERT INTO notes VALUES ('a')");
        await connection.rollback();
        await connection.begin();
        await connection.update("INSERT INTO notes VALUES ('b')");
        await connection.savepoint('s');
        await connection.update("INSERT INTO notes VALUES ('c')");
        await connection.rollbackToSavepoint('s');
        await connection.commit();
        expect(await stored(driver.binding, name, 'SELECT title FROM notes'), [
          ['b'],
        ]);
      });
    });

    test('a transaction open when its connection closes is undone', () async {
      final name = await withTable();
      await using(name, (connection) async {
        await connection.begin();
        await connection.update("INSERT INTO notes VALUES ('a')");
      });
      expect(
        await using(name, (c) => scalar(c, 'SELECT count(*) FROM notes')),
        0,
      );
    });

    test('a database of many pages is there whole', () async {
      final name = await withTable([
        for (var i = 0; i < 5000; i++) 'note $i ${'x' * 200}',
      ]);
      expect(
        await stored(
          driver.binding,
          name,
          'SELECT count(*), min(length(title)) FROM notes',
        ),
        [
          [5000, 'note 0 '.length + 200],
        ],
      );
    });
  });

  group('a pool of several connections', () {
    test('shares one database: what one commits the others read', () async {
      final pool = poolOf(driver, await withTable(), size: 3);
      try {
        final first = await pool.getConnection();
        final second = await pool.getConnection();
        await first.update("INSERT INTO notes VALUES ('a')");
        expect(await scalar(second, 'SELECT count(*) FROM notes'), 1);
        await pool.releaseConnection(first);
        await pool.releaseConnection(second);
      } finally {
        await pool.close();
      }
    });

    test('a transaction is unseen until its commit', () async {
      final pool = poolOf(driver, await withTable(), size: 2);
      try {
        final writer = await pool.getConnection();
        final reader = await pool.getConnection();
        await writer.begin();
        await writer.update("INSERT INTO notes VALUES ('a')");
        expect(await scalar(reader, 'SELECT count(*) FROM notes'), 0);
        await writer.commit();
        expect(await scalar(reader, 'SELECT count(*) FROM notes'), 1);
        await pool.releaseConnection(writer);
        await pool.releaseConnection(reader);
      } finally {
        await pool.close();
      }
    });

    test('a second writer waits for the first, then writes', () async {
      final pool = poolOf(driver, await withTable(), size: 2);
      try {
        final first = await pool.getConnection();
        final second = await pool.getConnection();
        await first.begin(lockForWrite: true);
        await first.update("INSERT INTO notes VALUES ('first')");
        final waiting = second.update("INSERT INTO notes VALUES ('second')");
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await first.commit();
        expect((await waiting).affectedRows, 1);
        final titles = await first.query('SELECT title FROM notes');
        expect(titles.rows.map((row) => row.values.single), [
          'first',
          'second',
        ]);
        await pool.releaseConnection(first);
        await pool.releaseConnection(second);
      } finally {
        await pool.close();
      }
    });

    test('a writer that waits too long fails as busy', () async {
      final pool = poolOf(driver, await withTable(), size: 2);
      try {
        final first = await pool.getConnection();
        final second = await pool.getConnection();
        await first.begin(lockForWrite: true);
        final watch = Stopwatch()..start();
        final error = await failureOf(
          () => second.update("INSERT INTO notes VALUES ('late')"),
        );
        expect(error, isA<SqlError>());
        expect((error as SqlError).vendorCode, 5);
        expect(watch.elapsedMilliseconds, inInclusiveRange(250, 3000));
        await first.rollback();
        await pool.releaseConnection(first);
        await pool.releaseConnection(second);
      } finally {
        await pool.close();
      }
    });

    test('a commit waits for a reader to finish its transaction', () async {
      final pool = poolOf(driver, await withTable(), size: 2);
      try {
        final writer = await pool.getConnection();
        final reader = await pool.getConnection();
        await reader.begin();
        expect(await scalar(reader, 'SELECT count(*) FROM notes'), 0);
        final written = writer.update("INSERT INTO notes VALUES ('a')");
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(await scalar(reader, 'SELECT count(*) FROM notes'), 0);
        await reader.commit();
        await written;
        expect(await scalar(reader, 'SELECT count(*) FROM notes'), 1);
        await pool.releaseConnection(writer);
        await pool.releaseConnection(reader);
      } finally {
        await pool.close();
      }
    });

    test('a transaction that has read does not wait for a writer that waits '
        'for it', () async {
      final pool = poolOf(driver, await withTable(), size: 2);
      try {
        final writer = await pool.getConnection();
        final reader = await pool.getConnection();
        await reader.begin();
        await reader.query('SELECT * FROM notes');
        await writer.begin();
        await writer.update("INSERT INTO notes VALUES ('a')");
        final written = writer.commit();
        final watch = Stopwatch()..start();
        final error = await failureOf(
          () => reader.update("INSERT INTO notes VALUES ('b')"),
        );
        expect((error as SqlError).vendorCode, 5);
        expect(watch.elapsedMilliseconds, lessThan(200));
        await reader.rollback();
        await written;
        await pool.releaseConnection(writer);
        await pool.releaseConnection(reader);
      } finally {
        await pool.close();
      }
    });

    test('a waiting write goes on when the reader leaves, not at the end of '
        'the busy timeout', () async {
      final name = await withTable();
      final settings = settingsOf(name, properties: {'busy-timeout': '5000'});
      final connections = [
        for (var i = 0; i < 4; i++) await driver.connect(settings),
      ];
      final [reader, ...writers] = connections;
      await reader.begin();
      await reader.query('SELECT * FROM notes');
      final watch = Stopwatch()..start();
      final written = [
        for (final writer in writers)
          writer.update("INSERT INTO notes VALUES ('a')"),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await reader.commit();
      await written.wait;
      expect(watch.elapsedMilliseconds, inInclusiveRange(100, 2000));
      expect(await scalar(reader, 'SELECT count(*) FROM notes'), 3);
      for (final connection in connections) {
        await connection.close();
      }
    });

    test('many writers at once lose nothing', () async {
      final name = await withTable();
      final pool = poolOf(driver, name, size: 4);
      try {
        await [
          for (var i = 0; i < 40; i++)
            () async {
              final connection = await pool.getConnection();
              try {
                await connection.begin(lockForWrite: true);
                await connection.update('INSERT INTO notes VALUES (?)', [
                  'note $i',
                ]);
                await connection.commit();
              } finally {
                await pool.releaseConnection(connection);
              }
            }(),
        ].wait;
        expect(
          await stored(driver.binding, name, 'SELECT count(*) FROM notes'),
          [
            [40],
          ],
        );
      } finally {
        await pool.close();
      }
    });
  });

  group('sqlite::memory:', () {
    test('is empty for each connection and stores nothing', () async {
      final settings = ConnectionSettings(url: Uri.parse('sqlite::memory:'));
      final first = await driver.connect(settings);
      final second = await driver.connect(settings);
      await first.execute('CREATE TABLE notes (title TEXT)');
      await first.begin();
      await first.update("INSERT INTO notes VALUES ('a')");
      await first.commit();
      expect(await scalar(first, 'SELECT count(*) FROM notes'), 1);
      expect(
        await failureOf(() => second.query('SELECT * FROM notes')),
        isA<SqlError>(),
      );
      await first.close();
      await second.close();
    });
  });

  group('another tab', () {
    // The lock of the database, held as another tab does.
    Future<WebPageLock> hold(String name) async {
      final lock = await WebPage.current.lock('sqlite:$name', Duration.zero);
      return lock!;
    }

    test('that has the database makes the open fail, saying so', () async {
      final name = await withTable();
      final other = await hold(name);
      final watch = Stopwatch()..start();
      final error = await failureOf(() => driver.connect(settingsOf(name)));
      expect(watch.elapsedMilliseconds, inInclusiveRange(250, 3000));
      expect(error, isA<SqlError>());
      expect(
        (error as SqlError).message,
        contains('is open in another tab or window of this site'),
      );
      expect(error.vendorCode, 5);
      await other.release();
      // The failed open left nothing behind.
      await using(name, (c) => c.query('SELECT * FROM notes'));
    });

    test('that closes it in time lets it open', () async {
      final name = await withTable(['a']);
      final other = await hold(name);
      Timer(const Duration(milliseconds: 100), other.release);
      expect(
        await using(name, (c) => scalar(c, 'SELECT count(*) FROM notes')),
        1,
      );
    });

    test('gets the database once the last connection here closed', () async {
      final name = await withTable();
      final first = await driver.connect(settingsOf(name));
      final second = await driver.connect(settingsOf(name));
      Future<WebPageLock?> tried() =>
          WebPage.current.lock('sqlite:$name', Duration.zero);
      expect(await tried(), isNull);
      await first.close();
      expect(await tried(), isNull);
      await second.close();
      final lock = await tried();
      expect(lock, isNotNull);
      await lock!.release();
    });
  });

  group('the module', () {
    Future<String> failure(String module) async {
      final name = newName();
      final error = await failureOf(
        () => driver.connect(
          settingsOf(name, properties: {'web.module': module}),
        ),
      );
      expect(error, isA<DataSourceConfigurationException>());
      error as DataSourceConfigurationException;
      expect(error.property, 'spring.datasource.sqlite.web.module');
      expect(
        error.action,
        contains('https://github.com/simolus3/sqlite3.dart/releases'),
      );
      // Neither the lock nor the database is left behind.
      final lock = await WebPage.current.lock('sqlite:$name', Duration.zero);
      expect(lock, isNotNull);
      await lock!.release();
      return error.message;
    }

    test('that is not there fails the open, naming the file', () async {
      expect(await failure('missing.wasm'), contains('/missing.wasm'));
    });

    test('that is a web page is recognized', () async {
      expect(
        await failure('page.html'),
        contains('the server answered with a web page'),
      );
    });

    test('that is another file is recognized', () async {
      expect(await failure('support.dart'), contains('no WebAssembly module'));
    });
  });
}
