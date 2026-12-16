// The contract every shared LockRegistry keeps, whatever its store: one
// holder at a time across servers, leases on the store's clock, renewals,
// the loss of a lease, and waiting. The JDBC registry runs it on SQLite and
// PostgreSQL (support.dart); the Supabase starter's registry runs the same
// file on its REST API (its test imports it from here).
import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:test/test.dart';

/// The checks of a registry over a shared store: [newRegistry] gives a new
/// registry over the same empty store each time it is called in one test
/// (two registries are two servers of one application).
void lockRegistryContract(Future<LockRegistry> Function() newRegistry) {
  const minute = Duration(minutes: 1);

  test('one holder at a time, across two servers on one store', () async {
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
    // The store is there before they all ask at once.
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

  test('a lease that ran out frees the lock on the clock of the store; '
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

  test('a lease that is not positive, a negative wait and an empty key are '
      'refused', () async {
    final registry = await newRegistry();
    expect(() => registry.obtain(''), throwsArgumentError);
    final lock = registry.obtain('report');
    await expectLater(lock.tryLock(lease: Duration.zero), throwsArgumentError);
    await expectLater(
      lock.tryLock(lease: minute, wait: const Duration(seconds: -1)),
      throwsArgumentError,
    );
    await expectLater(lock.renew(minute), throwsStateError);
    await expectLater(lock.unlock(), throwsStateError);
  });
}
