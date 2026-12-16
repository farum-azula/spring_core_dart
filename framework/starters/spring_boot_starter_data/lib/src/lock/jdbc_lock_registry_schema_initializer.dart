import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/src/jdbc/data_source.dart';
import 'package:spring_boot_starter_data/src/lock/jdbc_lock_registry.dart';
import 'package:spring_boot_starter_data/src/schema/script_database_initializer.dart';

/// Creates the table of a [JdbcLockRegistry] as [mode] says: on an
/// embedded (in-memory) database only by default, `always`, or `never`;
/// then checks that the table can be read, so a missing one stops the
/// start with what to run or set instead of failing the first lock. The
/// statement is `if not exists`, so it runs at every start.
///
/// [ready] runs it once (again after a failure); the registry waits for it
/// before its first statement, and as a bean it runs at the start
/// ([afterPropertiesSet]), where a failure stops the start. It creates the
/// table and nothing else: no grants, no roles.
///
/// Spring Integration (Java): the `INT_LOCK` table of
/// `spring.integration.jdbc.initialize-schema`
/// (`IntegrationDataSourceScriptDatabaseInitializer`).
final class JdbcLockRegistrySchemaInitializer implements InitializingBean {
  /// The initializer of [table] on [dataSource]; the `statements` come before
  /// the built-in ones.
  JdbcLockRegistrySchemaInitializer(
    this.dataSource, {
    this.mode = SqlInitMode.embedded,
    this.table = 'spring_lock',
    this._statements = const [],
  });

  static const _log = SpringLog('spring.data.lock');

  /// The database.
  final DataSource dataSource;

  /// When the table is created.
  final SqlInitMode mode;

  /// The table of the locks.
  final String table;

  final List<LockRegistryStatements> _statements;

  Future<void>? _ready;

  /// Whether [mode] lets the table be created on [dataSource].
  bool get isEnabled => switch (mode) {
    SqlInitMode.never => false,
    SqlInitMode.always => true,
    SqlInitMode.embedded => ScriptDatabaseInitializer.isEmbedded(dataSource),
  };

  /// Completes when the table is there; fails with what to do when it is
  /// not.
  Future<void> get ready => _ready ??= _initialize().catchError((
    Object error,
    StackTrace stackTrace,
  ) {
    _ready = null;
    Error.throwWithStackTrace(error, stackTrace);
  });

  @override
  Future<void> afterPropertiesSet() => ready;

  Future<void> _initialize() async {
    // Written into the statements below.
    JdbcLockRegistry.checkTableName(table);
    final connection = await dataSource.getConnection();
    try {
      if (isEnabled) {
        final statements = JdbcLockRegistry.statementsOf(
          dataSource,
          _statements,
        );
        for (final statement in statements.createTable(table)) {
          await connection.execute(statement);
        }
        _log.debug(() => 'The lock table $table is there');
      }
      try {
        await connection.query('select 1 from $table where 1 = 0');
      } on Object catch (error) {
        throw StateError(
          'The lock table $table of the JDBC lock registry cannot be read '
          '($error). Create it with a migration (sql/lock/postgresql.sql or '
          'sql/lock/sqlite.sql of spring_boot_starter_data), set '
          'spring.data.jdbc.lock-registry.initialize-schema=always for the '
          'application to create it (it is ${mode.name}), or name the table '
          'with spring.data.jdbc.lock-registry.table',
        );
      }
    } finally {
      await dataSource.releaseConnection(connection);
    }
  }
}
