// The cache annotations beside @Transactional, with the data starter's
// transaction interceptor and the cache starter's: the cache advice is
// outside the transaction (AdvisorOrder), so a hit opens none and a miss
// is stored once its transaction has ended; inside an outer transaction
// the method joins, what the cache stores or evicts waits for the outer
// commit, and a transaction that does not commit stores nothing
// (spring.cache.transaction-aware, on by default).
// The hand-written proxy uses `this.` like generated code does.
// ignore_for_file: unnecessary_this
import 'dart:async';

import 'package:spring_boot_starter_cache/spring_auto_configuration.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'support/recording_transaction_manager.dart';

class Shelf {
  Shelf(this.events);

  final List<String> events;
  int calls = 0;

  @Cacheable('shelves')
  @Transactional()
  Future<int> count(String isbn) async {
    calls++;
    events.add('count $isbn');
    return 40 + calls;
  }

  @Cacheable('shelves')
  @Transactional(propagation: Propagation.requiresNew)
  Future<int> countAlone(String isbn) async {
    calls++;
    events.add('countAlone $isbn');
    return 40 + calls;
  }

  @CacheEvict('shelves')
  @Transactional()
  Future<void> restock(String isbn) async {
    events.add('restock $isbn');
    afterWrite?.call();
  }

  @CachePut('shelves')
  @Transactional()
  Future<int> recount(String isbn) async {
    calls++;
    events.add('recount $isbn');
    afterWrite?.call();
    return 40 + calls;
  }

  /// Runs once restock or recount has written, in its transaction: what
  /// the tests register for its end, or a failure of the method.
  void Function()? afterWrite;
}

const _target = AopTarget('Shelf', types: ['Shelf']);

MethodSignature _method(String name, List<Object> annotations) =>
    MethodSignature.of(
      name,
      _target,
      returnType: 'Future',
      parameterTypes: const ['String'],
      parameterNames: const ['isbn'],
      annotations: annotations,
      annotationTypes: [
        for (final annotation in annotations) '${annotation.runtimeType}',
      ],
    );

final _proxies = AopProxyFactory(
  signatures: [
    _method('count', const [Cacheable('shelves'), Transactional()]),
    _method('countAlone', const [
      Cacheable('shelves'),
      Transactional(propagation: Propagation.requiresNew),
    ]),
    _method('restock', const [CacheEvict('shelves'), Transactional()]),
    _method('recount', const [CachePut('shelves'), Transactional()]),
  ],
  create: (target, invoker) => _$ShelfProxy(target as Shelf, invoker),
);

class _$ShelfProxy implements Shelf {
  _$ShelfProxy(this._target, this._invoker);

  final Shelf _target;
  final ProxyInvoker _invoker;

  @override
  List<String> get events => _target.events;

  @override
  int get calls => _target.calls;

  @override
  set calls(int value) => _target.calls = value;

  @override
  void Function()? get afterWrite => _target.afterWrite;

  @override
  set afterWrite(void Function()? value) => _target.afterWrite = value;

  @override
  Future<int> count(String isbn) => this._invoker.invokeAsync<int>(
    proxy: this,
    target: this._target,
    methodIndex: 0,
    arguments: [isbn],
    original: (args) => this._target.count(args[0]! as String),
  );

  @override
  Future<int> countAlone(String isbn) => this._invoker.invokeAsync<int>(
    proxy: this,
    target: this._target,
    methodIndex: 1,
    arguments: [isbn],
    original: (args) => this._target.countAlone(args[0]! as String),
  );

  @override
  Future<void> restock(String isbn) => this._invoker.invokeAsync<void>(
    proxy: this,
    target: this._target,
    methodIndex: 2,
    arguments: [isbn],
    original: (args) => this._target.restock(args[0]! as String),
  );

  @override
  Future<int> recount(String isbn) => this._invoker.invokeAsync<int>(
    proxy: this,
    target: this._target,
    methodIndex: 3,
    arguments: [isbn],
    original: (args) => this._target.recount(args[0]! as String),
  );
}

// A synchronization of the application whose afterCommit runs [body].
final class _AfterCommit extends TransactionSynchronization {
  _AfterCommit(this.body);

  final FutureOr<void> Function() body;

  @override
  Future<void> afterCommit() async {
    await body();
  }
}

// A cache that writes down its writes beside the transactions' events.
final class _RecordingCache with CacheDefaults implements Cache {
  _RecordingCache(this.name, this.events);

  @override
  final String name;

  final List<String> events;
  final _entries = <Object?, Object?>{};

  @override
  ValueWrapper? get(Object? key) =>
      _entries.containsKey(key) ? ValueWrapper(_entries[key]) : null;

  @override
  void put(Object? key, Object? value) {
    events.add('put $name $key');
    _entries[key] = value;
  }

