import 'package:spring_boot_dart/spring_boot_dart.dart'
    show
        IsolateLocalState,
        Ordered,
        SpringLog,
        TransactionLifecycleListener,
        TransactionLifecycleRegistry;
import 'package:spring_boot_starter_cache/src/cache.dart';
import 'package:spring_boot_starter_cache/src/cache_error_handler.dart';
import 'package:spring_boot_starter_cache/src/cache_post_processor.dart';

const _log = SpringLog('spring.cache');

/// The [CachePostProcessor] of `spring.cache.transaction-aware`: every
/// cache the cache annotations use goes behind a
/// [TransactionAwareCacheDecorator] over [registry], so that inside a
/// transaction what they put, evict or clear waits for its commit. A cache
/// that already is one (from a [TransactionAwareCacheManagerProxy]) is
/// used as it is; the errors of the writes made when a transaction ends go
/// to the interceptor's `CacheErrorHandler`.
///
/// The starter's bean `transactionAwareCachePostProcessor`, when the
/// application has a [TransactionLifecycleRegistry] bean (the data
/// starter's) and `spring.cache.transaction-aware` is not `false`. Its
/// auto-configuration is in the build unless `application.yml` (or
/// `application.properties`) without a profile sets the property to
/// `false`: an application that turns it off there ships none of this
/// code. Give it to a `CacheInterceptor` you build yourself:
///
/// ```dart
/// final interceptor = CacheInterceptor(
///   cacheManager: InMemoryCacheManager(),
///   cachePostProcessors: [TransactionAwareCachePostProcessor(registry)],
/// );
/// ```
///
/// Spring (Java): none; Spring's annotations are transaction-aware when
/// the cache manager is (`TransactionAwareCacheManagerProxy`, or
/// `setTransactionAware(true)`).
final class TransactionAwareCachePostProcessor
    implements CachePostProcessor, Ordered {
  /// The decorators of the caches over [registry].
  const TransactionAwareCachePostProcessor(this.registry);

  /// The name of the starter's bean.
  static const String beanName = 'transactionAwareCachePostProcessor';

  /// What tells which transaction the code runs in.
  final TransactionLifecycleRegistry registry;

  /// Last ([Ordered.lowestPrecedence]; an application's
  /// `CachePostProcessor` of the default order is registered before it):
  /// the decorator is in front of what the others return, so their caches
  /// get the writes when the transaction commits, and the interceptor sees
  /// it as a [ReaderScopingCache].
  @override
  int get order => Ordered.lowestPrecedence;

  @override
  Cache postProcessCache(Cache cache, CacheErrorHandler errorHandler) =>
      switch (cache) {
        TransactionAwareCacheDecorator() => cache,
        _ => TransactionAwareCacheDecorator(
          cache,
          registry,
          errorHandler: errorHandler,
        ),
      };

  @override
  String toString() => 'TransactionAwareCachePostProcessor';
}

