/// Hands out locks by key: a lock taken through one registry is held for
/// every process that shares the registry's store (a table of the
/// application's database, a key in Redis), so work that must happen once
/// for the application, not once per server, runs on one of them.
///
/// [obtain] gives a [DistributedLock], which is held for a lease: a holder
/// that dies without unlocking frees the lock when its lease runs out, so
/// no server waits for a dead one forever. `@Scheduled` methods take a
/// lock of their own before each run with
/// `spring.task.scheduling.lock.enabled: true`; code takes one itself:
///
/// ```dart
/// @Service()
/// class Reports {
///   Reports(this.locks);
///   final LockRegistry locks;
///
///   Future<void> monthly() async {
///     final lock = locks.obtain('report:monthly');
///     if (!await lock.tryLock(lease: const Duration(minutes: 5))) {
///       return; // another server makes it
///     }
///     try {
///       await build();
///     } finally {
///       await lock.unlock();
///     }
///   }
/// }
/// ```
///
/// The implementations: `DefaultLockRegistry` (this process only),
/// `JdbcLockRegistry` (the data starter: a table of the application's SQL
/// database), or an application's own over any store.
///
/// Spring Integration (Java): `LockRegistry`, whose `obtain(Object lockKey)`
/// gives a `java.util.concurrent.locks.Lock`:
/// ```java
/// Lock lock = registry.obtain("report:monthly");
/// if (lock.tryLock()) {
///   try { build(); } finally { lock.unlock(); }
/// }
/// ```
abstract interface class LockRegistry {
  /// The lock on [key], as a new holder: the lock it gives excludes every
  /// other lock of the key, from this registry or another one on the same
  /// store, including another one [obtain] gave for the same key.
  ///
  /// Spring's registry gives the same lock for a key, and its threads are
  /// the holders; a Dart isolate has no threads to tell holders apart, so
  /// the lock object is the holder. Keep it for as long as the work it
  /// guards goes on. Throws an [ArgumentError] for an empty [key].
  DistributedLock obtain(String key);
}

/// A lock that [LockRegistry.obtain] gives: one holder at a time across
/// every process that shares the registry's store, for a lease.
///
/// [tryLock] takes it for a lease and does not wait unless told to;
/// [renew] extends the lease of work that goes on; [unlock] gives it up.
/// When the lease runs out the lock is free for another holder: a holder
/// whose work outlasts its lease renews it before it ends. [renew] and
/// [unlock] throw a [LockLostException] when another holder took the lock
/// meanwhile (the work was not guarded the whole time).
///
/// ```dart
/// final lock = registry.obtain('import');
/// if (await lock.tryLock(lease: const Duration(minutes: 1))) {
///   try {
///     for (final batch in batches) {
///       await import(batch);
///       await lock.renew(const Duration(minutes: 1)); // still mine
///     }
///   } finally {
///     await lock.unlock();
///   }
/// }
/// ```
///
/// Spring Integration (Java): `DistributedLock` (a `Lock` with a time to
/// live: `tryLock(long time, TimeUnit unit, Duration ttl)`), and
/// `RenewableLockRegistry.renewLock(key, ttl)` for [renew].
abstract interface class DistributedLock {
  /// The key the lock was obtained for.
  String get key;

  /// Takes the lock for [lease] from now when no other holder has it: it
  /// is free, or the lease of its holder ran out. Returns `true` when this
  /// holder has it now, `false` when another holder still had it after
  /// [wait] (at once by default; with a wait it tries again now and then).
  ///
  /// A lock this holder has already is taken again with the new lease, as
  /// a Java `ReentrantLock` is by its thread (Dart counts no holds: one
  /// [unlock] gives it up). Throws an [ArgumentError] when [lease] is not
  /// positive or [wait] is negative; an error of the store is thrown as it
  /// is.
  Future<bool> tryLock({
    required Duration lease,
    Duration wait = Duration.zero,
  });

  /// Gives the lock held a new [lease] from now, for work that goes on.
  ///
  /// Throws a [StateError] when this holder does not have the lock (never
  /// taken, or given up), and a [LockLostException] when another holder
  /// took it after this one's lease ran out; the lock is then no longer
  /// this holder's. Throws an [ArgumentError] when [lease] is not positive.
  Future<void> renew(Duration lease);

  /// Gives the lock up, so another holder can take it at once.
  ///
  /// Throws a [StateError] when this holder does not have the lock, and a
  /// [LockLostException] when another holder took it after this one's
  /// lease ran out (Spring's `ConcurrentModificationException`): the work
  /// it guarded may have run in two places.
  Future<void> unlock();
}

/// Another holder took a [DistributedLock] after its holder's lease ran
/// out: what the lock guarded may have run in two places at once.
///
/// [DistributedLock.renew] and [DistributedLock.unlock] throw it. Give the
/// work a longer lease, or renew it more often.
///
/// Spring Integration (Java): the `ConcurrentModificationException` of
/// `unlock()` ("Lock was released in the store due to expiration") and the
/// `IllegalStateException` of `renewLock`.
final class LockLostException implements Exception {
  /// The loss of the lock on [key]; [message] says more.
  const LockLostException(this.key, [this.message]);

  /// The key of the lock lost.
  final String key;

  /// What happened, when the registry says more than the key.
  final String? message;

  @override
  String toString() =>
      "LockLostException: the lock '$key' was taken by another holder after "
      'its lease ran out, so what it guarded may have run twice at once; '
      'give a longer lease or renew it sooner'
      '${message == null ? '' : ' ($message)'}';
}
