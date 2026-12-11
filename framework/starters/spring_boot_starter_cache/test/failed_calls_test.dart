// A call that throws, or whose Future fails, leaves no entry it may have
// made stale: the keys its @CachePut and @CacheEvict would have written
// after a normal return, those the arguments give, are evicted before the
// caller gets the error; a key that reads #result and allEntries evict
// nothing, so a failing request cannot empty a cache. The cache
// advice is outside the transaction (AdvisorOrder), so the error may come
// after the method's transaction has committed: an afterCommit callback
// that threw, a COMMIT whose answer was lost. Spring skips these
// operations after an exception.
// The hand-written proxy uses `this.` like generated code does.
// ignore_for_file: unnecessary_this
import 'dart:async';

import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:test/test.dart';

import 'support/transactions.dart';

/// The data behind the caches. A write stays written when the call fails
/// after it, as one whose transaction committed does.
final class Store {
  final titles = <String, String>{};
  int reads = 0;

  /// Thrown by the next write once it has written; `null` for none.
  Error? failure;

  /// Runs once a write has written, before it fails: registers what runs
  /// when its transaction ends.
  void Function()? afterWrite;

  String read(String isbn) {
    reads++;
    return titles[isbn] ?? 'unknown';
  }

  void write(String isbn, String title) {
    titles[isbn] = title;
    afterWrite?.call();
    if (failure case final error?) {
      failure = null;
      throw error;
    }
  }
}

class Catalog {
  Catalog(this.store);

  final Store store;

  @Cacheable('titles')
  String title(String isbn) => store.read(isbn);

  @CacheEvict('titles', key: '#isbn')
  void rename(String isbn, String title) => store.write(isbn, title);

  @CacheEvict('titles', key: '#isbn')
  Future<void> renameLater(String isbn, String title) async =>
      store.write(isbn, title);

  // Writes, and fails, before it returns its Future.
  @CacheEvict('titles', key: '#isbn')
  Future<void> renameAtOnce(String isbn, String title) {
    store.write(isbn, title);
    return Future<void>.value();
  }

  @CachePut('titles', key: '#isbn', unless: '#result == null')
  String? retitle(String isbn, String title) {
    store.write(isbn, title);
    return title;
  }

  @CachePut('titles', key: '#isbn')
  Future<String> retitleLater(String isbn, String title) async {
    store.write(isbn, title);
    return title;
  }

  // The isbn of a new book is known once the call has returned.
  @CachePut('isbns', key: '#result')
  String register(String title) {
    final isbn = 'new-${store.titles.length}';
    store.write(isbn, title);
    return isbn;
  }

  @CacheEvict('titles', allEntries: true)
  void reimport() => store.write('all', 'reimported');

  @CacheEvict('titles', key: '#isbn', condition: "#isbn.startsWith('979')")
  void renameNew(String isbn, String title) => store.write(isbn, title);

  @CacheEvict('titles', key: '#isbn', condition: '#result == true')
  bool renameIfChanged(String isbn, String title) {
    store.write(isbn, title);
    return true;
  }

  @CacheEvict('titles', allEntries: true, beforeInvocation: true)
  void reload() => store.write('all', 'reloaded');

  @Caching(
    cacheable: [Cacheable('titles', key: '#isbn')],
    put: [CachePut('covers', key: '#isbn')],
    evict: [CacheEvict('lists', allEntries: true)],
  )
  String recover(String isbn, String cover) {
    store.write(isbn, cover);
    return cover;
  }

  @Cacheable('titles')
  String titleOrFail(String isbn) {
    store.write(isbn, 'read');
    return store.read(isbn);
  }

  @CacheEvict('titles', key: '#isbn.noSuchProperty')
  void renameBadKey(String isbn, String title) => store.write(isbn, title);

  @CacheEvict.of(cacheNames: ['broken', 'titles'], key: '#isbn')
  void renameEverywhere(String isbn, String title) => store.write(isbn, title);
}

