import 'package:spring_core_dart/src/core/lock/lock_registry.dart';

/// The locks of one process: a [LockRegistry] whose locks exclude the
/// holders of this registry, and nobody else.
///
/// For an application that runs once (one server, one isolate), for tests,
/// and for work that only this process must not do twice at once. Every
/// other instance of the application has a registry of its own: use a
/// shared one (`JdbcLockRegistry`, or a `LockRegistry` of your own) when
/// several run. The leases count on a clock that never goes back, unless
/// `now:` gives another one (a test's fake clock).
///
/// ```dart
/// final registry = DefaultLockRegistry();
/// final lock = registry.obtain('rebuild-index');
/// if (await lock.tryLock(lease: const Duration(minutes: 1))) { ... }
/// ```
///
/// Spring Integration (Java): `DefaultLockRegistry`, whose locks are
/// `ReentrantLock`s of the JVM without a lease; here they have one, so
/// they behave like the shared registries' (a holder that never unlocks
/// frees the lock when its lease runs out).
final class DefaultLockRegistry implements LockRegistry {
  /// A registry on [now] (by default a clock that never goes back) that
  /// tries a busy lock again every [idleBetweenTries] while a
  /// [DistributedLock.tryLock] waits.
  DefaultLockRegistry({
    DateTime Function()? now,
    this.idleBetweenTries = const Duration(milliseconds: 100),
  }) : _time = now == null
           ? _monotonic()
           : (() => Duration(microseconds: now().microsecondsSinceEpoch));

  static Duration Function() _monotonic() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// How long a waiting [DistributedLock.tryLock] pauses between tries.
  final Duration idleBetweenTries;

  final Duration Function() _time;

  // The holder and the end of the lease of each lock taken.
  final _leases = <String, ({Object holder, Duration end})>{};

  @override
  DistributedLock obtain(String key) {
    if (key.isEmpty) {
      throw ArgumentError.value(key, 'key', 'A lock has a key');
    }
    return _DefaultLock(this, key);
  }

  bool _take(_DefaultLock lock, Duration lease) {
    final now = _time();
    final current = _leases[lock.key];
    if (current != null &&
        !identical(current.holder, lock) &&
        current.end > now) {
      return false;
    }
    _leases[lock.key] = (holder: lock, end: now + lease);
    return true;
  }

  bool _renew(_DefaultLock lock, Duration lease) {
    final current = _leases[lock.key];
    if (current == null || !identical(current.holder, lock)) {
      return false;
    }
    _leases[lock.key] = (holder: lock, end: _time() + lease);
    return true;
  }

  bool _release(_DefaultLock lock) {
    final current = _leases[lock.key];
    if (current == null || !identical(current.holder, lock)) {
      return false;
    }
    _leases.remove(lock.key);
    return true;
  }
}

final class _DefaultLock implements DistributedLock {
  _DefaultLock(this._registry, this.key);

  final DefaultLockRegistry _registry;

  @override
  final String key;

  var _held = false;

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
      if (_registry._take(this, lease)) {
        return _held = true;
      }
      _held = false;
      if (left <= Duration.zero) {
        return false;
      }
      final pause = left < _registry.idleBetweenTries
          ? left
          : _registry.idleBetweenTries;
      await Future<void>.delayed(pause);
      left -= pause;
    }
  }

  @override
  Future<void> renew(Duration lease) async {
    _checkLease(lease);
    _checkHeld('renew');
    if (!_registry._renew(this, lease)) {
      _held = false;
      throw LockLostException(key);
    }
  }

  @override
  Future<void> unlock() async {
    _checkHeld('unlock');
    _held = false;
    if (!_registry._release(this)) {
      throw LockLostException(key);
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

  @override
  String toString() => "DistributedLock('$key', ${_held ? 'held' : 'free'})";
}

// Throws an [ArgumentError] when [lease] is not positive.
void _checkLease(Duration lease) {
  if (lease <= Duration.zero) {
    throw ArgumentError.value(lease, 'lease', 'must be positive');
  }
}
