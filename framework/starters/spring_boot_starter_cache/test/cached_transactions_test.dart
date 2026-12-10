// The cache annotations and transactions: the cache advice is inside the
// retries and outside the transaction (AdvisorOrder), so a hit opens no
// transaction and a failed attempt caches nothing; inside a transaction
// the call joins, what the annotations put, evict or clear waits for its
// commit (spring.cache.transaction-aware, on by default).
// The hand-written proxy uses `this.` like generated code does.
// ignore_for_file: unnecessary_this
import 'dart:async';

import 'package:spring_boot_starter_cache/spring_auto_configuration.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'books.dart';
import 'support/transactions.dart';

const _quick = Duration(milliseconds: 1);

class Stock {
  int calls = 0;

  @Cacheable('stock')
  @Retryable(delay: _quick)
  Future<int> count(String isbn) async {
    calls++;
    await Future<void>.delayed(_quick);
    if (calls == 1) {
      throw TimeoutException('slow');
    }
    return 40 + calls;
  }
}

const _target = AopTarget('Stock', types: ['Stock']);

final _proxies = AopProxyFactory(
  signatures: const [
    MethodSignature.of(
      'count',
      _target,
      returnType: 'Future',
      parameterTypes: ['String'],
      parameterNames: ['isbn'],
      annotations: [
        Cacheable('stock'),
        Retryable(delay: _quick),
      ],
      annotationTypes: ['Cacheable', 'Retryable'],
    ),
  ],
  create: (target, invoker) => _$StockProxy(target as Stock, invoker),
);

class _$StockProxy implements Stock {
  _$StockProxy(this._target, this._invoker);

  final Stock _target;
  final ProxyInvoker _invoker;

  @override
  int get calls => _target.calls;

  @override
  set calls(int value) => _target.calls = value;

  @override
  Future<int> count(String isbn) => this._invoker.invokeAsync<int>(
    proxy: this,
    target: this._target,
    methodIndex: 0,
    arguments: [isbn],
    original: (args) => this._target.count(args[0]! as String),
  );
}

// What `@Transactional` does around a call, for these tests: it joins the
// transaction that runs, else runs the call in a new one; [atEnd] runs in
// it, after the method.
final class _TransactionAdvice implements MethodInterceptor {
  _TransactionAdvice(this.transactions, this.atEnd);

  final Transactions transactions;
  final void Function() atEnd;

  @override
  Object? invoke(MethodInvocation invocation) {
    if (transactions.transactionKey != null) {
      return invocation.proceed();
    }
    return transactions.run((_) async {
      final result = await (invocation.proceed()! as Future<Object?>);
      atEnd();
      return result;
    });
  }
}