/// A [Cache] whose puts, evictions and clears wait for the commit of the
/// transaction the code runs in: nobody reads what the transaction has
/// not committed, and a transaction that does not commit leaves nothing
/// of its own in the cache.
///
/// Outside a transaction every call goes straight to [targetCache]. Inside
/// one (as [registry] tells):
///
/// - [put], [evict] and [clear] are written down, and made in
///   [targetCache] when the transaction commits, in the order they were
///   asked for;
/// - an entry the transaction has put or evicted, and every entry of a
///   cache it has cleared, is a miss for the transaction's own reads
///   ([get], and `retrieve` of an [AsyncCache]): a cached method runs
///   again and sees what the transaction wrote. Everybody else reads the
///   cache as it was;
/// - a transaction that does not commit stores nothing: what it would
///   have put or evicted is evicted instead, and what it would have
///   cleared is cleared. Its end may be unknown (a commit that failed may
///   have written), and a method it called may have committed a
///   transaction of its own (`Propagation.requiresNew`), so the entries it
///   touched cannot be trusted. A rollback to a savepoint does the same
///   with what was written after it, when the transaction ends;
/// - [putIfAbsent], [evictIfPresent] and [invalidate] act at once, as in
///   Spring: they answer what the cache holds now.
///
/// An [AsyncCache] stays one, and the key of a [KeyScopingCache] is the
/// one it keeps the entry under ([storedKey]). The transaction the code
/// runs in is its [readerScope]: `@Cacheable(sync: true)` callers in
/// different transactions do not share a computation.
///
/// Once the transaction's outcome is decided (its `afterCommit` and
/// `afterCompletion` callbacks run, and [registry] reports no transaction),
/// a write is made at once.
///
/// The cache annotations go through one for each cache they use when the
/// application has a transaction manager (the data starter's
/// `TransactionLifecycleRegistry` bean), unless
/// `spring.cache.transaction-aware` is `false` (see
/// [TransactionAwareCachePostProcessor]). Wrap a cache yourself for code
/// that writes to it by hand, or a whole manager with
/// [TransactionAwareCacheManagerProxy].
///
/// A write made when the transaction ends that fails goes to
/// [errorHandler]; without one, or when it throws, the error is logged to
/// `spring.cache`: the transaction has ended, there is no caller left to
/// fail, and the other listeners of its end still run. The log names the
/// cache and the type of the key, never the key: a key may hold an e-mail
/// address or a token.
///
/// ```dart
/// // A price corrected by hand inside a transaction: nobody reads it
/// // before the commit, and a rollback keeps it out of the cache.
/// final prices = TransactionAwareCacheDecorator(
///   cacheManager.getCache('prices')!,
///   registry,
/// );
/// await transactions.execute((_) async {
///   await repository.save(price);
///   prices.put(price.isbn, price.amount); // made after the commit
/// });
/// ```
///
/// Spring (Java): `TransactionAwareCacheDecorator`. Spring drops the
/// writes of a transaction that does not commit, and its reads find the
/// cache as it is (an entry the transaction evicted is still found).
final class TransactionAwareCacheDecorator
    implements KeyScopingCache, ReaderScopingCache {
  /// A decorator of [targetCache] for the transactions [registry] tells
  /// of; the errors of the writes made when a transaction ends go to
  /// [errorHandler]. An [AsyncCache] gives an [AsyncCache], and a
  /// decorator given as [targetCache] is replaced by its target.
  factory TransactionAwareCacheDecorator(
    Cache targetCache,
    TransactionLifecycleRegistry registry, {
    CacheErrorHandler? errorHandler,
  }) {
    final target = switch (targetCache) {
      final TransactionAwareCacheDecorator decorator => decorator.targetCache,
      _ => targetCache,
    };
    return target is AsyncCache
        ? _AsyncTransactionAwareCacheDecorator(target, registry, errorHandler)
        : TransactionAwareCacheDecorator._(target, registry, errorHandler);
  }

  TransactionAwareCacheDecorator._(
    this.targetCache,
    this.registry,
    this.errorHandler,
  );

  /// The cache that is read, and that the writes are made in.
  final Cache targetCache;

  /// What tells which transaction the code runs in.
  final TransactionLifecycleRegistry registry;

  /// Where the error of a write made when a transaction ends goes; `null`
  /// logs it.
  final CacheErrorHandler? errorHandler;

  @override
  String get name => targetCache.name;

  @override
  Object? storedKey(Object? key) => switch (targetCache) {
    final KeyScopingCache scoping => scoping.storedKey(key),
    _ => key,
  };

  /// The transaction the code runs in, as [registry] tells; `null` outside
  /// one.
  @override
  Object? get readerScope => registry.transactionKey;

  @override
  ValueWrapper? get(Object? key) => _hides(key) ? null : targetCache.get(key);

  @override
  void put(Object? key, Object? value) {
    if (_pending() case final writes?) {
      writes.add(_Put(this, key, value));
    } else {
      targetCache.put(key, value);
    }
  }

  @override
  ValueWrapper? putIfAbsent(Object? key, Object? value) =>
      targetCache.putIfAbsent(key, value);

  @override
  void evict(Object? key) {
    if (_pending() case final writes?) {
      writes.add(_Evict(this, key));
    } else {
      targetCache.evict(key);
    }
  }

  @override
  bool evictIfPresent(Object? key) => targetCache.evictIfPresent(key);

  @override
  void clear() {
    if (_pending() case final writes?) {
      writes.add(_Clear(this));
    } else {
      targetCache.clear();
    }
  }

  @override
  bool invalidate() => targetCache.invalidate();

  // The writes of the transaction the code runs in, made on first use;
  // null outside a transaction and once it has ended (a write then goes
  // to the cache at once).
  _TransactionWrites? _pending() {
    final transaction = registry.transactionKey;
    if (transaction == null) {
      return null;
    }
    final writes = _TransactionWrites.of(transaction, registry);
    return writes.ended ? null : writes;
  }

  // Whether the transaction the code runs in wrote the entry of [key]. Which
  // transaction runs is asked only for an entry that one of the
  // transactions holding writes wrote: a read of any other costs two map
  // lookups.
  bool _hides(Object? key) {
    final touched = _TransactionWrites.touched[name];
    if (touched == null) {
      return false;
    }
    final stored = storedKey(key);
    if (touched.clears == 0 && !touched.keys.containsKey(stored)) {
      return false;
    }
    final transaction = registry.transactionKey;
    if (transaction == null) {
      return false;
    }
    return _TransactionWrites.find(transaction)?.hides(name, stored) ?? false;
  }

  @override
  String toString() => 'TransactionAwareCacheDecorator($targetCache)';
}

