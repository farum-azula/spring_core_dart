// What a cached call costs with the transaction-aware cache on: a
// @Cacheable hit through the proxy without a TransactionLifecycleRegistry,
// with one and no transaction holding writes, while another transaction
// holds writes (of other entries, then of the one read: only then does a
// read ask which transaction runs), and inside a transaction that wrote;
// and a @CachePut whose put waits for the commit, beside one made at
// once. The registry here is the tests' (a zone value); the data
// starter's walks its transaction scopes instead. Not part of the tests;
// run with
//   dart run benchmark/cache_hit_benchmark.dart
//   dart compile exe benchmark/cache_hit_benchmark.dart -o /tmp/ch && /tmp/ch
//
// December 2026, Apple M5, AOT, nanoseconds per call (medians of 5 runs of
// 200 000 calls, three runs): a hit without a registry 261-277, with one
// 270-288, while another transaction holds writes 279-300 (on the entry
// read 283-307), inside a transaction that wrote 276-297. A @CachePut
// (a SpEL key) 20 000-21 000 either way: holding the put until the commit,
// the commit included, costs nothing measurable beside the expression.
// The data starter's registry answers which transaction runs in about
// 230 ns (JIT), asked only for an entry a transaction holding writes wrote
// and for a sync=true @Cacheable.
import 'dart:async';

import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

import '../test/books.dart';
import '../test/support/transactions.dart';

const _calls = 200000;

double _nanosPerCall(void Function(int i) body) {
  for (var i = 0; i < _calls ~/ 10; i++) {
    body(i);
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < _calls; i++) {
    body(i);
  }
  watch.stop();
  return watch.elapsedMicroseconds * 1000 / _calls;
}

Books _proxy(CacheManager manager, Transactions? transactions) =>
    booksProxyFactory.createProxy(Books(), [
      DefaultPointcutAdvisor(
        const CacheAnnotationPointcut(),
        CacheInterceptor(
          cacheManager: manager,
          transactionLifecycleRegistry: transactions,
        ),
      ),
    ]) as Books;

String _median(List<double> runs) {
  final sorted = [...runs]..sort();
  return sorted[sorted.length ~/ 2].toStringAsFixed(0);
}

Future<void> main() async {
  final transactions = Transactions();
  final results = <String, List<double>>{};
  void record(String name, double nanos) => (results[name] ??= []).add(nanos);

  for (var run = 0; run < 5; run++) {
    final plain = _proxy(InMemoryCacheManager(), null)..find('1');
    record('hit, no registry', _nanosPerCall((_) => plain.find('1')));

    final aware = _proxy(InMemoryCacheManager(), transactions)..find('1');
    record('hit, no transaction', _nanosPerCall((_) => aware.find('1')));

    // Another transaction holds a write until the loop is over.
    final holding = Completer<void>();
    final holds = Completer<void>();
    final other = transactions.run((_) async {
      aware
        ..save('other', 'title')
        ..save('written', 'title');
      holds.complete();
      await holding.future;
    });
    await holds.future;
    record(
      'hit, another transaction holds writes',
      _nanosPerCall((_) => aware.find('1')),
    );
    aware.find('written');
    record(
      'hit on an entry another transaction wrote',
      _nanosPerCall((_) => aware.find('written')),
    );
    await transactions.run((_) {
      aware.save('2', 'title');
      record(
        'hit, inside a transaction that wrote',
        _nanosPerCall((_) => aware.find('1')),
      );
    });
    holding.complete();
    await other;

    final atOnce = _proxy(InMemoryCacheManager(), transactions);
    final watch = Stopwatch()..start();
    for (var i = 0; i < _calls; i++) {
      atOnce.save('$i', 'title');
    }
    record(
      'put at once (outside a transaction)',
      watch.elapsedMicroseconds * 1000 / _calls,
    );
    final held = _proxy(InMemoryCacheManager(), transactions);
    watch
      ..reset()
      ..start();
    await transactions.run((_) {
      for (var i = 0; i < _calls; i++) {
        held.save('$i', 'title');
      }
    });
    record(
      'put held until the commit, commit included',
      watch.elapsedMicroseconds * 1000 / _calls,
    );
  }
  for (final MapEntry(:key, :value) in results.entries) {
    // A benchmark prints its results.
    // ignore: avoid_print
    print('${key.padRight(46)} ${_median(value)} ns');
  }
}