  @override
  void evict(Object? key) {
    events.add('evict $name $key');
    _entries.remove(key);
  }

  @override
  void clear() {
    events.add('clear $name');
    _entries.clear();
  }
}

BeanModule _app(RecordingTransactionManager manager) => BeanModule('app', [
  BeanDefinition<RecordingTransactionManager>(
    name: 'transactionManager',
    types: const [RecordingTransactionManager, PlatformTransactionManager],
    create: (_) => manager,
  ),
  BeanDefinition<CacheManager>(
    name: 'cacheManager',
    create: (_) =>
        SimpleCacheManager([_RecordingCache('shelves', manager.events)]),
  ),
  BeanDefinition<Shelf>(
    name: 'shelf',
    create: (_) => Shelf(manager.events),
    aopProxy: _proxies,
  ),
]);

void main() {
  late RecordingTransactionManager manager;

  setUp(() => manager = RecordingTransactionManager());

  Future<void> withShelf(
    FutureOr<void> Function(Shelf shelf) body, {
    List<String> properties = const [],
  }) => const ApplicationContextRunner()
      .withAutoConfiguration(springBootStarterDataAutoConfiguration)
      .withAutoConfiguration(springBootStarterCacheAutoConfiguration)
      .withAutoConfiguration(
        springBootStarterCacheTransactionAwareAutoConfiguration,
      )
      .withUserConfiguration(_app(manager))
      .withPropertyValues(properties)
      .runAsync((context) async {
        if (context.startupFailure case final failure?) {
          throw StateError('The application did not start: $failure');
        }
        await body(context.getBean<Shelf>());
      });

  TransactionTemplate template([
    Propagation propagation = Propagation.required,
  ]) => TransactionTemplate(
    manager,
    TransactionDefinition(propagation: propagation),
  );

  test('the advisors: the cache outside the transaction', () {
    expect(AdvisorOrder.cache, lessThan(AdvisorOrder.transaction));
  });

  test('a miss runs in its own transaction and is stored once that one has '
      'ended; a hit opens no transaction', () {
    return withShelf((shelf) async {
      expect(await shelf.count('1'), 41);
      expect(manager.events, [
        'begin 1',
        'count 1',
        'commit 1',
        'cleanup 1',
        'put shelves 1',
      ]);
      manager.events.clear();
      expect(await shelf.count('1'), 41);
      expect(await shelf.count('1'), 41);
      expect(manager.events, isEmpty);
    });
  });

  test('inside an outer transaction the method joins, the value is stored '
      'when the outer one commits', () {
    return withShelf((shelf) async {
      await template().execute((_) async {
        expect(await shelf.count('1'), 41);
        manager.events.add('the outer goes on');
      });
      expect(manager.calls, [
        'begin 1',
        'count 1',
        'the outer goes on',
        'commit 1',
        'put shelves 1',
      ]);
    });
  });

  test('an outer transaction that rolls back stores nothing: the key is '
      'evicted', () {
    return withShelf((shelf) async {
      await expectLater(
        template().execute<void>((_) async {
          await shelf.count('1');
          throw StateError('the order failed');
        }),
        throwsStateError,
      );
      expect(manager.calls, [
        'begin 1',
        'count 1',
        'rollback 1',
        'evict shelves 1',
      ]);
      expect(await shelf.count('1'), 42);
    });
  });

  test('@CacheEvict waits for the outer commit: until then the others read '
      'the entry, the transaction itself misses it', () {
    return withShelf((shelf) async {
      await shelf.count('1');
      manager.events.clear();
      final outside = Zone.current;
      await template().execute((_) async {
        await shelf.restock('1');
        expect(await outside.run(() => shelf.count('1')), 41);
        expect(await shelf.count('1'), 42);
      });
      expect(manager.calls, [
        'begin 2',
        'restock 1',
        'count 1',
        'commit 2',
        'evict shelves 1',
        'put shelves 1',
      ]);
    });
  });

  test('a method with a transaction of its own (requiresNew) inside one '
      'that rolls back: what it stored is evicted', () {
    return withShelf((shelf) async {
      await expectLater(
        template().execute<void>((_) async {
          await shelf.countAlone('1');
          throw StateError('the order failed');
        }),
        throwsStateError,
      );
      expect(manager.calls, [
        'begin 1',
        'begin 2',
        'countAlone 1',
        'commit 2',
        'rollback 1',
        'evict shelves 1',
      ]);
    });
  });

  test('a nested block that goes back to its savepoint: what the cache '
      'stored in it is evicted, what it stored before is put', () {
    return withShelf((shelf) async {
      await template().execute((_) async {
        await shelf.count('1');
        await expectLater(
          template(Propagation.nested).execute<void>((_) async {
            await shelf.count('2');
            throw StateError('this part failed');
          }),
          throwsStateError,
        );
      });
      expect(manager.calls, [
        'begin 1',
        'count 1',
        'savepoint 1 #1',
        'count 2',
        'rollbackTo 1 #1',
        'release 1 #1',
        'commit 1',
        'put shelves 1',
        'evict shelves 2',
      ]);
    });
  });

  test('spring.cache.transaction-aware=false: the writes are made at once, '
      'as in Spring', () {
    return withShelf(properties: ['spring.cache.transaction-aware=false'], (
      shelf,
    ) async {
      await template().execute((_) async {
        await shelf.count('1');
        manager.events.add('the outer goes on');
      });
      expect(manager.calls, [
        'begin 1',
        'count 1',
        'put shelves 1',
        'the outer goes on',
        'commit 1',
      ]);
    });
  });

  group('the end of the transaction', () {
    test('a cached write from afterCommit is made at once, after the writes '
        'held for the commit, though its synchronization was registered '
        'first', () {
      return withShelf((shelf) async {
        await template().execute((_) async {
          TransactionSynchronizationManager.registerSynchronization(
            _AfterCommit(() => shelf.recount('1')),
          );
          await shelf.count('1');
        });
        expect(manager.calls, [
          'begin 1',
          'count 1',
          'commit 1',
          'put shelves 1',
          'recount 1',
          'put shelves 1',
        ]);
        // A hit: what recount put, not the older value held for the commit.
        expect(await shelf.count('1'), 42);
        expect(manager.calls, hasLength(6));
      });
    });

    test('the registry reports no transaction from the commit on, while '
        'data access still takes part in it', () {
      return withShelf((shelf) async {
        const registry = DataTransactionLifecycleRegistry();
        await template().execute((_) async {
          final running = TransactionSynchronizationManager.currentTransaction;
          expect(registry.transactionKey, same(running));
          TransactionSynchronizationManager.registerSynchronization(
            _AfterCommit(() {
              expect(registry.transactionKey, isNull);
              expect(
                TransactionSynchronizationManager.currentTransaction,
                same(running),
              );
              expect(manager.currentId, 1);
            }),
          );
        });
      });
    });

    test('a failing afterCommit keeps neither the cache nor the other '
        'synchronizations from theirs; the caller gets the error', () {
      return withShelf((shelf) async {
        await expectLater(
          template().execute((_) async {
            TransactionSynchronizationManager.registerSynchronization(
              _AfterCommit(() => throw StateError('the mail server is down')),
            );
            await shelf.count('1');
            TransactionSynchronizationManager.registerSynchronization(
              _AfterCommit(() => manager.events.add('the other afterCommit')),
            );
          }),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'the mail server is down',
            ),
          ),
        );
        expect(manager.calls, [
          'begin 1',
          'count 1',
          'commit 1',
          'put shelves 1',
          'the other afterCommit',
        ]);
      });
    });
  });

  // The cache advice is outside the transaction: the method's own
  // transaction has ended, committed or not, when its error reaches it.
  group('a call that fails evicts what it would have written', () {
    void failAfterCommit(Shelf shelf) => shelf.afterWrite = () {
      TransactionSynchronizationManager.registerSynchronization(
        _AfterCommit(() => throw StateError('the mail server is down')),
      );
    };

    final mailServerDown = throwsA(
      isA<StateError>().having(
        (e) => e.message,
        'message',
        'the mail server is down',
      ),
    );

    test('@CacheEvict whose afterCommit throws once the transaction has '
        'committed: the entry goes, and the next read sees the commit', () {
      return withShelf((shelf) async {
        expect(await shelf.count('1'), 41);
        manager.events.clear();
        failAfterCommit(shelf);
        await expectLater(shelf.restock('1'), mailServerDown);
        expect(manager.events, [
          'begin 2',
          'restock 1',
          'commit 2',
          'cleanup 2',
          'evict shelves 1',
        ]);
        expect(await shelf.count('1'), 42);
      });
    });

    test('@CacheEvict whose COMMIT fails once the store may have committed '
        '(the outcome unknown): the entry goes', () {
      return withShelf((shelf) async {
        expect(await shelf.count('1'), 41);
        manager.events.clear();
        manager.failCommit = StateError('connection reset during COMMIT');
        await expectLater(
          shelf.restock('1'),
          throwsA(isA<TransactionSystemException>()),
        );
        expect(manager.events, [
          'begin 2',
          'restock 1',
          'commit 2',
          'cleanup 2',
          'evict shelves 1',
        ]);
        expect(await shelf.count('1'), 42);
      });
    });

    test('@CachePut whose afterCommit throws: its key goes, having no '
        'result to put', () {
      return withShelf((shelf) async {
        expect(await shelf.count('1'), 41);
        manager.events.clear();
        failAfterCommit(shelf);
        await expectLater(shelf.recount('1'), mailServerDown);
        expect(manager.events, [
          'begin 2',
          'recount 1',
          'commit 2',
          'cleanup 2',
          'evict shelves 1',
        ]);
        expect(await shelf.count('1'), 43);
      });
    });

    test('inside an outer transaction the eviction waits for its end: here '
        'a rollback, which the failed method asked for', () {
      return withShelf((shelf) async {
        await shelf.count('1');
        manager.events.clear();
        shelf.afterWrite = () => throw StateError('the stock is wrong');
        await expectLater(
          template().execute((_) async {
            await expectLater(shelf.restock('1'), throwsStateError);
            manager.events.add('the outer goes on');
          }),
          throwsA(isA<UnexpectedRollbackException>()),
        );
        expect(manager.calls, [
          'begin 2',
          'restock 1',
          'rollbackOnly 2',
          'the outer goes on',
          'rollback 2',
          'evict shelves 1',
        ]);
      });
    });

    test('spring.cache.transaction-aware=false: the eviction is made at '
        'once, inside the outer transaction too', () {
      return withShelf(properties: ['spring.cache.transaction-aware=false'], (
        shelf,
      ) async {
        await shelf.count('1');
        manager.events.clear();
        shelf.afterWrite = () => throw StateError('the stock is wrong');
        await expectLater(
          template().execute((_) async {
            await expectLater(shelf.restock('1'), throwsStateError);
            manager.events.add('the outer goes on');
          }),
          throwsA(isA<UnexpectedRollbackException>()),
        );
        expect(manager.calls, [
          'begin 2',
          'restock 1',
          'rollbackOnly 2',
          'evict shelves 1',
          'the outer goes on',
          'rollback 2',
        ]);
      });
    });
  });

  group('the application started by springBootTest', () {
    final recording = RecordingTransactionManager();
    final app = springBootTest(
      SpringApplication(
        [_app(recording)],
        autoConfigurations: [
          springBootAutoConfiguration,
          springBootStarterDataAutoConfiguration,
          springBootStarterCacheAutoConfiguration,
          springBootStarterCacheTransactionAwareAutoConfiguration,
        ],
      ),
      properties: {
        'spring.main.banner-mode': 'off',
        'logging.level.root': 'warn',
      },
    );

    setUp(recording.events.clear);

    test('a hit opens no transaction', () async {
      final shelf = app.getBean<Shelf>();
      expect(await shelf.count('a'), 41);
      expect(await shelf.count('a'), 41);
      expect(recording.calls, [
        'begin 1',
        'count a',
        'commit 1',
        'put shelves a',
      ]);
    });

    test(
      'inside an outer transaction the value is stored when it commits',
      () async {
        final shelf = app.getBean<Shelf>();
        await app.getBean<TransactionTemplate>().execute((_) async {
          await shelf.count('b');
          recording.events.add('the outer goes on');
        });
        expect(recording.calls, [
          'begin 2',
          'count b',
          'the outer goes on',
          'commit 2',
          'put shelves b',
        ]);
      },
    );

    test('a cached write from afterCommit is made at once, after the '
        'writes held for the commit', () async {
      final shelf = app.getBean<Shelf>();
      await app.getBean<TransactionTemplate>().execute((_) async {
        TransactionSynchronizationManager.registerSynchronization(
          _AfterCommit(() async {
            expect(
              app.getBean<TransactionLifecycleRegistry>().transactionKey,
              isNull,
            );
            await shelf.recount('c');
          }),
        );
        await shelf.count('c');
      });
      expect(recording.calls, [
        'begin 3',
        'count c',
        'commit 3',
        'put shelves c',
        'recount c',
        'put shelves c',
      ]);
    });

    test('a rollback evicts what the transaction held', () async {
      final shelf = app.getBean<Shelf>();
      await expectLater(
        app.getBean<TransactionTemplate>().execute<void>((_) async {
          await shelf.count('d');
          throw StateError('the order failed');
        }),
        throwsStateError,
      );
      expect(recording.calls, [
        'begin 4',
        'count d',
        'rollback 4',
        'evict shelves d',
      ]);
    });

    test('a @CacheEvict whose afterCommit throws once its transaction has '
        'committed evicts the entry', () async {
      final shelf = app.getBean<Shelf>()
        ..afterWrite = () {
          TransactionSynchronizationManager.registerSynchronization(
            _AfterCommit(() => throw StateError('the mail server is down')),
          );
        };
      addTearDown(() => shelf.afterWrite = null);
      expect(await shelf.count('e'), 46);
      await expectLater(shelf.restock('e'), throwsStateError);
      expect(recording.calls, [
        'begin 5',
        'count e',
        'commit 5',
        'put shelves e',
        'begin 6',
        'restock e',
        'commit 6',
        'evict shelves e',
      ]);
    });
  });
}
