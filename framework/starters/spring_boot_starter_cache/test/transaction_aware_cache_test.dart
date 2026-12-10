// TransactionAwareCacheDecorator and TransactionAwareCacheManagerProxy:
// inside a transaction, what is put, evicted or cleared waits for its
// commit and its own reads miss it; a transaction that does not commit
// leaves nothing of its own; outside one every write is made at once.
import 'dart:async';

import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show captureLogs;
import 'package:test/test.dart';

import 'support/transactions.dart';

void main() {
  final logs = captureLogs();
  late Transactions transactions;
  late InMemoryCache target;
  late TransactionAwareCacheDecorator cache;

  setUp(() {
    transactions = Transactions();
    target = InMemoryCache('books');
    cache = TransactionAwareCacheDecorator(target, transactions);
  });

  test('outside a transaction every write is made at once', () {
    cache.put('1', 'one');
    expect(target.get('1')?.value, 'one');
    cache.evict('1');
    expect(target.get('1'), isNull);
    cache
      ..put('2', 'two')
      ..clear();
    expect(target.get('2'), isNull);
  });

  group('inside a transaction', () {
    test('a put waits for the commit', () async {
      await transactions.run((_) {
        cache.put('1', 'one');
        expect(target.get('1'), isNull);
        expect(transactions.outside(() => cache.get('1')), isNull);
      });
      expect(target.get('1')?.value, 'one');
      expect(cache.get('1')?.value, 'one');
    });

    test('an eviction waits for the commit: others read the entry until '
        'then, the transaction misses it', () async {
      target.put('1', 'old');
      await transactions.run((_) {
        cache.evict('1');
        expect(transactions.outside(() => cache.get('1'))?.value, 'old');
        expect(cache.get('1'), isNull);
      });
      expect(target.get('1'), isNull);
    });

    test('a clear waits for the commit; the transaction misses every '
        'entry of the cache', () async {
      target
        ..put('1', 'one')
        ..put('2', 'two');
      await transactions.run((_) {
        cache.clear();
        expect(cache.get('1'), isNull);
        expect(cache.get('2'), isNull);
        expect(transactions.outside(() => cache.get('2'))?.value, 'two');
      });
      expect(target.get('1'), isNull);
      expect(target.get('2'), isNull);
    });

    test('the transaction misses the older entry of a key it put', () async {
      target.put('1', 'old');
      await transactions.run((_) {
        cache.put('1', 'new');
        expect(cache.get('1'), isNull);
        expect(transactions.outside(() => cache.get('1'))?.value, 'old');
      });
      expect(cache.get('1')?.value, 'new');
    });

    test('the writes are made in the order they were asked for', () async {
      target.put('2', 'old two');
      await transactions.run((_) {
        cache
          ..put('1', 'one')
          ..evict('1')
          ..evict('2')
          ..put('2', 'two');
      });
      expect(target.get('1'), isNull);
      expect(target.get('2')?.value, 'two');
    });

    test('putIfAbsent, evictIfPresent and invalidate act at once', () async {
      await transactions.run((_) {
        expect(cache.putIfAbsent('1', 'one'), isNull);
        expect(target.get('1')?.value, 'one');
        expect(cache.evictIfPresent('1'), isTrue);
        expect(target.get('1'), isNull);
        target.put('2', 'two');
        expect(cache.invalidate(), isTrue);
        expect(target.get('2'), isNull);
      });
    });

    test(
      'the decorators of one cache share what the transaction wrote',
      () async {
        final second = TransactionAwareCacheDecorator(target, transactions);
        target.put('1', 'old');
        await transactions.run((_) {
          cache.put('1', 'new');
          expect(second.get('1'), isNull);
        });
        expect(second.get('1')?.value, 'new');
      },
    );

    test('one transaction does not see what another one wrote', () async {
      target.put('1', 'old');
      final written = Completer<void>();
      final release = Completer<void>();
      final first = transactions.run((_) async {
        cache.put('1', 'first');
        written.complete();
        await release.future;
      });
      await written.future;
      await transactions.run((_) {
        expect(cache.get('1')?.value, 'old');
      });
      release.complete();
      await first;
      expect(target.get('1')?.value, 'first');
    });

    test('a write made once the decorator heard of the commit is made at '
        'once', () async {
      await transactions.run((transaction) {
        cache.put('1', 'one');
        transaction.listeners.add(
          _OnCommit(() {
            cache.put('2', 'two');
            expect(target.get('2')?.value, 'two');
          }),
        );
      });
      expect(target.get('1')?.value, 'one');
    });
  });

  group('a transaction that does not commit', () {
    test('stores nothing: the keys it put are evicted', () async {
      target.put('1', 'old');
      await transactions.run((_) {
        cache
          ..put('1', 'new')
          ..put('2', 'two');
      }, commit: false);
      expect(target.get('1'), isNull);
      expect(target.get('2'), isNull);
    });

    test('still evicts and clears what it would have', () async {
      final authors = InMemoryCache('authors')..put('a', 'A');
      final decoratedAuthors = TransactionAwareCacheDecorator(
        authors,
        transactions,
      );
      target
        ..put('1', 'one')
        ..put('2', 'two');
      await expectLater(
        transactions.run((_) {
          cache.evict('1');
          decoratedAuthors.clear();
          throw StateError('the transaction failed');
        }),
        throwsStateError,
      );
      expect(target.get('1'), isNull);
      expect(target.get('2')?.value, 'two');
      expect(authors.get('a'), isNull);
    });
  });

  group('savepoints', () {
    test('what was written after the savepoint a nested block went back to '
        'is evicted at the commit', () async {
      final savepoint = Object();
      target.put('2', 'old two');
      await transactions.run((transaction) {
        cache.put('1', 'one');
        transaction.savepoint(savepoint);
        cache.put('2', 'two');
        transaction.rollbackTo(savepoint);
        cache.put('3', 'three');
      });
      expect(target.get('1')?.value, 'one');
      expect(target.get('2'), isNull);
      expect(target.get('3')?.value, 'three');
    });

    test('nested savepoints: going back to the outer one undoes the inner '
        'block too', () async {
      final outer = Object();
      final inner = Object();
      await transactions.run((transaction) {
        cache.put('1', 'one');
        transaction.savepoint(outer);
        cache.put('2', 'two');
        transaction.savepoint(inner);
        cache.put('3', 'three');
        transaction.rollbackTo(inner);
        cache.put('4', 'four');
        transaction.rollbackTo(outer);
        cache.put('5', 'five');
      });
      expect(
        [
          for (final key in ['1', '2', '3', '4', '5']) target.get(key)?.value,
        ],
        ['one', null, null, null, 'five'],
      );
    });

    test(
      'a savepoint made before the first write: all of it came after',
      () async {
        final savepoint = Object();
        await transactions.run((transaction) {
          transaction.savepoint(savepoint);
          cache.put('1', 'one');
          transaction.rollbackTo(savepoint);
          cache.put('2', 'two');
        });
        expect(target.get('1'), isNull);
        expect(target.get('2')?.value, 'two');
      },
    );
  });

  test('an AsyncCache stays one; its retrieve misses what the transaction '
      'wrote', () async {
    final layers = LayeredCache('books', [InMemoryCache('books')]);
    final decorated = TransactionAwareCacheDecorator(layers, transactions);
    expect(decorated, isA<AsyncCache>());
    final async = decorated as AsyncCache;
    expect(async.answersSynchronously, isTrue);
    layers.put('1', 'old');
    await transactions.run((_) async {
      async.put('1', 'new');
      expect(await async.retrieve('1'), isNull);
      final outside = await transactions.outside(() => async.retrieve('1'));
      expect(outside?.value, 'old');
    });
    expect((await async.retrieve('1'))?.value, 'new');
  });

  test('a KeyScopingCache: what the transaction wrote is known by the key '
      'the cache keeps it under', () async {
    final acme = TransactionAwareCacheDecorator(
      _TenantCache(target, 'acme'),
      transactions,
    );
    final other = TransactionAwareCacheDecorator(
      _TenantCache(target, 'other'),
      transactions,
    );
    expect(acme.storedKey('1'), ('acme', '1'));
    target
      ..put(('acme', '1'), 'acme old')
      ..put(('other', '1'), 'other old');
    await transactions.run((_) {
      acme.put('1', 'acme new');
      expect(acme.get('1'), isNull);
      expect(other.get('1')?.value, 'other old');
    });
    expect(target.get(('acme', '1'))?.value, 'acme new');
    expect(target.get(('other', '1'))?.value, 'other old');
  });

  test('a decorator given a decorator decorates its target', () {
    final twice = TransactionAwareCacheDecorator(cache, transactions);
    expect(twice.targetCache, same(target));
    expect(twice.name, 'books');
  });

  group('a write that fails when the transaction ends', () {
    test('goes to the error handler; the other writes are made', () async {
      final failing = _FailingCache('books');
      final handler = _RecordingErrorHandler();
      final decorated = TransactionAwareCacheDecorator(
        failing,
        transactions,
        errorHandler: handler,
      );
      await transactions.run((_) {
        decorated
          ..put('bad', 1)
          ..put('good', 2)
          ..evict('bad')
          ..clear();
      });
      expect(handler.errors, [
        'put books bad 1',
        'evict books bad',
        'clear books',
      ]);
      expect(logs.records, isEmpty);
    });

    test('is logged without a handler, naming the type of the key and not '
        'the key, and the code after the commit goes on', () async {
      final failing = _FailingCache('books');
      final decorated = TransactionAwareCacheDecorator(failing, transactions);
      final result = await transactions.run((_) {
        decorated
          ..put('bad', 1)
          ..put('good', 2);
        return 'done';
      });
      expect(result, 'done');
      expect(failing.get('good')?.value, 2);
      const logged =
          "Cache 'books' failed to put the entry with a key of type String "
          'when the transaction ended';
      expect(logs.messages, [logged]);
    });

    test('is logged when the handler throws it again', () async {
      final failing = _FailingCache('books');
      final decorated = TransactionAwareCacheDecorator(
        failing,
        transactions,
        errorHandler: const SimpleCacheErrorHandler(),
      );
      await transactions.run((_) => decorated.evict('bad'));
      const logged =
          "Cache 'books' failed to evict the entry with a key of type String "
          'when the transaction ended';
      expect(logs.messages, [logged]);
    });
  });

  test('TransactionAwareCacheManagerProxy gives each cache of its target '
      'behind one decorator', () async {
    final manager = InMemoryCacheManager(cacheNames: ['books']);
    final proxy = TransactionAwareCacheManagerProxy(manager, transactions);
    final books = proxy.getCache('books')!;
    expect(books, isA<TransactionAwareCacheDecorator>());
    expect(proxy.getCache('books'), same(books));
    expect(
      (books as TransactionAwareCacheDecorator).targetCache,
      same(manager.getCache('books')),
    );
    expect(proxy.getCache('authors'), isNull);
    expect(proxy.cacheNames, ['books']);
    expect(proxy.isolateLocalState, manager.isolateLocalState);
    await transactions.run((_) {
      books.put('1', 'one');
      expect(manager.getCache('books')!.get('1'), isNull);
    });
    expect(manager.getCache('books')!.get('1')?.value, 'one');
  });
}

