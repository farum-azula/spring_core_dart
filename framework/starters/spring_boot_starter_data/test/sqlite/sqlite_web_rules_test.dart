// What the browser's SQLite driver decides, over a page and a binding made
// up here: which module it loads, what it shares and gives back, what it
// does when IndexedDB refuses a change. The same driver over the real ones
// is tested in Chrome (web/).
import 'dart:async';
import 'dart:typed_data';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_data/sqlite_web.dart';
import 'package:spring_boot_starter_data/src/jdbc/driver_failure.dart';
import 'package:test/test.dart';

import 'support.dart';

final _wasm = Uint8List.fromList([0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0]);

final class _Page implements WebPage {
  _Page({
    this.hasIndexedDb = true,
    this.hasLocks = true,
    String? address = 'http://localhost:8080/app/index.html',
    String? location,
  }) : address = _uri(address),
       location = _uri(location ?? address);

  static Uri? _uri(String? text) => text == null ? null : Uri.parse(text);

  @override
  final bool hasIndexedDb;

  @override
  final bool hasLocks;

  @override
  final Uri? address;

  @override
  final Uri? location;

  final held = <String>{};
  final locks = <_Lock>[];
  Error? lockFailure;

  @override
  Future<WebPageLock?> lock(String name, Duration timeout) async {
    if (lockFailure case final failure?) {
      throw failure;
    }
    if (!held.add(name)) {
      return null;
    }
    final lock = _Lock(held, name);
    locks.add(lock);
    return lock;
  }
}

final class _Lock implements WebPageLock {
  _Lock(this._held, this._name);

  final Set<String> _held;
  final String _name;
  bool _free = false;
  final _taken = Completer<void>.sync();

  @override
  Future<void> get taken => _taken.future;

  /// The next run of the program takes it.
  void take() {
    _taken.complete();
    unawaited(release());
  }

  @override
  Future<void> release() async {
    if (!_free) {
      _free = true;
      _held.remove(_name);
    }
  }
}

// The bytes of every location, and the locations that were read.
final class _Loader implements ResourceLoader {
  _Loader([this.files = const {}]);

  final Map<String, Uint8List> files;
  final read = <String>[];

  @override
  Resource getResource(String location) {
    read.add(location);
    return ByteArrayResource(files[location] ?? _wasm);
  }
}

// What the made-up SQLite was asked for.
final class _Binding implements SqliteWebBinding {
  int loads = 0;
  final files = <_Files>[];
  Error? openFailure;
  SqlError? databaseFailure;

  @override
  Future<SqliteWebModule> load(Uint8List module) async {
    loads++;
    return _Module(this);
  }
}

final class _Module implements SqliteWebModule {
  _Module(this._binding);

  final _Binding _binding;

  @override
  SqliteDatabase open(
    String filename, {
    SqliteOpenMode mode = SqliteOpenMode.readWriteCreate,
    bool uri = false,
  }) => _Database(null);

  @override
  Future<SqliteWebFiles> openFiles(String name, SqliteFileLocks locks) async {
    if (_binding.openFailure case final failure?) {
      throw failure;
    }
    final files = _Files(_binding, name, locks);
    _binding.files.add(files);
    return files;
  }
}

final class _Files implements SqliteWebFiles {
  _Files(this._binding, this.name, this.locks);

  final _Binding _binding;
  final String name;
  final SqliteFileLocks locks;
  final opened = <String>[];
  int flushes = 0;
  Error? flushFailure;
  String? end;

  @override
  SqliteDatabase open(
    String filename, {
    SqliteOpenMode mode = SqliteOpenMode.readWriteCreate,
    bool uri = false,
  }) {
    if (_binding.databaseFailure case final failure?) {
      throw failure;
    }
    opened.add(filename);
    return _Database(locks);
  }

  @override
  Future<void> flush() async {
    flushes++;
    if (flushFailure case final failure?) {
      throw failure;
    }
  }

  @override
  Future<void> close() async => end = 'closed';

  @override
  void discard() => end = 'discarded';
}

// Writes with an INSERT outside a transaction and with a COMMIT.
final class _Database implements SqliteDatabase {
  _Database(this._locks);

