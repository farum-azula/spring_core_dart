import 'dart:async';
import 'dart:math';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/jdbc/data_source.dart';
import 'package:spring_boot_starter_data/src/jdbc/sql_dialect.dart';
import 'package:spring_boot_starter_data/src/lock/jdbc_lock_registry_schema_initializer.dart';

/// The SQL of the lock table for one kind of database: the extension point
/// of [JdbcLockRegistry].
///
/// The registry asks its statements in order ([supports]); the first that
/// knows the data source's dialect is used. The application's come first,
/// then the built-in ones ([PostgresLockRegistryStatements],
/// [SqliteLockRegistryStatements]).
///
/// Each statement is one step the database makes atomic, on its own clock;
/// it names its values `:key`, `:holder` and `:lease` (seconds), and the
/// registry reads how many rows it changed:
///
/// - [acquire] writes the row of `:key` for `:holder` with a lease of
///   `:lease` when there is none, when it is the holder's, or when its
///   lease ran out (one row changed), and changes nothing otherwise;
/// - [renew] gives the holder's row a new lease;
/// - [release] deletes the holder's row.
///
/// ```dart
/// // The same for a database the starter has no statements for.
/// @Component()
/// class H2LockRegistryStatements implements LockRegistryStatements {
///   @override
///   bool supports(SqlDialect dialect) => dialect.name == 'h2';
///   ...
/// }
/// ```
abstract interface class LockRegistryStatements {
  /// Whether these are the statements of [dialect].
  bool supports(SqlDialect dialect);

  /// The statements that create [table] when it is not there.
  List<String> createTable(String table);

  /// The one statement that takes the lock: `:key`, `:holder`, `:lease`.
  String acquire(String table);

  /// The one statement that renews the holder's lease: `:key`,
  /// `:holder`, `:lease`.
  String renew(String table);

  /// The one statement that gives the holder's lock up: `:key`,
  /// `:holder`.
  String release(String table);
}

/// The lock table's SQL for PostgreSQL: one `insert ... on conflict do
/// update ... where` on the server's `clock_timestamp()`.
///
/// ```sql
/// create table if not exists spring_lock (
///   lock_key text primary key,
///   holder text not null,
///   expires_at timestamp with time zone not null
/// );
/// ```
///
/// The file `package:spring_boot_starter_data/sql/lock/postgresql.sql`
/// holds the same, to copy into the application's migrations.
final class PostgresLockRegistryStatements implements LockRegistryStatements {
  /// The statements.
  const PostgresLockRegistryStatements();

  static const _now = 'clock_timestamp()';
  static const _expiry =
      '$_now + make_interval(secs => cast(:lease as double precision))';

  @override
  bool supports(SqlDialect dialect) => dialect.name == 'postgresql';

  @override
  List<String> createTable(String table) => [
    '''
create table if not exists $table (
  lock_key text primary key,
  holder text not null,
  expires_at timestamp with time zone not null
)''',
  ];

  @override
  String acquire(String table) => _acquire(table, _now, _expiry);

  @override
  String renew(String table) => _renew(table, _expiry);

  @override
  String release(String table) => _release(table);
}

/// The lock table's SQL for SQLite: the same single statements (`insert
/// ... on conflict do update ... where`, SQLite 3.24 or later), on the
/// database's clock in seconds since 1970. SQLite runs one writer at a
/// time, so a statement is atomic across the connections of a file.
///
/// ```sql
/// create table if not exists spring_lock (
///   lock_key text primary key,
///   holder text not null,
///   expires_at real not null
/// ) without rowid;
/// ```
///
/// The file `package:spring_boot_starter_data/sql/lock/sqlite.sql` holds
/// the same.
final class SqliteLockRegistryStatements implements LockRegistryStatements {
  /// The statements.
  const SqliteLockRegistryStatements();

  // Seconds since 1970 with milliseconds, on every version of SQLite.
  static const _now = "((julianday('now') - 2440587.5) * 86400.0)";
  static const _expiry = '$_now + cast(:lease as real)';

  @override
  bool supports(SqlDialect dialect) => dialect.name == 'sqlite';