const _target = AopTarget('Catalog', types: ['Catalog']);

MethodSignature _method(
  String name,
  List<Object> annotations, {
  List<String> parameters = const ['isbn', 'title'],
  String returnType = 'String',
}) => MethodSignature.of(
  name,
  _target,
  returnType: returnType,
  parameterTypes: [for (final _ in parameters) 'String'],
  parameterNames: parameters,
  annotations: annotations,
  annotationTypes: [
    for (final annotation in annotations) '${annotation.runtimeType}',
  ],
);

final _proxies = AopProxyFactory(
  signatures: [
    _method('title', const [Cacheable('titles')], parameters: const ['isbn']),
    _method('rename', const [
      CacheEvict('titles', key: '#isbn'),
    ], returnType: 'void'),
    _method('renameLater', const [
      CacheEvict('titles', key: '#isbn'),
    ], returnType: 'Future'),
    _method('renameAtOnce', const [
      CacheEvict('titles', key: '#isbn'),
    ], returnType: 'Future'),
    _method('retitle', const [
      CachePut('titles', key: '#isbn', unless: '#result == null'),
    ]),
    _method('retitleLater', const [
      CachePut('titles', key: '#isbn'),
    ], returnType: 'Future'),
    _method(
      'register',
      const [
        CachePut('isbns', key: '#result'),
      ],
      parameters: const ['title'],
    ),
    _method(
      'reimport',
      const [CacheEvict('titles', allEntries: true)],
      parameters: const [],
      returnType: 'void',
    ),
    _method('renameNew', const [
      CacheEvict('titles', key: '#isbn', condition: "#isbn.startsWith('979')"),
    ], returnType: 'void'),
    _method('renameIfChanged', const [
      CacheEvict('titles', key: '#isbn', condition: '#result == true'),
    ], returnType: 'bool'),
    _method(
      'reload',
      const [CacheEvict('titles', allEntries: true, beforeInvocation: true)],
      parameters: const [],
      returnType: 'void',
    ),
    _method(
      'recover',
      const [
        Caching(
          cacheable: [Cacheable('titles', key: '#isbn')],
          put: [CachePut('covers', key: '#isbn')],
          evict: [CacheEvict('lists', allEntries: true)],
        ),
      ],
      parameters: const ['isbn', 'cover'],
    ),
    _method(
      'titleOrFail',
      const [
        Cacheable('titles'),
      ],
      parameters: const ['isbn'],
    ),
    _method('renameBadKey', const [
      CacheEvict('titles', key: '#isbn.noSuchProperty'),
    ], returnType: 'void'),
    _method('renameEverywhere', const [
      CacheEvict.of(cacheNames: ['broken', 'titles'], key: '#isbn'),
    ], returnType: 'void'),
  ],
  create: (target, invoker) => _$CatalogProxy(target as Catalog, invoker),
);

class _$CatalogProxy implements Catalog {
  _$CatalogProxy(this._target, this._invoker);

  final Catalog _target;
  final ProxyInvoker _invoker;

  @override
  Store get store => this._target.store;

  Object? _call(int index, List<Object?> arguments, Object? Function() call) =>
      this._invoker.invoke(
        proxy: this,
        target: this._target,
        methodIndex: index,
        arguments: arguments,
        original: (_) => call(),
      );

  Future<T> _later<T>(
    int index,
    List<Object?> arguments,
    Future<T> Function() call,
  ) => this._invoker.invokeAsync<T>(
    proxy: this,
    target: this._target,
    methodIndex: index,
    arguments: arguments,
    original: (_) => call(),
  );

  @override
  String title(String isbn) =>
      _call(0, [isbn], () => this._target.title(isbn))! as String;

  @override
  void rename(String isbn, String title) =>
      _call(1, [isbn, title], () => this._target.rename(isbn, title));

  @override
  Future<void> renameLater(String isbn, String title) =>
      _later(2, [isbn, title], () => this._target.renameLater(isbn, title));

