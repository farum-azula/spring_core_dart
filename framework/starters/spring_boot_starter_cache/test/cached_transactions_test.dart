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
            cachePostProcessors: [
              TransactionAwareCachePostProcessor(transactions),
            ],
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

    void start() {
      interceptor = CacheInterceptor(
        cacheManager: manager,
        cachePostProcessors: [TransactionAwareCachePostProcessor(transactions)],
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

    test('without the TransactionAwareCachePostProcessor every write is made '
        'at once', () async {
      final plain = CacheInterceptor(cacheManager: manager);
      expect(plain.cachePostProcessors, isEmpty);
      final direct = booksProxyFactory.createProxy(Books(), [
        DefaultPointcutAdvisor(const CacheAnnotationPointcut(), plain),
      ]) as Books;
      await transactions.run((_) {
        direct.find('1');
        expect(cache('books').get('1')?.value, 'title of 1');
      });
    });

    test('what a listener of the commit writes is made at once, after the '
        'writes held for the commit', () async {
      await transactions.run((transaction) {
        proxy.save('1', 'held for the commit');
        transaction.listeners.add(
          _OnCommit(() {
            expect(transactions.transactionKey, isNull);
            proxy.save('1', 'written on the commit');
            expect(cache('books').get('1')?.value, 'written on the commit');
          }),
        );
      });
      expect(cache('books').get('1')?.value, 'written on the commit');
    });

    test('a listener of the commit that throws keeps no other from its '
        'end', () async {
      await expectLater(
        transactions.run((transaction) {
          transaction.listeners.add(
            _OnCommit(() => throw StateError('a listener failed')),
          );
          proxy.save('1', 'new');
        }),
        throwsStateError,
      );
      expect(cache('books').get('1')?.value, 'new');
    });

    test('a cache the manager already makes transaction-aware is used as '
        'it is', () async {
      final aware = TransactionAwareCacheManagerProxy(manager, transactions);
      interceptor = CacheInterceptor(
        cacheManager: aware,
        cachePostProcessors: [TransactionAwareCachePostProcessor(transactions)],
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

    // The starter's main module, and the module of
    // spring.cache.transaction-aware unless the build left it out.
    ApplicationContextRunner runner({bool inTheBuild = true}) {
      var runner = const ApplicationContextRunner().withAutoConfiguration(
        springBootStarterCacheAutoConfiguration,
      );
      if (inTheBuild) {
        runner = runner.withAutoConfiguration(
          springBootStarterCacheTransactionAwareAutoConfiguration,
          const AutoConfigurationModule(
            after: ['springBootStarterCacheAutoConfiguration'],
          ),
        );
      }
      return runner.withUserConfiguration(
        BeanModule('app', [
          BeanDefinition<Books>(
            name: 'books',
            create: (_) => Books(),
            aopProxy: booksProxyFactory,
          ),
        ]),
      );
    }

    Future<void> findInATransaction(
      AssertableApplicationContext context, {
      required bool heldForTheCommit,
    }) async {
      final books = context.getBean<Books>();
      final cache = context.getBean<CacheManager>().getCache('books')!;
      await transactions.run((_) {
        books.find('1');
        expect(cache.get('1'), heldForTheCommit ? isNull : isNotNull);
      });
      expect(cache.get('1')?.value, 'title of 1');
    }

    List<String> reported(List<SpringLogRecord> records) => [
      for (final record in records)
        if (record.message.contains('spring.cache.transaction-aware'))
          record.message,
    ];

    late List<SpringLogRecord> records;

    setUp(() {
      transactions = Transactions();
      records = [];
      addTearDown(SpringLog.listen(records.add));
    });

    test('with the TransactionLifecycleRegistry bean, the '
        'TransactionAwareCachePostProcessor holds the writes for the commit '
        'by default', () async {
      await runner()
          .withBean<TransactionLifecycleRegistry>(() => transactions)
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(context.getBean<CacheProperties>().transactionAware, isTrue);
            final processors = context
                .getBean<CacheInterceptor>()
                .cachePostProcessors;
            expect(processors, [isA<TransactionAwareCachePostProcessor>()]);
            expect(
              (processors.single as TransactionAwareCachePostProcessor)
                  .registry,
              same(transactions),
            );
            await findInATransaction(context, heldForTheCommit: true);
          });
      expect(reported(records), isEmpty);
    });

    test('spring.cache.transaction-aware=false leaves the bean out: every '
        'write at once', () async {
      await runner()
          .withBean<TransactionLifecycleRegistry>(() => transactions)
          .withPropertyValues(['spring.cache.transaction-aware=false'])
          .runAsync((context) async {
            expect(
              context.context.containsBeanDefinition(
                TransactionAwareCachePostProcessor.beanName,
              ),
              isFalse,
            );
            expect(
              context.getBean<CacheInterceptor>().cachePostProcessors,
              isEmpty,
            );
            await findInATransaction(context, heldForTheCommit: false);
          });
    });

    test('without a TransactionLifecycleRegistry bean there is no '
        'TransactionAwareCachePostProcessor', () async {
      await runner().runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(
          context.getBean<CacheInterceptor>().cachePostProcessors,
          isEmpty,
        );
      });
    });

    test(
      'a build without the module: every write at once, and '
      'spring.cache.transaction-aware=true is reported at the start',
      () async {
        await runner(inTheBuild: false)
            .withBean<TransactionLifecycleRegistry>(() => transactions)
            .withPropertyValues(['spring.cache.transaction-aware=true'])
            .runAsync((context) async {
              expect(context.startupFailure, isNull);
              expect(
                context.getBean<CacheInterceptor>().cachePostProcessors,
                isEmpty,
              );
              await findInATransaction(context, heldForTheCommit: false);
            });
        expect(reported(records), [
          allOf(
            contains('this build has no transaction-aware caches'),
            contains('without a profile and run build_runner again'),
          ),
        ]);
      },
    );

    test('a build without the module and without the property reports '
        'nothing', () async {
      await runner(inTheBuild: false)
          .withBean<TransactionLifecycleRegistry>(() => transactions)
          .runAsync((context) async {
            await findInATransaction(context, heldForTheCommit: false);
          });
      expect(reported(records), isEmpty);
    });

    test('a CachePostProcessor bean of the application comes before the '
        "starter's, whose decorator is then in front of what it "
        'returns', () async {
      final seen = <String>[];
      await runner()
          .withBean<TransactionLifecycleRegistry>(() => transactions)
          .withBean<CachePostProcessor>(() => _Naming('mine', seen))
          .runAsync((context) async {
            expect(context.getBean<CacheInterceptor>().cachePostProcessors, [
              isA<_Naming>(),
              isA<TransactionAwareCachePostProcessor>(),
            ]);
            await findInATransaction(context, heldForTheCommit: true);
          });
      expect(seen, ['mine: InMemoryCache']);
    });
  });

  group('the application started by springBootTest, its build without the '
      'module of spring.cache.transaction-aware', () {
    final transactions = Transactions();
    final records = <SpringLogRecord>[];
    // Before springBootTest's own setUpAll, which starts the application.
    late void Function() stopListening;
    setUpAll(() => stopListening = SpringLog.listen(records.add));
    tearDownAll(() => stopListening());
    final app = springBootTest(
      SpringApplication(
        [
          BeanModule('app', [
            BeanDefinition<Books>(
              name: 'books',
              create: (_) => Books(),
              aopProxy: booksProxyFactory,
            ),
            BeanDefinition<TransactionLifecycleRegistry>(
              name: 'transactionLifecycleRegistry',
              create: (_) => transactions,
            ),
          ]),
        ],
        autoConfigurations: [
          springBootAutoConfiguration,
          springBootStarterCacheAutoConfiguration,
        ],
      ),
      properties: {
        'spring.main.banner-mode': 'off',
        'spring.cache.transaction-aware': 'true',
      },
    );

    test('the property set where the build does not read it is reported at '
        'the start', () {
      expect(
        [
          for (final record in records)
            if (record.message.contains('no transaction-aware caches'))
              record.level,
        ],
        [SpringLogLevel.warning],
      );
    });

    test('the writes of a transaction are made at once', () async {
      final books = app.getBean<Books>();
      final cache = app.getBean<CacheManager>().getCache('books')!;
      await transactions.run((_) {
        books.find('2');
        expect(cache.get('2')?.value, 'title of 2');
      });
    });
  });

  group('the application started by springBootTest, with the module', () {
    final transactions = Transactions();
    final app = springBootTest(
      SpringApplication(
        [
          BeanModule('app', [
            BeanDefinition<Books>(
              name: 'books',
              create: (_) => Books(),
              aopProxy: booksProxyFactory,
            ),
            BeanDefinition<TransactionLifecycleRegistry>(
              name: 'transactionLifecycleRegistry',
              create: (_) => transactions,
            ),
          ]),
        ],
        autoConfigurations: [
          springBootAutoConfiguration,
          springBootStarterCacheAutoConfiguration,
          springBootStarterCacheTransactionAwareAutoConfiguration,
        ],
      ),
      properties: {'spring.main.banner-mode': 'off'},
    );

    test('the writes wait for the commit; what a listener of the commit '
        'writes is made at once', () async {
      final books = app.getBean<Books>();
      final cache = app.getBean<CacheManager>().getCache('books')!;
      await transactions.run((transaction) {
        books.save('3', 'held for the commit');
        expect(cache.get('3'), isNull);
        transaction.listeners.add(
          _OnCommit(() => books.save('3', 'written on the commit')),
        );
      });
      expect(cache.get('3')?.value, 'written on the commit');
    });

    test('a rollback evicts what the transaction wrote', () async {
      final books = app.getBean<Books>();
      final cache = app.getBean<CacheManager>().getCache('books')!
        ..put('4', 'before');
      await expectLater(
        transactions.run<void>((_) {
          books.save('4', 'never committed');
          throw StateError('rolled back');
        }),
        throwsStateError,
      );
      expect(cache.get('4'), isNull);
    });
  });
}

// A listener of a transaction's end that runs [body] on its commit.
final class _OnCommit implements TransactionLifecycleListener {
  _OnCommit(this.body);

  final void Function() body;

  @override
  void savepoint(Object savepoint) {}

  @override
  void savepointRollback(Object savepoint) {}

  @override
  void afterCommit() => body();

  @override
  void afterRollbackOrUnknown() {}
}

// A CachePostProcessor that notes the caches it is given and keeps them.
final class _Naming implements CachePostProcessor {
  _Naming(this.name, this.seen);

  final String name;
  final List<String> seen;

  @override
  Cache postProcessCache(Cache cache, CacheErrorHandler errorHandler) {
    seen.add('$name: ${cache.runtimeType}');
    return cache;
  }
}