  @override
  List<String> createTable(String table) => [
    '''
create table if not exists $table (
  lock_key text primary key,
  holder text not null,
  expires_at real not null
) without rowid''',
  ];

  @override
  String acquire(String table) => _acquire(table, _now, _expiry);

  @override
  String renew(String table) => _renew(table, _expiry);

  @override
  String release(String table) => _release(table);
}

// The statements both built-in databases run; they differ in the clock.
String _acquire(String table, String now, String expiry) =>
    '''
insert into $table as l (lock_key, holder, expires_at)
values (:key, :holder, $expiry)
on conflict (lock_key) do update set
  holder = excluded.holder,
  expires_at = excluded.expires_at
where l.holder = excluded.holder or l.expires_at <= $now''';

String _renew(String table, String expiry) =>
    'update $table set expires_at = $expiry '
    'where lock_key = :key and holder = :holder';

String _release(String table) =>
    'delete from $table where lock_key = :key and holder = :holder';

/// The locks in a table of the application's SQL database (PostgreSQL or
/// SQLite): the [LockRegistry] every server on the database shares, the
/// one `spring.task.scheduling.lock.registry: jdbc` gives the locks of
/// `@Scheduled`.
///
/// A lock is a row: its key, its holder (a random id of the lock object)
/// and the end of its lease on the database's clock, so the servers' own
/// clocks play no part. Taking, renewing and giving it up are one
/// statement each ([LockRegistryStatements]), on a connection of its own,
/// outside any transaction of the caller (a rolled-back transaction does
/// not give the lock up). A holder that dies leaves its row, which the
/// next holder takes over once the lease ran out.
///
/// The table is [table] (`spring.data.jdbc.lock-registry.table`, default
/// `spring_lock`). The [schemaInitializer] creates it as
/// `spring.data.jdbc.lock-registry.initialize-schema` says, and the
/// registry waits for it before its first statement; else it comes from a
/// migration: copy `package:spring_boot_starter_data/sql/lock/<database>.sql`.
///
/// ```dart
/// final registry = JdbcLockRegistry(dataSource);
/// final lock = registry.obtain('report:monthly');
/// if (await lock.tryLock(lease: const Duration(minutes: 5))) { ... }
/// ```
///
/// Spring Integration (Java): `JdbcLockRegistry` on a
/// `DefaultLockRepository` (the table `INT_LOCK`, its `CLIENT_ID` the
/// holder and `EXPIRED_AFTER` the lease).
final class JdbcLockRegistry implements LockRegistry {
  /// A registry over [dataSource]; [statements] come before the built-in
  /// ones. Throws an [ArgumentError] when [table] is no table name and a
  /// [StateError] when no statements know the database.
  JdbcLockRegistry(
    this.dataSource, {
    this.table = 'spring_lock',
    this.idleBetweenTries = const Duration(milliseconds: 100),
    this.schemaInitializer,
    List<LockRegistryStatements> statements = const [],
  }) : statements = statementsOf(dataSource, statements) {
    checkTableName(table);
    _acquire = _positional(this.statements.acquire(table));
    _renew = _positional(this.statements.renew(table));
    _release = _positional(this.statements.release(table));
  }

  static final _tableName = RegExp(
    r'^[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*)?$',
  );

  static final _random = Random.secure();

  /// Throws an [ArgumentError] when [table] is neither a name nor
  /// `schema.name`: it is written into the statements.
  static void checkTableName(String table) {
    if (!_tableName.hasMatch(table)) {
      throw ArgumentError.value(
        table,
        'table',
        'The lock table is a name, or schema.name',
      );
    }
  }

  /// The first of [statements], then of the built-in ones, that knows the
  /// dialect of [dataSource]. Throws a [StateError] when none does.
  static LockRegistryStatements statementsOf(
    DataSource dataSource, [
    List<LockRegistryStatements> statements = const [],
  ]) =>
      [
        ...statements,
        const PostgresLockRegistryStatements(),
        const SqliteLockRegistryStatements(),
      ].where((s) => s.supports(dataSource.dialect)).firstOrNull ??
      (throw StateError(
        'The JDBC lock registry has no SQL for ${dataSource.dialect.name}: '
        'declare a LockRegistryStatements bean, or set '
        'spring.task.scheduling.lock.registry to another registry',
      ));