  @override
  Future<void> renameAtOnce(String isbn, String title) =>
      _later(3, [isbn, title], () => this._target.renameAtOnce(isbn, title));

  @override
  String? retitle(String isbn, String title) =>
      _call(4, [isbn, title], () => this._target.retitle(isbn, title))
          as String?;

  @override
  Future<String> retitleLater(String isbn, String title) =>
      _later(5, [isbn, title], () => this._target.retitleLater(isbn, title));

  @override
  String register(String title) =>
      _call(6, [title], () => this._target.register(title))! as String;

  @override
  void reimport() => _call(7, const [], this._target.reimport);

  @override
  void renameNew(String isbn, String title) =>
      _call(8, [isbn, title], () => this._target.renameNew(isbn, title));

  @override
  bool renameIfChanged(String isbn, String title) =>
      _call(9, [isbn, title], () => this._target.renameIfChanged(isbn, title))!
          as bool;

  @override
  void reload() => _call(10, const [], this._target.reload);

  @override
  String recover(String isbn, String cover) =>
      _call(11, [isbn, cover], () => this._target.recover(isbn, cover))!
          as String;

  @override
  String titleOrFail(String isbn) =>
      _call(12, [isbn], () => this._target.titleOrFail(isbn))! as String;

  @override
  void renameBadKey(String isbn, String title) =>
      _call(13, [isbn, title], () => this._target.renameBadKey(isbn, title));

  @override
  void renameEverywhere(String isbn, String title) => _call(
    14,
    [isbn, title],
    () => this._target.renameEverywhere(isbn, title),
  );
}

// What `@Transactional` does around a call that returns a Future, for
// these tests: it joins the transaction that runs, else runs the call in a
// new one, which commits; the others run as they are.
final class _Transactional implements MethodInterceptor {
  _Transactional(this.transactions);

  final Transactions transactions;

  // The error the next commit throws once the store has committed, leaving
  // the outcome unknown to the caller; `null` for none.
  Object? commitFailure;

  @override
  Object? invoke(MethodInvocation invocation) {
    if (invocation is! AsyncMethodInvocation ||
        transactions.transactionKey != null) {
      return invocation.proceed();
    }
    final failure = commitFailure;
    commitFailure = null;
    return transactions.run(
      (_) => invocation.proceed()! as Future<Object?>,
      commitFailure: failure,
    );
  }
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

// A cache that writes down its writes, in the order they are made.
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

// A cache whose evictions and clears fail.
final class _BrokenCache with CacheDefaults implements Cache {
  @override
  String get name => 'broken';

  @override
  ValueWrapper? get(Object? key) => null;

  @override
  void put(Object? key, Object? value) {}

  @override
  void evict(Object? key) => throw StateError('the store is down');

  @override
  void clear() => throw StateError('the store is down');
}

// A CachePostProcessor whose caches write down what reaches them.
final class _Watching implements CachePostProcessor {
  _Watching(this.seen);

  final List<String> seen;

  @override
  Cache postProcessCache(Cache cache, CacheErrorHandler errorHandler) =>
      _WatchedCache(cache, seen);
}

final class _WatchedCache with CacheDefaults implements Cache {
  _WatchedCache(this.target, this.seen);

  final Cache target;
  final List<String> seen;

  @override
  String get name => target.name;

  @override
  ValueWrapper? get(Object? key) => target.get(key);

  @override
  void put(Object? key, Object? value) => target.put(key, value);

  @override
  void evict(Object? key) {
    seen.add('evict $name $key');
    target.evict(key);
  }

