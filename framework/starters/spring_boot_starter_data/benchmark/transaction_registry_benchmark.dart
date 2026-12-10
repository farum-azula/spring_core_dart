// What asking the data starter's TransactionLifecycleRegistry which
// transaction runs costs: outside every transaction, in one, three
// joined blocks deep, and in a requiresNew one inside another (the outer
// one hidden from it); and a @Cacheable hit through the cache starter's
// transaction-aware interceptor on an entry another transaction wrote,
// the read that asks the registry on every call (as a sync=true
// @Cacheable, a put and an eviction do). Not part of the tests; run with
//   dart run benchmark/transaction_registry_benchmark.dart
//   dart compile exe benchmark/transaction_registry_benchmark.dart -o /tmp/tr && /tmp/tr
//
// December 2026, Apple M5, AOT, run at background priority
// (`taskpolicy -b`, the efficiency cores), nanoseconds per call over
// 1 000 000 calls, the range of three runs: outside every transaction
// 23-34, in one 79-85, three joined blocks deep 191-212, requiresNew
// inside another 78-83; the hit on an entry another transaction wrote
// 1375-1553, three joined blocks deep 1612-1791. Before the lookup stopped
// allocating (a list of each scope's transactions and a set of the stores
// set aside, on every call), in runs interleaved with these: 36-40,
// 313-357, 615-622, 317-337, 1598-1762 and 2026-2259.
import 'dart:async';

import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

import '../test/transaction/support/recording_transaction_manager.dart';

const _calls = 1000000;

// What the loops read, printed at the end so the compiler keeps them.
var _seen = 0;

double _nanosPerCall(void Function() body, {int calls = _calls}) {
  for (var i = 0; i < calls ~/ 10; i++) {
    body();
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < calls; i++) {
    body();
  }
  watch.stop();
  return watch.elapsedMicroseconds * 1000 / calls;
}

class Titles {
  @Cacheable('titles')
  String find(String isbn) => 'title of $isbn';

  @CachePut('titles', key: '#isbn')
  String save(String isbn, String title) => title;
}

MethodSignature _method(
  String name,
  List<String> parameterNames,
  List<Object> annotations,
) => MethodSignature(
  name: name,
  declaringType: 'Titles',
  targetType: 'Titles',
  declaringTypes: const ['Titles'],
  returnType: 'String',
  parameterTypes: [for (final _ in parameterNames) 'String'],
  parameterNames: parameterNames,
  annotations: annotations,
  annotationTypes: [
    for (final annotation in annotations) annotation.runtimeType.toString(),
  ],
  targetTypes: const ['Titles'],
);

final _proxies = AopProxyFactory(
  signatures: [
    _method('find', ['isbn'], const [Cacheable('titles')]),
    _method(
      'save',
      ['isbn', 'title'],
      const [
        CachePut('titles', key: '#isbn'),
      ],
    ),
  ],
  create: (target, invoker) => _TitlesProxy(target as Titles, invoker),
);

// What the generator writes for [Titles].
class _TitlesProxy implements Titles {
  _TitlesProxy(this._target, this._invoker);

  final Titles _target;
  final ProxyInvoker _invoker;

  @override
  String find(String isbn) =>
      _invoker.invoke(
            proxy: this,
            target: _target,
            methodIndex: 0,
            arguments: [isbn],
            original: (_) => _target.find(isbn),
          )!
          as String;

  @override
  String save(String isbn, String title) =>
      _invoker.invoke(
            proxy: this,
            target: _target,
            methodIndex: 1,
            arguments: [isbn, title],
            original: (_) => _target.save(isbn, title),
          )!
          as String;
}

String _median(List<double> runs) {
  final sorted = [...runs]..sort();
  return sorted[sorted.length ~/ 2].toStringAsFixed(1);
}

Future<void> main() async {
  const TransactionLifecycleRegistry registry =
      DataTransactionLifecycleRegistry();
  final manager = RecordingTransactionManager();
  final required = TransactionTemplate(manager);
  final requiresNew = TransactionTemplate(
    manager,
    const TransactionDefinition(propagation: Propagation.requiresNew),
  );
  void ask() {
    if (registry.transactionKey != null) {
      _seen++;
    }
  }

  final results = <String, List<double>>{};
  void record(String name, double nanos) => (results[name] ??= []).add(nanos);

  for (var run = 0; run < 5; run++) {
    record('transactionKey, no transaction', _nanosPerCall(ask));
    await required.execute((_) {
      record('transactionKey, in a transaction', _nanosPerCall(ask));
    });
    await required.execute(
      (_) => required.execute(
        (_) => required.execute(
          (_) => required.execute((_) {
            record(
              'transactionKey, three joined blocks deep',
              _nanosPerCall(ask),
            );
          }),
        ),
      ),
    );
    await required.execute(
      (_) => requiresNew.execute((_) {
        record(
          'transactionKey, requiresNew inside another',
          _nanosPerCall(ask),
        );
      }),
    );

    final titles = _proxies.createProxy(Titles(), [
      DefaultPointcutAdvisor(
        const CacheAnnotationPointcut(),
        CacheInterceptor(
          cacheManager: InMemoryCacheManager(),
          cachePostProcessors: const [
            TransactionAwareCachePostProcessor(registry),
          ],
        ),
      ),
    ]) as Titles..find('1');
    // Another transaction holds a write of the entry read until the
    // loops are over: each read asks which transaction runs.
    final holding = Completer<void>();
    final holds = Completer<void>();
    final other = required.execute((_) async {
      titles.save('1', 'held');
      holds.complete();
      await holding.future;
    });
    await holds.future;
    record(
      'hit on an entry another transaction wrote',
      _nanosPerCall(() => titles.find('1'), calls: _calls ~/ 5),
    );
    await required.execute(
      (_) => required.execute(
        (_) => required.execute((_) {
          record(
            'the same, three joined blocks deep',
            _nanosPerCall(() => titles.find('1'), calls: _calls ~/ 5),
          );
        }),
      ),
    );
    holding.complete();
    await other;
  }
  for (final MapEntry(:key, :value) in results.entries) {
    // A benchmark prints its results.
    // ignore: avoid_print
    print('${key.padRight(46)} ${_median(value)} ns');
  }
  // What the loops read, so the compiler keeps them.
  // ignore: avoid_print
  print('(${_seen > 0})');
}
