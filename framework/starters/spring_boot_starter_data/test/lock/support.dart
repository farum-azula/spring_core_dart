// What the tests of JdbcLockRegistry share: the contract of every shared
// registry (lock_registry_contract.dart), then the checks of the table, on
// every database.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import 'lock_registry_contract.dart' as shared;

/// The checks every database must pass: [newSource] gives a pool over the
/// same empty database each time it is called in one test (two pools are
/// two servers of one application).
void jdbcLockRegistryContract(
  Future<DataSource> Function() newSource, {
  required String ddlFile,
}) {
  const minute = Duration(minutes: 1);

  Future<JdbcLockRegistry> newRegistry({String table = 'spring_lock'}) async {
    final dataSource = await newSource();
    return JdbcLockRegistry(
      dataSource,
      table: table,
      idleBetweenTries: const Duration(milliseconds: 20),
      schemaInitializer: JdbcLockRegistrySchemaInitializer(
        dataSource,
        mode: SqlInitMode.always,
        table: table,
      ),
    );
  }

  shared.lockRegistryContract(newRegistry);

  test(
    'the table the shipped SQL makes is the one the initializer makes',
    () async {
      final dataSource = await newSource();
      final connection = await dataSource.getConnection();
      try {
        await connection.execute(ddlFile);
      } finally {
        await dataSource.releaseConnection(connection);
      }
      final registry = JdbcLockRegistry(dataSource);
      expect(await registry.obtain('report').tryLock(lease: minute), isTrue);
      String squeezed(String sql) => sql
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('--'))
          .join(' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      expect(
        squeezed(ddlFile),
        squeezed(
          registry.statements
              .createTable('spring_lock')
              .map((s) => '$s;')
              .join('\n'),
        ),
      );
    },
  );

  test('a table of another name', () async {
    final registry = await newRegistry(table: 'job_locks');
    final holder = registry.obtain('report');
    expect(await holder.tryLock(lease: minute), isTrue);
    expect(await registry.obtain('report').tryLock(lease: minute), isFalse);
    await holder.unlock();
  });

  test('without the table, the initializer that may not create it says '
      'what to run or set', () async {
    final dataSource = await newSource();
    final initializer = JdbcLockRegistrySchemaInitializer(
      dataSource,
      mode: SqlInitMode.never,
      table: 'no_locks',
    );
    await expectLater(
      initializer.ready,
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          allOf(
            contains('no_locks'),
            contains('spring.data.jdbc.lock-registry.initialize-schema'),
            contains('sql/lock/'),
          ),
        ),
      ),
    );
  });
}