  @override
  void clear() {
    seen.add('clear $name');
    target.clear();
  }
}

final Matcher _writeFailed = throwsA(
  isA<StateError>().having((e) => e.message, 'message', 'the write failed'),
);

final Matcher _mailServerDown = throwsA(
  isA<StateError>().having(
    (e) => e.message,
    'message',
    'the mail server is down',
  ),
);

void main() {
  late List<String> events;
  late Store store;
  late List<SpringLogRecord> logs;

  // The proxy with the cache advice alone, and the entry of 978-1 cached.
  Catalog cached({
    List<Cache> extra = const [],
    CacheErrorHandler? errorHandler,
    List<CachePostProcessor> cachePostProcessors = const [],
  }) {
    final books = _proxies.createProxy(Catalog(store), [
      DefaultPointcutAdvisor(
        const CacheAnnotationPointcut(),
        CacheInterceptor(
          cacheManager: SimpleCacheManager([
            for (final name in ['titles', 'isbns', 'covers', 'lists'])
              _RecordingCache(name, events),
            ...extra,
          ]),
          errorHandler: errorHandler,
          cachePostProcessors: cachePostProcessors,
        ),
      ),
    ]) as Catalog;
    expect(books.title('978-1'), 'Old title');
    events.clear();
    return books;
  }

  void failNextWrite() => store.failure = StateError('the write failed');

  List<String> logged(SpringLogLevel level) => [
    for (final record in logs)
      if (record.loggerName == 'spring.cache' && record.level == level)
        record.message,
  ];

  setUp(() {
    events = [];
    store = Store()..titles['978-1'] = 'Old title';
    logs = [];
    addTearDown(SpringLog.listen(logs.add));
  });

  group('a call that throws', () {
    test('@CacheEvict evicts its key: the next read sees what the call '
        'wrote before it failed', () {
      final books = cached();
      failNextWrite();
      expect(() => books.rename('978-1', 'New title'), _writeFailed);
      expect(events, ['evict titles 978-1']);
      expect(books.title('978-1'), 'New title');
      expect(store.reads, 2);
      expect(logs, isEmpty);
    });

    test('@CachePut evicts its key, having no result to put; unless, which '
        'reads the result, does not stop it', () {
      final books = cached();
      failNextWrite();
      expect(() => books.retitle('978-1', 'New title'), _writeFailed);
      expect(events, ['evict titles 978-1']);
      expect(books.title('978-1'), 'New title');
    });

    test('a @CachePut whose key reads #result, which a failed call does '
        'not have, evicts nothing: the other entries stay', () {
      final books = cached();
      expect(books.register('First'), 'new-1');
      expect(events, ['put isbns new-1']);
      for (var request = 0; request < 3; request++) {
        failNextWrite();
        expect(() => books.register('Second'), _writeFailed);
      }
      expect(events, ['put isbns new-1']);
      expect(logs, isEmpty);
    });

    test('@CacheEvict(allEntries: true) clears nothing: the other entries '
        'stay', () {
      final books = cached();
      for (var request = 0; request < 3; request++) {
        failNextWrite();
        expect(books.reimport, _writeFailed);
      }
      expect(events, isEmpty);
      expect(books.title('978-1'), 'Old title');
      expect(store.reads, 1);
      expect(logs, isEmpty);
    });

    test('a false condition evicts nothing: it is evaluated from the '
        'arguments, as after a normal return', () {
      final books = cached();
      failNextWrite();
      expect(() => books.renameNew('978-1', 'New title'), _writeFailed);
      expect(events, isEmpty);
      store.titles['979-1'] = 'Newer book';
      expect(books.title('979-1'), 'Newer book');
      failNextWrite();
      expect(() => books.renameNew('979-1', 'New title'), _writeFailed);
      expect(events, ['put titles 979-1', 'evict titles 979-1']);
    });

    test('a condition that reads #result counts as passing', () {
      final books = cached();
      failNextWrite();
      expect(() => books.renameIfChanged('978-1', 'New title'), _writeFailed);
      expect(events, ['evict titles 978-1']);
    });

    test('beforeInvocation: true clears once, before the call, whatever '
        'its outcome', () {
      final books = cached();
      failNextWrite();
      expect(books.reload, _writeFailed);
      expect(events, ['clear titles']);
    });

    test('@Caching: the @CachePut evicts its key; the allEntries @CacheEvict '
        'clears nothing and the @Cacheable stores nothing', () {
      final books = cached();
      failNextWrite();
      expect(() => books.recover('978-1', 'Blue cover'), _writeFailed);
      expect(events, ['evict covers 978-1']);
    });

    test('a @Cacheable that throws stores and evicts nothing', () {
      final books = cached();
      failNextWrite();
      expect(() => books.titleOrFail('979-1'), _writeFailed);
      expect(events, isEmpty);
    });

    test("the caller gets the method's error: what the error handler "
        'throws again is logged with the type of the key, not the key, and '
        'the other caches still evict', () {
      final books = cached(extra: [_BrokenCache()]);
      failNextWrite();
      expect(
        () => books.renameEverywhere('978-1', 'New title'),
        _writeFailed,
      );
      expect(events, ['evict titles 978-1']);
      const message =
          "Cache 'broken' failed to evict the entry with a key of type String "
          'after Catalog.renameEverywhere failed';
      expect(logged(SpringLogLevel.error), [message]);
      expect(logs.single.error, isA<StateError>());
    });

    test('with LoggingCacheErrorHandler the failed eviction is a warning '
        'that names the type of the key, not the key', () {
      final books = cached(
        extra: [_BrokenCache()],
        errorHandler: const LoggingCacheErrorHandler(),
      );
      failNextWrite();
      expect(
        () => books.renameEverywhere('978-1', 'New title'),
        _writeFailed,
      );
      expect(events, ['evict titles 978-1']);
      const message =
          "Cache 'broken' failed to evict entry with key of type String: Bad "
          'state: the store is down';
      expect(logged(SpringLogLevel.warning), [message]);
      expect(logged(SpringLogLevel.error), isEmpty);
    });

    test('a key whose expression fails evicts nothing; it is logged, and '
        "the caller gets the method's error", () {
      final books = cached();
      failNextWrite();
      expect(() => books.renameBadKey('978-1', 'New title'), _writeFailed);
      expect(events, isEmpty);
      const message =
          '@CacheEvict on Catalog.renameBadKey evicted nothing after the '
          'method failed: its condition, key or caches could not be computed';
      expect(logged(SpringLogLevel.error), [message]);
      expect(logs.single.error, isA<SpelEvaluationException>());
    });

    test('the eviction goes through the caches of the CachePostProcessors', () {
      final seen = <String>[];
      final books = cached(cachePostProcessors: [_Watching(seen)]);
      failNextWrite();
      expect(() => books.rename('978-1', 'New title'), _writeFailed);
      expect(seen, ['evict titles 978-1']);
      expect(events, ['evict titles 978-1']);
    });
  });

  group('a method returning a Future', () {
    test(
      'whose Future fails evicts before the caller gets the error',
      () async {
        final books = cached();
        failNextWrite();
        final evictedFirst = books
            .renameLater('978-1', 'New title')
            .whenComplete(() => expect(events, ['evict titles 978-1']));
        await expectLater(evictedFirst, _writeFailed);
        expect(books.title('978-1'), 'New title');
      },
    );

    test('whose @CachePut fails evicts its key', () async {
      final books = cached();
      failNextWrite();
      await expectLater(books.retitleLater('978-1', 'New title'), _writeFailed);
      expect(events, ['evict titles 978-1']);
    });

    test('that throws before it returns its Future evicts, and fails '
        'through the Future', () async {
      final books = cached();
      failNextWrite();
      late Future<void> call;
      expect(
        () => call = books.renameAtOnce('978-1', 'New title'),
        returnsNormally,
      );
      expect(events, ['evict titles 978-1']);
      await expectLater(call, _writeFailed);
    });
  });

  group('with a transaction', () {
    late Transactions transactions;
    late _Transactional transactional;
    late Catalog books;

    // The proxy with the advice in the framework's order, the cache outside
    // the transaction, and the entry of 978-1 cached.
    Catalog advised({bool transactionAware = true}) {
      final books = _proxies.createProxy(Catalog(store), [
        DefaultPointcutAdvisor(
          const CacheAnnotationPointcut(),
          CacheInterceptor(
            cacheManager: SimpleCacheManager([
              _RecordingCache('titles', events),
            ]),
            cachePostProcessors: [
              if (transactionAware)
                TransactionAwareCachePostProcessor(transactions),
            ],
          ),
          order: AdvisorOrder.cache,
        ),
        DefaultPointcutAdvisor(
          const TruePointcut(),
          transactional,
          order: AdvisorOrder.transaction,
        ),
      ]) as Catalog;
      expect(books.title('978-1'), 'Old title');
      events.clear();
      return books;
    }

    // What the method's transaction runs once it has committed (a mail, an
    // event) fails.
    void failAfterCommit() => store.afterWrite = () {
      transactions.registerListener(
        _OnCommit(() => throw StateError('the mail server is down')),
      );
    };

    setUp(() {
      transactions = Transactions();
      transactional = _Transactional(transactions);
      books = advised();
    });

    test('an afterCommit that throws once its transaction has committed: '
        'the entry is evicted, and the next read sees the committed '
        'title', () async {
      failAfterCommit();
      await expectLater(
        books.renameLater('978-1', 'New title'),
        _mailServerDown,
      );
      expect(transactions.committed, 1);
      expect(events, ['evict titles 978-1']);
      expect(books.title('978-1'), 'New title');
    });

    test('a COMMIT whose answer was lost (the store committed, the outcome '
        'is unknown to the caller): the entry is evicted', () async {
      transactional.commitFailure = StateError('connection reset in COMMIT');
      await expectLater(
        books.renameLater('978-1', 'New title'),
        throwsStateError,
      );
      expect(transactions.committed, 0);
      expect(events, ['evict titles 978-1']);
      expect(books.title('978-1'), 'New title');
    });

    test('@CachePut whose afterCommit throws evicts its key', () async {
      failAfterCommit();
      await expectLater(
        books.retitleLater('978-1', 'New title'),
        _mailServerDown,
      );
      expect(events, ['evict titles 978-1']);
      expect(books.title('978-1'), 'New title');
    });

    test('a call that rolls back evicts too: a miss for nothing', () async {
      failNextWrite();
      await expectLater(books.renameLater('978-1', 'New title'), _writeFailed);
      expect(transactions.committed, 0);
      expect(events, ['evict titles 978-1']);
    });

    group('inside an outer transaction', () {
      test('that commits: the eviction waits for the commit; until then '
          'the others read the entry, and the transaction misses it', () async {
        await transactions.run((_) async {
          failNextWrite();
          await expectLater(
            books.renameLater('978-1', 'New title'),
            _writeFailed,
          );
          expect(events, isEmpty);
          expect(
            transactions.outside(() => books.title('978-1')),
            'Old title',
          );
          expect(books.title('978-1'), 'New title');
        });
        expect(transactions.committed, 1);
        expect(events, ['evict titles 978-1', 'put titles 978-1']);
      });

      test('that rolls back: the eviction is made when it ends', () async {
        await expectLater(
          transactions.run<void>((_) async {
            failNextWrite();
            await books.renameLater('978-1', 'New title');
          }),
          _writeFailed,
        );
        expect(events, ['evict titles 978-1']);
      });

      test('without the TransactionAwareCachePostProcessor (the module left '
          'out of the build): the eviction is made at once', () async {
        final direct = advised(transactionAware: false);
        await transactions.run((_) async {
          failNextWrite();
          await expectLater(
            direct.renameLater('978-1', 'New title'),
            _writeFailed,
          );
          expect(events, ['evict titles 978-1']);
        });
      });
    });
  });
}
