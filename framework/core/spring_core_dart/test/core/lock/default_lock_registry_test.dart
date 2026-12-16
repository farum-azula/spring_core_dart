// DefaultLockRegistry: the locks of one process, with leases. Each lock
// obtain gives is a holder of its own; a lease that runs out frees the lock
// for another holder, a renewal or an unlock after that reports the loss.
import 'package:spring_core_dart/spring_core_dart.dart';
import 'package:test/test.dart';

void main() {
  late DateTime now;
  late DefaultLockRegistry registry;

  setUp(() {
    now = DateTime.utc(2026, 12, 16, 12);
    registry = DefaultLockRegistry(now: () => now);
  });

  const minute = Duration(minutes: 1);

  test('one holder at a time: a second holder of the key waits for the '
      'unlock', () async {
    final first = registry.obtain('report');
    final second = registry.obtain('report');
    expect(first.key, 'report');
    expect(await first.tryLock(lease: minute), isTrue);
    expect(await second.tryLock(lease: minute), isFalse);
    // Another key is another lock.
    expect(await registry.obtain('invoice').tryLock(lease: minute), isTrue);
    await first.unlock();
    expect(await second.tryLock(lease: minute), isTrue);
    expect(await first.tryLock(lease: minute), isFalse);
  });

  test(
    'the holder that has the lock takes it again, with the new lease',
    () async {
      final holder = registry.obtain('report');
      final other = registry.obtain('report');
      expect(await holder.tryLock(lease: minute), isTrue);
      now = now.add(const Duration(seconds: 50));
      expect(await holder.tryLock(lease: minute), isTrue);
      // 70 seconds after the first lease began: the second one holds.
      now = now.add(const Duration(seconds: 20));
      expect(await other.tryLock(lease: minute), isFalse);
    },
  );

  test('a lease that ran out frees the lock for another holder; the first '
      "holder's renewal and unlock then report the loss", () async {
    final dead = registry.obtain('report');
    final next = registry.obtain('report');
    expect(await dead.tryLock(lease: minute), isTrue);
    now = now.add(minute);
    expect(await next.tryLock(lease: minute), isTrue);
    await expectLater(
      dead.renew(minute),
      throwsA(
        isA<LockLostException>()
            .having((e) => e.key, 'key', 'report')
            .having((e) => '$e', 'message', contains('report')),
      ),
    );
    // The loss was seen: the lock is no longer this holder's to unlock.
    await expectLater(dead.unlock(), throwsStateError);
    expect(await dead.tryLock(lease: minute), isFalse);
  });

  test(
    'an unlock after another holder took the lock reports the loss',
    () async {
      final dead = registry.obtain('report');
      expect(await dead.tryLock(lease: minute), isTrue);
      now = now.add(const Duration(minutes: 2));
      expect(await registry.obtain('report').tryLock(lease: minute), isTrue);
      await expectLater(dead.unlock(), throwsA(isA<LockLostException>()));
    },
  );

  test('a lease that ran out while no other holder came is still this '
      "holder's: renewed and unlocked without a loss", () async {
    final holder = registry.obtain('report');
    expect(await holder.tryLock(lease: minute), isTrue);
    now = now.add(const Duration(minutes: 5));
    await holder.renew(minute);
    expect(await registry.obtain('report').tryLock(lease: minute), isFalse);
    await holder.unlock();
    expect(await registry.obtain('report').tryLock(lease: minute), isTrue);
  });

  test('renew extends the lease of the lock held', () async {
    final holder = registry.obtain('report');
    expect(await holder.tryLock(lease: minute), isTrue);
    now = now.add(const Duration(seconds: 40));
    await holder.renew(minute);
    now = now.add(const Duration(seconds: 40));
    expect(await registry.obtain('report').tryLock(lease: minute), isFalse);
    now = now.add(const Duration(seconds: 21));
    expect(await registry.obtain('report').tryLock(lease: minute), isTrue);
  });

  test('wait: tries again until the lock is free, then gives up', () async {
    final real = DefaultLockRegistry(
      idleBetweenTries: const Duration(milliseconds: 10),
    );
    final first = real.obtain('report');
    expect(await first.tryLock(lease: minute), isTrue);
    final waiting = real
        .obtain('report')
        .tryLock(lease: minute, wait: const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await first.unlock();
    expect(await waiting, isTrue);

    final watch = Stopwatch()..start();
    expect(
      await real
          .obtain('report')
          .tryLock(lease: minute, wait: const Duration(milliseconds: 50)),
      isFalse,
    );
    expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(45));
  });

  test('misuse: an empty key, a lease that is not positive, a negative '
      'wait, renew or unlock of a lock not held', () async {
    expect(() => registry.obtain(''), throwsArgumentError);
    final lock = registry.obtain('report');
    await expectLater(
      lock.tryLock(lease: Duration.zero),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      lock.tryLock(lease: minute, wait: const Duration(seconds: -1)),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(lock.renew(minute), throwsStateError);
    await expectLater(lock.unlock(), throwsStateError);
    expect(await lock.tryLock(lease: minute), isTrue);
    await expectLater(lock.renew(Duration.zero), throwsA(isA<ArgumentError>()));
    await lock.unlock();
    await expectLater(lock.unlock(), throwsStateError);
  });

  test('without a clock of its own the leases count on a clock that never '
      'goes back', () async {
    final monotonic = DefaultLockRegistry();
    final holder = monotonic.obtain('report');
    expect(
      await holder.tryLock(lease: const Duration(milliseconds: 20)),
      isTrue,
    );
    expect(
      await monotonic.obtain('report').tryLock(lease: minute),
      isFalse,
    );
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(await monotonic.obtain('report').tryLock(lease: minute), isTrue);
  });
}