  // `:name` to `?`, and the names in the order of the `?`.
  static (String, List<String>) _positional(String sql) {
    final names = <String>[];
    final text = sql.replaceAllMapped(
      RegExp(r'(?<!:):(key|holder|lease)\b'),
      (match) {
        names.add(match[1]!);
        return '?';
      },
    );
    return (text, names);
  }

  /// The database of the table.
  final DataSource dataSource;

  /// The table of the locks.
  final String table;

  /// How long a waiting [DistributedLock.tryLock] pauses between tries.
  final Duration idleBetweenTries;

  /// What creates the table; the registry waits for it before its first
  /// statement. `null`: the table is there.
  final JdbcLockRegistrySchemaInitializer? schemaInitializer;

  /// The SQL of the database.
  final LockRegistryStatements statements;

  late final (String, List<String>) _acquire;
  late final (String, List<String>) _renew;
  late final (String, List<String>) _release;

  @override
  DistributedLock obtain(String key) {
    if (key.isEmpty) {
      throw ArgumentError.value(key, 'key', 'A lock has a key');
    }
    return _JdbcLock(this, key, _holder());
  }

  static String _holder() => [
    for (var i = 0; i < 16; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  // The rows [statement] changed, with [values] by name.
  Future<int> _update(
    (String, List<String>) statement,
    Map<String, Object> values,
  ) async {
    if (schemaInitializer case final initializer?) {
      await initializer.ready;
    }
    final (sql, names) = statement;
    final connection = await dataSource.getConnection();
    try {
      final result = await connection.update(sql, [
        for (final name in names) values[name],
      ]);
      return result.affectedRows;
    } finally {
      await dataSource.releaseConnection(connection);
    }
  }

  @override
  String toString() => 'JdbcLockRegistry(${dataSource.name}, $table)';
}

final class _JdbcLock implements DistributedLock {
  _JdbcLock(this._registry, this.key, this._holder);

  final JdbcLockRegistry _registry;
  final String _holder;

  @override
  final String key;

  var _held = false;

  Map<String, Object> _values([Duration? lease]) => {
    'key': key,
    'holder': _holder,
    if (lease != null) 'lease': lease.inMicroseconds / 1e6,
  };

  @override
  Future<bool> tryLock({
    required Duration lease,
    Duration wait = Duration.zero,
  }) async {
    _checkLease(lease);
    if (wait.isNegative) {
      throw ArgumentError.value(wait, 'wait', 'must not be negative');
    }
    var left = wait;
    while (true) {
      if (await _registry._update(_registry._acquire, _values(lease)) == 1) {
        return _held = true;
      }
      _held = false;
      if (left <= Duration.zero) {
        return false;
      }
      final idle = _registry.idleBetweenTries;
      final pause = left < idle ? left : idle;
      await Future<void>.delayed(pause);
      left -= pause;
    }
  }

  @override
  Future<void> renew(Duration lease) async {
    _checkLease(lease);
    _checkHeld('renew');
    if (await _registry._update(_registry._renew, _values(lease)) != 1) {
      _held = false;
      throw LockLostException(key, 'table ${_registry.table}');
    }
  }

  @override
  Future<void> unlock() async {
    _checkHeld('unlock');
    _held = false;
    if (await _registry._update(_registry._release, _values()) != 1) {
      throw LockLostException(key, 'table ${_registry.table}');
    }
  }

  void _checkHeld(String action) {
    if (!_held) {
      throw StateError(
        "Cannot $action the lock '$key': this holder does not have it "
        '(take it with tryLock first)',
      );
    }
  }

  static void _checkLease(Duration lease) {
    if (lease <= Duration.zero) {
      throw ArgumentError.value(lease, 'lease', 'must be positive');
    }
  }

  @override
  String toString() =>
      "DistributedLock('$key', ${_held ? 'held' : 'free'}, "
      'table ${_registry.table})';
}
