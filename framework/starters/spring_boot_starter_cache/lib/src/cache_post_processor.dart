import 'package:spring_boot_starter_cache/src/cache.dart';
import 'package:spring_boot_starter_cache/src/cache_error_handler.dart';

/// Changes the caches the cache annotations use: each cache that a
/// `CacheResolver` gives the `CacheInterceptor` goes through every
/// `CachePostProcessor` bean, by their order, once per cache, and the
/// annotations use what the last one returns.
///
/// The starter's own is the `TransactionAwareCachePostProcessor` of
/// `spring.cache.transaction-aware`, which puts every cache behind a
/// `TransactionAwareCacheDecorator`. Declare one as a bean to put the
/// caches the annotations use behind a cache of your own (one that counts,
/// logs or checks) without replacing the cache manager or the resolver,
/// whose caches code that reaches them by hand keeps as they are.
///
/// ```dart
/// // Every cache the annotations use, behind one that counts its puts.
/// @Component()
/// class CountingCaches implements CachePostProcessor {
///   final puts = <String, int>{};
///
///   @override
///   Cache postProcessCache(Cache cache, CacheErrorHandler errorHandler) =>
///       CountingCache(cache, puts);
/// }
/// ```
///
/// The interceptor looks the beans up at its first call, so a
/// `CachePostProcessor` and what it injects are created then, not with the
/// interceptor.
///
/// Spring (Java): none; Spring's `CacheInterceptor` uses the caches as the
/// resolver gives them, and a transaction-aware cache comes from a
/// transaction-aware cache manager.
abstract interface class CachePostProcessor {
  /// The cache the annotations use instead of [cache]: [cache] itself, or
  /// a cache in front of it. [errorHandler] is the interceptor's, for the
  /// errors of what the returned cache does later, when the call that
  /// asked for it has returned.
  Cache postProcessCache(Cache cache, CacheErrorHandler errorHandler);
}