void main() {
  group('the order of the advice', () {
    late Transactions transactions;
    late InMemoryCacheManager manager;
    late Stock stock;
    late Stock proxy;
    late List<Object?> cachedAtCommit;

    Cache cache() => manager.getCache('stock')!;

    setUp(() {
      transactions = Transactions();
      manager = InMemoryCacheManager();
      cachedAtCommit = [];
      final advisors = [
        DefaultPointcutAdvisor(
          const TruePointcut(),
          _TransactionAdvice(
            transactions,
            () => cachedAtCommit.add(cache().get('1')?.value),
          ),
          order: AdvisorOrder.transaction,
        ),
        DefaultPointcutAdvisor(
          const CacheAnnotationPointcut(),
          CacheInterceptor(
            cacheManager: manager,
            transactionLifecycleRegistry: transactions,
          ),
          order: AdvisorOrder.cache,
        ),
        DefaultPointcutAdvisor(
          const RetryablePointcut(),
          RetryInterceptor(),
          order: AdvisorOrder.retry,
        ),
      ]..sort((a, b) => a.order.compareTo(b.order));
      stock = Stock();
      proxy = _proxies.createProxy(stock, advisors) as Stock;
    });

    test('the retries, then the cache, then the transaction', () {
      expect(AdvisorOrder.retry, lessThan(AdvisorOrder.cache));
      expect(AdvisorOrder.cache, lessThan(AdvisorOrder.transaction));
    });

    test('each attempt is a new transaction; the value is stored once the '
        'transaction of the attempt that succeeds has committed', () async {
      expect(await proxy.count('1'), 42);
      expect(stock.calls, 2);
      expect(transactions.begun, 2);
      expect(cachedAtCommit, [null]);
      expect(cache().get('1')?.value, 42);
    });

    test('a hit opens no transaction', () async {
      await proxy.count('1');
      expect(transactions.begun, 2);
      expect(await proxy.count('1'), 42);
      expect(await proxy.count('1'), 42);
      expect(transactions.begun, 2);
      expect(stock.calls, 2);
    });

    test('a call that joins an outer transaction stores its value when the '
        'outer one commits', () async {
      stock.calls = 1;
      await transactions.run((_) async {
        expect(await proxy.count('1'), 42);
        expect(cache().get('1'), isNull);
      });
      expect(transactions.begun, 1);
      expect(cache().get('1')?.value, 42);
    });

    test('nothing is stored when the outer transaction rolls back', () async {
      stock.calls = 1;
      await transactions.run((_) => proxy.count('1'), commit: false);
      expect(cache().get('1'), isNull);
    });
  });

  group('the annotations inside a transaction', () {
    late Transactions transactions;
    late InMemoryCacheManager manager;
    late CacheInterceptor interceptor;
    late Books books;
    late Books proxy;

    Cache cache(String name) => manager.getCache(name)!;

    void start({bool transactionAware = true}) {
      interceptor = CacheInterceptor(
        cacheManager: manager,
        transactionLifecycleRegistry: transactions,
        transactionAware: transactionAware,
      );
      books = Books();
      proxy = booksProxyFactory.createProxy(books, [
        DefaultPointcutAdvisor(
          const CacheAnnotationPointcut(),
          interceptor,
        ),
      ]) as Books;
    }

    setUp(() {
      transactions = Transactions();
      manager = InMemoryCacheManager();
      start();
    });

    test('@Cacheable stores the result when the transaction commits', () async {
      await transactions.run((_) {
        expect(proxy.find('1'), 'title of 1');
        expect(cache('books').get('1'), isNull);
      });
      expect(cache('books').get('1')?.value, 'title of 1');
      expect(proxy.find('1'), 'title of 1');
      expect(proxy.count('find'), 1);
    });

    test('@Cacheable stores nothing when the transaction rolls back', () async {
      await transactions.run((_) => proxy.find('1'), commit: false);
      expect(cache('books').get('1'), isNull);
    });

    test('an async @Cacheable stores its value when the transaction '
        'commits', () async {
      await transactions.run((_) async {
        expect(await proxy.fetch('1'), 'fetched 1');
        expect(cache('async').get('1'), isNull);
      });
      expect(cache('async').get('1')?.value, 'fetched 1');
    });

    test('@CachePut waits for the commit; until then the others read the '
        'old entry', () async {
      cache('books').put('1', 'old');
      await transactions.run((_) {
        proxy.save('1', 'new');
        expect(transactions.outside(() => proxy.find('1')), 'old');
      });
      expect(cache('books').get('1')?.value, 'new');
    });

    test('@CacheEvict waits for the commit; the transaction itself misses '
        'the entry', () async {
      cache('books').put('1', 'old');
      await transactions.run((_) {
        proxy.delete('1');
        expect(transactions.outside(() => proxy.find('1')), 'old');
        expect(proxy.find('1'), 'title of 1');
      });
      expect(proxy.count('find'), 1);
      // The eviction, then what the transaction's own call stored.
      expect(cache('books').get('1')?.value, 'title of 1');
    });

    test('an eviction before the call (beforeInvocation) waits for the '
        'commit too, though the call fails', () async {
      cache('books')
        ..put('1', 'one')
        ..put('2', 'two');
      await transactions.run((_) {
        expect(proxy.reload, throwsStateError);
        expect(cache('books').get('2')?.value, 'two');
      });
      expect(cache('books').get('1'), isNull);
      expect(cache('books').get('2'), isNull);
    });

    test('outside a transaction every write is made at once', () {
      proxy.find('1');
      expect(cache('books').get('1')?.value, 'title of 1');
      proxy.delete('1');
      expect(cache('books').get('1'), isNull);
    });

    test('transactionAware: false makes every write at once', () async {
      start(transactionAware: false);
      expect(interceptor.transactionLifecycleRegistry, isNull);
      await transactions.run((_) {
        proxy.find('1');
        expect(cache('books').get('1')?.value, 'title of 1');
      });
    });

    test('without a registry every write is made at once', () async {
      final plain = CacheInterceptor(cacheManager: manager);
      expect(plain.transactionLifecycleRegistry, isNull);
      final direct = booksProxyFactory.createProxy(Books(), [
        DefaultPointcutAdvisor(const CacheAnnotationPointcut(), plain),
      ]) as Books;
      await transactions.run((_) {
        direct.find('1');
        expect(cache('books').get('1')?.value, 'title of 1');
      });
    });

    test('a cache the manager already makes transaction-aware is used as '
        'it is', () async {
      final aware = TransactionAwareCacheManagerProxy(manager, transactions);
      interceptor = CacheInterceptor(
        cacheManager: aware,
        transactionLifecycleRegistry: transactions,
      );
      proxy = booksProxyFactory.createProxy(Books(), [
        DefaultPointcutAdvisor(
          const CacheAnnotationPointcut(),
          interceptor,
        ),
      ]) as Books;
      await transactions.run((_) {
        proxy.find('1');
        expect(cache('books').get('1'), isNull);
      });
      expect(cache('books').get('1')?.value, 'title of 1');
    });

    group('sync', () {
      test('callers in different transactions do not share a call', () async {
        final first = transactions.run((_) => proxy.fetchShared('1'));
        final firstCall = books.pending['1']!;
        final second = transactions.run((_) => proxy.fetchShared('1'));
        final secondCall = books.pending['1']!;
        expect(proxy.count('fetchShared'), 2);
        firstCall.complete('first');
        secondCall.complete('second');
        expect(await first, 'first');
        expect(await second, 'second');
      });

      test('callers in one transaction share it', () async {
        await transactions.run((_) async {
          final first = proxy.fetchShared('1');
          final second = proxy.fetchShared('1');
          expect(proxy.count('fetchShared'), 1);
          books.pending['1']!.complete('shared');
          expect(await first, 'shared');
          expect(await second, 'shared');
          expect(cache('async').get('1'), isNull);
        });
        expect(cache('async').get('1')?.value, 'shared');
      });
    });
  });

  group('the auto-configuration', () {
    late Transactions transactions;

    ApplicationContextRunner runner() => const ApplicationContextRunner()
        .withAutoConfiguration(springBootStarterCacheAutoConfiguration)
        .withUserConfiguration(
          BeanModule('app', [
            BeanDefinition<Books>(
              name: 'books',
              create: (_) => Books(),
              aopProxy: booksProxyFactory,
            ),
          ]),
        )
        .withBean<TransactionLifecycleRegistry>(() => transactions);

    setUp(() => transactions = Transactions());

    test('the interceptor takes the TransactionLifecycleRegistry bean; the '
        'writes wait for the commit by default', () async {
      await runner().runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBean<CacheProperties>().transactionAware, isTrue);
        expect(
          context.getBean<CacheInterceptor>().transactionLifecycleRegistry,
          same(transactions),
        );
        final books = context.getBean<Books>();
        final cache = context.getBean<CacheManager>().getCache('books')!;
        await transactions.run((_) {
          books.find('1');
          expect(cache.get('1'), isNull);
        });
        expect(cache.get('1')?.value, 'title of 1');
      });
    });

    test(
      'spring.cache.transaction-aware=false makes every write at once',
      () async {
        await runner()
            .withPropertyValues(['spring.cache.transaction-aware=false'])
            .runAsync((context) async {
              expect(
                context
                    .getBean<CacheInterceptor>()
                    .transactionLifecycleRegistry,
                isNull,
              );
              final books = context.getBean<Books>();
              final cache = context.getBean<CacheManager>().getCache('books')!;
              await transactions.run((_) {
                books.find('1');
                expect(cache.get('1')?.value, 'title of 1');
              });
            });
      },
    );
  });
}