  final SqliteFileLocks? _locks;

  @override
  bool autocommit = true;

  @override
  void execute(String sql, [List<Object?> parameters = const []]) {
    if (sql.startsWith('BEGIN')) {
      autocommit = false;
      return;
    }
    if (sql == 'COMMIT') {
      autocommit = true;
    }
    if (autocommit && !sql.trimLeft().startsWith('PRAGMA')) {
      _locks?.wrote();
    }
  }

  @override
  ({List<String> columns, List<List<Object?>> rows}) select(
    String sql, [
    List<Object?> parameters = const [],
  ]) => (
    columns: ['one'],
    rows: [
      [1],
    ],
  );

  @override
  SqliteCursor cursor(String sql, [List<Object?> parameters = const []]) =>
      throw UnimplementedError();

  @override
  void createFunction(
    String name,
    int argumentCount,
    Object? Function(List<Object?> arguments) function,
  ) {}

  @override
  int get updatedRows => 1;

  @override
  int get lastInsertRowId => 1;

  @override
  void close() {}
}

void main() {
  late _Page page;
  late _Loader loader;
  late _Binding binding;

  SqliteWebJdbcDriver driver() => SqliteWebJdbcDriver(
    binding,
    loader: loader,
    databases: SqliteWebDatabases(page),
  );

  ConnectionSettings settings(
    String url, {
    Map<String, String> properties = const {},
    String prefix = 'spring.datasource.',
  }) => ConnectionSettings(
    url: Uri.parse(url),
    properties: properties,
    propertyPrefix: prefix,
  );

  setUp(() {
    page = _Page();
    loader = _Loader();
    binding = _Binding();
  });

  group('the module', () {
    test('is beside the page, as its base address says', () async {
      await driver().connect(settings('sqlite:file:books.db'));
      expect(loader.read, ['http://localhost:8080/app/sqlite3.wasm']);
    });

    test('is where web.module says: a path of the page, a resource', () async {
      final web = driver();
      await web.connect(
        settings('sqlite:a.db', properties: {'web.module': 'db/sqlite3.wasm'}),
      );
      await web.connect(
        settings(
          'sqlite:b.db',
          properties: {'web.module.location': 'resources:sqlite3.wasm'},
        ),
      );
      expect(loader.read, [
        'http://localhost:8080/app/db/sqlite3.wasm',
        'resources:sqlite3.wasm',
      ]);
    });

    test('at an address needs its sha256', () async {
      const address = 'https://cdn.example/sqlite3.wasm';
      final refused = await _failure(
        () => driver().connect(
          settings('sqlite:a.db', properties: {'web.module': address}),
        ),
      );
      expect(refused, isA<DataSourceConfigurationException>());
      expect('$refused', contains('sha256'));
      expect(binding.loads, 0);
      await driver().connect(
        settings(
          'sqlite:a.db',
          properties: {
            'web.module.location': address,
            'web.module.sha256': ResourceLocations.digest(_wasm),
          },
        ),
      );
      expect(binding.loads, 1);
    });

    test('a path leads to on another server needs its sha256 too', () async {
      Future<String> refused(String module) async {
        final failure = await _failure(
          () => driver().connect(
            settings('sqlite:a.db', properties: {'web.module': module}),
          ),
        );
        expect(failure, isA<DataSourceConfigurationException>());
        return '$failure';
      }

      expect(
        await refused('//cdn.example/sqlite3.wasm'),
        allOf(contains('http://cdn.example/sqlite3.wasm'), contains('sha256')),
      );
      // Another port of the same host is another server.
      expect(
        await refused('//localhost:9090/sqlite3.wasm'),
        contains('without a sha256'),
      );
      page = _Page(
        address: 'https://cdn.example/app/',
        location: 'https://shop.example/',
      );
      expect(await refused('sqlite3.wasm'), contains('without a sha256'));
      expect(binding.loads, 0);
      await driver().connect(
        settings(
          'sqlite:a.db',
          properties: {'web.module.sha256': ResourceLocations.digest(_wasm)},
        ),
      );
      expect(loader.read.last, 'https://cdn.example/app/sqlite3.wasm');
      expect(binding.loads, 1);
    });

    test(
      'a full address leads to on the server of the page needs none',
      () async {
        await driver().connect(
          settings(
            'sqlite:a.db',
            properties: {'web.module': '//localhost:8080/sqlite3.wasm'},
          ),
        );
        expect(loader.read, ['http://localhost:8080/sqlite3.wasm']);
      },
    );

    test('that is a web page is refused, naming the property', () async {
      loader = _Loader({
        'http://localhost:8080/app/sqlite3.wasm': Uint8List.fromList(
          '\n<!DOCTYPE html><html></html>'.codeUnits,
        ),
      });
      final failure = await _failure(
        () => driver().connect(
          settings(
            'sqlite:a.db',
            prefix: 'spring.datasources.archive.',
          ),
        ),
      ) as DataSourceConfigurationException;
      expect(
        failure.property,
        'spring.datasources.archive.sqlite.web.module',
      );
      expect(failure.message, contains('answered with a web page'));
      expect(page.held, isEmpty);
    });

    test(
      'is loaded once for the page, and let go with the last connection',
      () async {
        final web = driver();
        final connections = [
          await web.connect(settings('sqlite:a.db')),
          await web.connect(settings('sqlite:a.db')),
          await web.connect(settings('sqlite:b.db')),
          await web.connect(settings('sqlite::memory:')),
        ];
        expect(binding.loads, 1);
        for (final connection in connections) {
          await connection.close();
        }
        await web.connect(settings('sqlite:a.db'));
        expect(binding.loads, 2);
      },
    );
  });

  group('a database', () {
    test(
      'is one for every spelling of its path, base-directory included',
      () async {
        final web = driver();
        await web.connect(settings('sqlite:file:data/books.db'));
        await web.connect(settings('sqlite:file:/data/./x/../books.db'));
        await web.connect(
          settings(
            'sqlite:books.db',
            properties: {'base-directory': 'data'},
          ),
        );
        expect(binding.files.single.name, 'sqlite:data/books.db');
        expect(binding.files.single.opened, List.filled(3, '/data/books.db'));
        expect(page.held, {'sqlite:data/books.db'});
      },
    );

    test('is closed and unlocked with its last connection', () async {
      final web = driver();
      final first = await web.connect(settings('sqlite:a.db'));
      final second = await web.connect(settings('sqlite:a.db'));
      await first.close();
      await first.close();
      expect(binding.files.single.end, isNull);
      expect(page.held, hasLength(1));
      await second.close();
      expect(binding.files.single.end, 'closed');
      expect(page.held, isEmpty);
    });

    test('whose open failed leaves nothing, and is tried again', () async {
      final web = driver();
      binding.openFailure = StateError('blocked');
      final refused = await sqlError(
        () => web.connect(settings('sqlite:a.db')),
      );
      expect(refused.message, contains('did not open its IndexedDB database'));
      expect(page.held, isEmpty);
      binding
        ..openFailure = null
        ..databaseFailure = const SqlError('no such file', vendorCode: 14);
      await sqlError(() => web.connect(settings('sqlite:a.db')));
      expect(binding.files.single.end, 'closed');
      expect(page.held, isEmpty);
      binding.databaseFailure = null;
      await web.connect(settings('sqlite:a.db'));
      expect(binding.loads, 3);
    });

    test('is stored by a commit and by a write outside a transaction, not by '
        'a read', () async {
      final connection = await driver().connect(settings('sqlite:a.db'));
      final files = binding.files.single;
      await connection.query('SELECT 1');
      expect(files.flushes, 0);
      await connection.update("INSERT INTO notes VALUES ('a')");
      expect(files.flushes, 1);
      await connection.begin();
      await connection.update("INSERT INTO notes VALUES ('b')");
      await connection.query('SELECT 1');
      expect(files.flushes, 1);
      await connection.commit();
      expect(files.flushes, 2);
    });

    test(
      'the browser did not store fails the commit and is opened again',
      () async {
        final web = driver();
        final writer = await web.connect(settings('sqlite:a.db'));
        final reader = await web.connect(settings('sqlite:a.db'));
        final lost = binding.files.single
          ..flushFailure = StateError('QuotaExceededError');
        final error = await sqlError(
          () => writer.update("INSERT INTO notes VALUES ('a')"),
        );
        expect(error.connectionLost, isTrue);
        expect(error.message, contains('QuotaExceededError'));
        // No connection goes on with a copy ahead of the stored one.
        expect(writer.isClosed, isTrue);
        expect(reader.isClosed, isTrue);
        expect(
          (await sqlError(() => reader.query('SELECT 1'))).connectionLost,
          isTrue,
        );
        final next = await web.connect(settings('sqlite:a.db'));
        expect(binding.files, hasLength(2));
        await writer.close();
        await reader.close();
        expect(lost.end, 'discarded');
        // Theirs is not the new one's lock.
        expect(page.held, hasLength(1));
        await next.query('SELECT 1');
        await next.close();
        expect(page.held, isEmpty);
      },
    );

    test(
      'needs IndexedDB and the Web Locks API, one in memory does not',
      () async {
        page = _Page(hasIndexedDb: false);
        expect(
          (await sqlError(() => driver().connect(settings('sqlite:a.db'))))
              .message,
          contains('no IndexedDB'),
        );
        page = _Page(hasLocks: false);
        expect(
          (await sqlError(() => driver().connect(settings('sqlite:a.db'))))
              .message,
          contains('navigator.locks'),
        );
        expect(binding.loads, 0);
        final memory = await driver().connect(settings('sqlite::memory:'));
        expect((await memory.query('SELECT 1')).rows, hasLength(1));
        await memory.close();
      },
    );
  });

  group('the lock of the page', () {
    test('the browser denies is an error with what to change', () async {
      page.lockFailure = StateError('SecurityError');
      final error = await sqlError(
        () => driver().connect(settings('sqlite:a.db')),
      );
      expect(error.message, contains('SecurityError'));
      expect(error.cause, isA<DriverFailure>());
      page.lockFailure = null;
      await driver().connect(settings('sqlite:a.db'));
      expect(binding.loads, 2);
    });

    test('taken by the next run of the program ends every connection of the '
        'one before', () async {
      final web = driver();
      final first = await web.connect(settings('sqlite:a.db'));
      final second = await web.connect(settings('sqlite:a.db'));
      page.locks.single.take();
      for (final connection in [first, second]) {
        final error = await sqlError(
          () => connection.update("INSERT INTO notes VALUES ('a')"),
        );
        expect(error.connectionLost, isTrue);
        expect(connection.isClosed, isTrue);
        await connection.close();
      }
      expect(binding.files.single.flushes, 0);
      expect(binding.files.single.end, 'discarded');
    });
  });

  group('the settings of other platforms', () {
    Future<List<String>> warnings(Future<void> Function() action) async {
      final records = <SpringLogRecord>[];
      final stop = SpringLog.listen(records.add);
      try {
        await action();
      } finally {
        stop();
      }
      return [
        for (final record in records)
          if (record.level == SpringLogLevel.warning) record.message,
      ];
    }

    test('are ignored with one line, when they are set', () async {
      final web = driver();
      final said = await warnings(() async {
        for (var i = 0; i < 2; i++) {
          await web.connect(
            settings(
              'sqlite:file:a.db?mode=ro&cache=shared',
              properties: {'isolate': 'true'},
            ),
          );
        }
      });
      expect(said, hasLength(1));
      expect(said.single, contains('spring.datasource.sqlite.isolate'));
      expect(said.single, contains('"cache"'));
      expect(said.single, isNot(contains('"mode"')));
    });

    test('are not mentioned when nothing sets them', () async {
      expect(
        await warnings(
          () => driver().connect(
            settings('sqlite:a.db', properties: {'isolate': 'false'}),
          ),
        ),
        isEmpty,
      );
    });
  });
}

Future<Object> _failure(Future<Object?> Function() action) async {
  try {
    await action();
  } on Object catch (error) {
    return error;
  }
  throw StateError('The action did not fail');
}