// Runs [onCommit] when the transaction commits.
final class _OnCommit implements TransactionLifecycleListener {
  _OnCommit(this.onCommit);

  final void Function() onCommit;

  @override
  void savepoint(Object savepoint) {}

  @override
  void savepointRollback(Object savepoint) {}

  @override
  void afterCommit() => onCommit();

  @override
  void afterRollbackOrUnknown() {}
}

// A cache shared by tenants: each keeps its entries under its own name.
final class _TenantCache with CacheDefaults implements KeyScopingCache {
  _TenantCache(this.cache, this.tenant);

  final Cache cache;
  final String tenant;

  @override
  String get name => cache.name;

  @override
  Object? storedKey(Object? key) => (tenant, key);

  @override
  ValueWrapper? get(Object? key) => cache.get(storedKey(key));

  @override
  void put(Object? key, Object? value) => cache.put(storedKey(key), value);

  @override
  void evict(Object? key) => cache.evict(storedKey(key));

  @override
  void clear() => cache.clear();
}

// A cache that fails on the key 'bad', and to clear.
final class _FailingCache with CacheDefaults implements Cache {
  _FailingCache(this.name);

  @override
  final String name;

  final _entries = <Object?, Object?>{};

  @override
  ValueWrapper? get(Object? key) =>
      _entries.containsKey(key) ? ValueWrapper(_entries[key]) : null;

  @override
  void put(Object? key, Object? value) {
    if (key == 'bad') {
      throw StateError('cannot put');
    }
    _entries[key] = value;
  }

  @override
  void evict(Object? key) {
    if (key == 'bad') {
      throw StateError('cannot evict');
    }
    _entries.remove(key);
  }

  @override
  void clear() => throw StateError('cannot clear');
}

// Writes down the errors it is given.
final class _RecordingErrorHandler implements CacheErrorHandler {
  final errors = <String>[];

  @override
  void handleCacheGetError(
    Object exception,
    StackTrace stackTrace,
    Cache cache,
    Object? key,
  ) => errors.add('get ${cache.name} $key');

  @override
  void handleCachePutError(
    Object exception,
    StackTrace stackTrace,
    Cache cache,
    Object? key,
    Object? value,
  ) => errors.add('put ${cache.name} $key $value');

  @override
  void handleCacheEvictError(
    Object exception,
    StackTrace stackTrace,
    Cache cache,
    Object? key,
  ) => errors.add('evict ${cache.name} $key');

  @override
  void handleCacheClearError(
    Object exception,
    StackTrace stackTrace,
    Cache cache,
  ) => errors.add('clear ${cache.name}');
}
