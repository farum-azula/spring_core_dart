// What the tests of JdbcLockRegistry share: the same checks on every
// database.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

/// The checks every database must pass: [newSource] gives a pool over the
/// same empty database each time it is called in one test (two pools are
/// two servers of one application).
void lockRegistryContract(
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

  test('one holder at a time, across two servers on one database', () async {
    final first = await newRegistry();
    final second = await newRegistry();
    final mine = first.obtain('report');
    expect(mine.key, 'report');
    expect(await mine.tryLock(lease: minute), isTrue);
    expect(await second.obtain('report').tryLock(lease: minute), isFalse);
    expect(await first.obtain('report').tryLock(lease: minute), isFalse);
    // Another key is another lock.
    expect(await second.obtain('invoice').tryLock(lease: minute), isTrue);
    await mine.unlock();
    expect(await second.obtain('report').tryLock(lease: minute), isTrue);
  });

  test('twenty holders at once: one gets the lock', () async {
    final first = await newRegistry();
    final second = await newRegistry();
    // The table is there before they all ask at once.
    await first.obtain('warm-up').tryLock(lease: minute);
    final taken = await Future.wait([
      for (var i = 0; i < 20; i++)
        (i.isEven ? first : second).obtain('report').tryLock(lease: minute),
    ]);
    expect(taken.where((t) => t), hasLength(1));
  });

  test('the holder takes the lock again with the new lease; renew extends '
      'it', () async {
    final registry = await newRegistry();
    final holder = registry.obtain('report');
    expect(
      await holder.tryLock(lease: const Duration(milliseconds: 300)),
      isTrue,
    );
    expect(await holder.tryLock(lease: minute), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(await registry.obtain('report').tryLock(lease: minute), isFalse);
    await holder.renew(const Duration(milliseconds: 300));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(await registry.obtain('report').tryLock(lease: minute), isTrue);
  });

  test('a lease that ran out frees the lock on the clock of the database; '
      "the first holder's renewal and unlock report the loss", () async {
    final registry = await newRegistry();
    final dead = registry.obtain('report');
    expect(
      await dead.tryLock(lease: const Duration(milliseconds: 200)),
      isTrue,
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final next = (await newRegistry()).obtain('report');
    expect(await next.tryLock(lease: minute), isTrue);
    await expectLater(
      dead.renew(minute),
      throwsA(isA<LockLostException>().having((e) => e.key, 'key', 'report')),
    );
    await expectLater(dead.unlock(), throwsStateError);

    final other = registry.obtain('invoice');
    expect(
      await other.tryLock(lease: const Duration(milliseconds: 200)),
      isTrue,
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(await registry.obtain('invoice').tryLock(lease: minute), isTrue);
    await expectLater(other.unlock(), throwsA(isA<LockLostException>()));
  });

  test('wait: tries again until the holder unlocks', () async {
    final registry = await newRegistry();
    final first = registry.obtain('report');
    expect(await first.tryLock(lease: minute), isTrue);
    final waiting = (await newRegistry())
        .obtain('report')
        .tryLock(lease: minute, wait: const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await first.unlock();
    expect(await waiting, isTrue);
  });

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
