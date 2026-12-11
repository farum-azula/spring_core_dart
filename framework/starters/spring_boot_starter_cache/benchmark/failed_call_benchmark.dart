// What the eviction after a failed call costs: the calls that succeed (a
// hit, and a miss that runs the method and stores its result, of a method
// that returns a value and of one that returns a Future) take the paths
// the eviction touches, and must cost what they cost without it; a call
// that throws (a @CacheEvict(allEntries: true), which a failure does not
// clear, and an async @Cacheable, which has nothing to evict) pays for
// it. Not
// part of the tests; run with
//   dart compile exe benchmark/failed_call_benchmark.dart -o /tmp/fc && /tmp/fc
//
// December 2026, Apple M5, AOT, run at background priority
// (`taskpolicy -b`, the efficiency cores), nanoseconds per call (medians
// of 5 runs of 200 000 calls; three runs of the interceptor without the
// eviction and three with it, interleaved), without, then with: a hit
// 1337-1479, 1246-1391; a miss 1506-1732, 1547-1744; an async hit
// 2706-3150, 2773-2880; an async miss 3422-3985, 3359-3506: the same,
// within the noise. A @CacheEvict(allEntries: true) that throws
// 10 671-12 807, 13 471-14 600 (measured while a failure cleared its
// cache, which it no longer does); an async
// @Cacheable that fails 18 611-19 138, 20 054-20 211 (its error passes
// the handler that evicts, which has nothing to do). A call that succeeds
// allocates no more than before: the closure of an `any` and its context
// are gone from every call, and an async miss gives `chain` two tear-offs,
// which need no context, where it made a closure over one.
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

import '../test/books.dart';

const _calls = 200000;

double _nanosPerCall(void Function() body) {
  for (var i = 0; i < _calls ~/ 10; i++) {
    body();
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < _calls; i++) {
    body();
  }
  watch.stop();
  return watch.elapsedMicroseconds * 1000 / _calls;
}

Future<double> _nanosPerAsyncCall(Future<void> Function() body) async {
  for (var i = 0; i < _calls ~/ 10; i++) {
    await body();
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < _calls; i++) {
    await body();
  }
  watch.stop();
  return watch.elapsedMicroseconds * 1000 / _calls;
}

String _median(List<double> runs) {
  final sorted = [...runs]..sort();
  return sorted[sorted.length ~/ 2].toStringAsFixed(0);
}

Future<void> main() async {
  final results = <String, List<double>>{};
  void record(String name, double nanos) => (results[name] ??= []).add(nanos);

  for (var run = 0; run < 5; run++) {
    final manager = InMemoryCacheManager();
    final books = manager.getCache('books')!;
    final async = manager.getCache('async')!;
    final proxy = booksProxyFactory.createProxy(Books(), [
      DefaultPointcutAdvisor(
        const CacheAnnotationPointcut(),
        CacheInterceptor(cacheManager: manager),
      ),
    ]) as Books;

    // The warm-up of each measure makes its first call: a miss for a hit.
    record('hit', _nanosPerCall(() => proxy.find('1')));
    record(
      'miss, the result stored',
      _nanosPerCall(() {
        books.evict('1');
        proxy.find('1');
      }),
    );
    record('async hit', await _nanosPerAsyncCall(() => proxy.fetch('1')));
    record(
      'async miss, the result stored',
      await _nanosPerAsyncCall(() {
        async.evict('1');
        return proxy.fetch('1');
      }),
    );
    record(
      '@CacheEvict(allEntries) that throws',
      _nanosPerCall(() {
        try {
          proxy.clearAfter(fail: true);
        } on StateError {
          // The call fails on purpose.
        }
      }),
    );
    record(
      'async @Cacheable that fails',
      await _nanosPerAsyncCall(() async {
        try {
          await proxy.fetch('bad');
        } on StateError {
          // The call fails on purpose.
        }
      }),
    );
  }
  for (final MapEntry(:key, :value) in results.entries) {
    // A benchmark prints its results.
    // ignore: avoid_print
    print('${key.padRight(40)} ${_median(value)} ns');
  }
}
