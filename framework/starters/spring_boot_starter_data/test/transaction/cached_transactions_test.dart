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
  Future<void> restock(String isbn) async => events.add('restock $isbn');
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

  group('the application started by springBootTest', () {
    final recording = RecordingTransactionManager();
    final app = springBootTest(
      SpringApplication(
        [_app(recording)],
        autoConfigurations: [
          springBootAutoConfiguration,
          springBootStarterDataAutoConfiguration,
          springBootStarterCacheAutoConfiguration,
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
  });
}