// The decorator of an AsyncCache: it waits for the store as its target
// does.
final class _AsyncTransactionAwareCacheDecorator
    extends TransactionAwareCacheDecorator
    implements AsyncCache {
  _AsyncTransactionAwareCacheDecorator(
    AsyncCache super.targetCache,
    super.registry,
    super.errorHandler,
  ) : super._();

  AsyncCache get _target => targetCache as AsyncCache;

  @override
  bool get answersSynchronously => _target.answersSynchronously;

  @override
  Future<ValueWrapper?> retrieve(Object? key) => _hides(key)
      ? Future<ValueWrapper?>.syncValue(null)
      : _target.retrieve(key);
}

/// A [CacheManager] whose caches are those of [targetCacheManager], each
/// behind a [TransactionAwareCacheDecorator]: inside a transaction, what
/// is put, evicted or cleared through them waits for the commit.
///
/// The cache annotations need none: they wait for the commit with any
/// manager (`spring.cache.transaction-aware`). Wrap a manager when code
/// that reaches the caches by hand must wait too, or when the property
/// is off and some caches must still wait. The caches of the target are
/// found as it finds them; one decorator is kept per cache.
///
/// ```dart
/// @Configuration()
/// class CacheSetup {
///   // Code that evicts by hand inside a transaction waits for its
///   // commit too.
///   @Bean()
///   CacheManager cacheManager(TransactionLifecycleRegistry registry) =>
///       TransactionAwareCacheManagerProxy(
///         InMemoryCacheManager(cacheNames: ['books']),
///         registry,
///       );
/// }
/// ```
///
/// Spring (Java): `TransactionAwareCacheManagerProxy`, and the
/// `setTransactionAware(true)` of an
/// `AbstractTransactionSupportingCacheManager`, which the managers of this
/// starter do without.
final class TransactionAwareCacheManagerProxy
    implements CacheManager, IsolateLocalState {
  /// The caches of [targetCacheManager], waiting for the transactions
  /// [registry] tells of; the errors of the writes made when a
  /// transaction ends go to [errorHandler] (`null` logs them).
  TransactionAwareCacheManagerProxy(
    this.targetCacheManager,
    this.registry, {
    this.errorHandler,
  });

  /// The manager whose caches are decorated.
  final CacheManager targetCacheManager;

  /// What tells which transaction the code runs in.
  final TransactionLifecycleRegistry registry;

  /// Where the error of a write made when a transaction ends goes; `null`
  /// logs it.
  final CacheErrorHandler? errorHandler;

  final _decorators = Expando<TransactionAwareCacheDecorator>(
    'transaction-aware caches',
  );

  @override
  Cache? getCache(String name) {
    final cache = targetCacheManager.getCache(name);
    if (cache == null) {
      return null;
    }
    return _decorators[cache] ??= TransactionAwareCacheDecorator(
      cache,
      registry,
      errorHandler: errorHandler,
    );
  }

  @override
  Iterable<String> get cacheNames => targetCacheManager.cacheNames;

  @override
  String get isolateLocalState => switch (targetCacheManager) {
    final IsolateLocalState local => local.isolateLocalState,
    _ => '',
  };

  @override
  String toString() => 'TransactionAwareCacheManagerProxy($targetCacheManager)';
}

// What one transaction wrote through the transaction-aware caches, made
// when it ends. One per transaction, whichever decorators wrote: the
// reads of the transaction miss what any of them wrote to a cache of the
// same name.
final class _TransactionWrites implements TransactionLifecycleListener {
  static final _byTransaction = Expando<_TransactionWrites>(
    'transaction-aware cache writes',
  );

  // What all the transactions holding writes wrote, by cache name: a read
  // looks here before it asks which transaction runs.
  static final touched = <String, _Touched>{};

  static _TransactionWrites? find(Object transaction) =>
      _byTransaction[transaction];

  static _TransactionWrites of(
    Object transaction,
    TransactionLifecycleRegistry registry,
  ) {
    if (_byTransaction[transaction] case final existing?) {
      return existing;
    }
    final writes = _TransactionWrites();
    registry.registerListener(writes);
    _byTransaction[transaction] = writes;
    return writes;
  }

  final _writes = <_Write>[];

  // The savepoints made since the first write, with how many writes there
  // were then.
  final _savepoints = <(Object, int)>[];

  // The keys written, as the caches keep them, by cache name; the caches
  // cleared.
  final _keys = <String, Set<Object?>>{};
  final _cleared = <String>{};

  bool ended = false;

  void add(_Write write) {
    _writes.add(write);
    final name = write.cache.name;
    switch (write) {
      case _Clear():
        if (_cleared.add(name)) {
          (touched[name] ??= _Touched()).clears++;
        }
      case _Put(:final storedKey) || _Evict(:final storedKey):
        if ((_keys[name] ??= {}).add(storedKey)) {
          (touched[name] ??= _Touched()).keys.update(
            storedKey,
            (count) => count + 1,
            ifAbsent: () => 1,
          );
        }
    }
  }

  // Takes what this transaction wrote out of [touched].
  void _untouch() {
    for (final name in {..._keys.keys, ..._cleared}) {
      final caches = touched[name]!;
      if (_cleared.contains(name)) {
        caches.clears--;
      }
      for (final key in _keys[name] ?? const <Object?>{}) {
        final count = caches.keys[key]! - 1;
        if (count == 0) {
          caches.keys.remove(key);
        } else {
          caches.keys[key] = count;
        }
      }
      if (caches.clears == 0 && caches.keys.isEmpty) {
        touched.remove(name);
      }
    }
  }

  bool hides(String cache, Object? storedKey) =>
      !ended &&
      (_cleared.contains(cache) ||
          (_keys[cache]?.contains(storedKey) ?? false));

  @override
  void savepoint(Object savepoint) =>
      _savepoints.add((savepoint, _writes.length));

  @override
  void savepointRollback(Object savepoint) {
    final index = _savepoints.lastIndexWhere(
      (mark) => identical(mark.$1, savepoint),
    );
    // Registered after the savepoint: everything written came after it.
    final from = index < 0 ? 0 : _savepoints[index].$2;
    for (var i = from; i < _writes.length; i++) {
      _writes[i] = _writes[i].undone;
    }
    _savepoints.removeRange(index + 1, _savepoints.length);
  }

  @override
  void afterCommit() => _end(committed: true);

  @override
  void afterRollbackOrUnknown() => _end(committed: false);

  void _end({required bool committed}) {
    if (ended) {
      return;
    }
    ended = true;
    _untouch();
    final writes = [..._writes];
    _writes.clear();
    _savepoints.clear();
    _keys.clear();
    _cleared.clear();
    for (final write in writes) {
      (committed ? write : write.undone).make();
    }
  }
}

// What the transactions holding writes wrote to one cache: how many of
// them cleared it, and how many wrote each key.
final class _Touched {
  int clears = 0;
  final keys = <Object?, int>{};
}

// One write held until the transaction ends.
sealed class _Write {
  _Write(this.decorator);

  final TransactionAwareCacheDecorator decorator;

  Cache get cache => decorator.targetCache;

  // What is made instead when the transaction does not commit.
  _Write get undone;

  // Makes the write in the cache; an error goes to the error handler, or
  // to the log, which names the type of the key, never the key.
  void make();

  void _make(
    void Function() write,
    void Function(CacheErrorHandler handler, Object error, StackTrace trace)
    handle,
    String what,
  ) {
    try {
      write();
    } on Object catch (error, stackTrace) {
      if (decorator.errorHandler case final handler?) {
        try {
          handle(handler, error, stackTrace);
          return;
        } on Object {
          // The handler threw it again: there is no caller to fail.
        }
      }
      _log.error(
        "Cache '${cache.name}' failed to $what when the transaction ended",
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}

final class _Put extends _Write {
  _Put(super.decorator, this.key, this.value)
    : storedKey = decorator.storedKey(key);

  final Object? key;
  final Object? value;
  final Object? storedKey;

  @override
  _Write get undone => _Evict(decorator, key);

  @override
  void make() => _make(
    () => cache.put(key, value),
    (handler, error, trace) =>
        handler.handleCachePutError(error, trace, cache, storedKey, value),
    'put the entry with a key of type ${storedKey.runtimeType}',
  );
}

final class _Evict extends _Write {
  _Evict(super.decorator, this.key) : storedKey = decorator.storedKey(key);

  final Object? key;
  final Object? storedKey;

  @override
  _Write get undone => this;

  @override
  void make() => _make(
    () => cache.evict(key),
    (handler, error, trace) =>
        handler.handleCacheEvictError(error, trace, cache, storedKey),
    'evict the entry with a key of type ${storedKey.runtimeType}',
  );
}

final class _Clear extends _Write {
  _Clear(super.decorator);

  @override
  _Write get undone => this;

  @override
  void make() => _make(
    cache.clear,
    (handler, error, trace) =>
        handler.handleCacheClearError(error, trace, cache),
    'clear',
  );
}
