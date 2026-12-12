# spring_boot_starter_cache

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

**Documentation:** [farum-azula.org/components/spring-boot-starter-cache](https://farum-azula.org/components/spring-boot-starter-cache)

Caching for [`spring_boot_dart`](https://pub.dev/packages/spring_boot_dart)
applications: put `@Cacheable` on a bean method, and repeated calls with
the same arguments return the stored result instead of running the method
again.

Some methods are slow or costly and give the same answer for the same
arguments: a network call, a database query, a heavy computation. Keeping
their results by hand means a map per method, keys, invalidation and
expiry, mixed into the business code. With this starter you annotate the
method; the cache sits in front of it. The results live in memory by
default, with an optional time to live and size limit, and you can put
your own storage behind the same annotations.

It is the Dart counterpart of `spring-boot-starter-cache`, for servers and
Flutter apps alike.

```dart
@Service()
class Books {
  Books(this.api);
  final CatalogApi api;

  // Slow: the API is called once per isbn, later calls read the cache.
  @Cacheable('books')
  Future<Book> find(String isbn) => api.load(isbn);

  // The book is gone: so is its cache entry.
  @CacheEvict('books', key: '#isbn')
  Future<void> delete(String isbn) => api.delete(isbn);
}
```

*In the guides:* [server, 8. Cache and scheduling](https://github.com/farum-azula/spring_core_dart/tree/main/example/server_guide#8-cache-and-scheduling), [app, 8. Cache & scheduling](https://github.com/farum-azula/spring_core_dart/tree/main/example/flutter_guide#8-cache--scheduling).

## Setup

```yaml
dependencies:
  spring_boot_starter_cache: ^0.12.0

dev_dependencies:
  build_runner: ^2.17.0
  spring_core_dart_generator: ^0.12.0   # required: generates the proxies caching runs on
```

```bash
dart run build_runner build
```

Add the dependency and run the generator again: the starter is found and
switched on automatically, there is no `@EnableCaching`.

One import is enough:
`package:spring_boot_starter_cache/spring_boot_starter_cache.dart`
re-exports `spring_boot_dart` and `spring_boot_starter_logging`. The
starter is the only dependency an application needs: it brings the
others, logging included, as every Spring Boot starter does.

### Calls through the proxy only

The generator writes an AOP proxy for each bean (generator option
`aop_proxies`, `all` by default), and the starter registers an advisor
that wraps every method with a cache annotation. So, exactly as in Spring:

- the cache applies to calls **from other beans**, which go through the
  proxy;
- a call through `this` inside the same class goes straight to the method
  and skips the cache. To call a cached method of your own class, inject
  the bean into itself with `@Lazy()`:

```dart
@Service()
class Books implements BookService {
  Books(@Lazy() this._self); // the proxy of this same bean
  final BookService _self;

  @Cacheable('books')
  @override
  Book find(String isbn) => ...;

  List<Book> findAll(List<String> isbns) =>
      [for (final isbn in isbns) _self.find(isbn)]; // cached; find(isbn) would not be
}
```

## Annotations

| Annotation | What it does |
|---|---|
| `@Cacheable('books')` | Returns the cached result when there is one; otherwise runs the method and stores the result. |
| `@CachePut('books', key: '#isbn')` | Always runs the method and stores the result, to refresh the entry; when the method throws, removes the entry instead ([When the call fails](#when-the-call-fails)). Next to a `@Cacheable` hit, the method runs anyway only when the put's `condition` passes (a condition reading `#result` counts as passing), as in Spring. |
| `@CacheEvict('books', key: '#isbn')` | Removes the entry after the method returned, or threw ([When the call fails](#when-the-call-fails)). `allEntries: true` clears the whole cache, only after a return; `beforeInvocation: true` evicts before the call, whatever its outcome. |
| `@Caching(cacheable: [...], put: [...], evict: [...])` | Several operations on one method. Repeating an annotation works too. |
| `@CacheConfig(cacheNames: ['books'])` | On the class: default cache names, `keyGenerator`, `cacheManager` and `cacheResolver` for its methods. |

`@Cacheable`, `@CachePut`, `@CacheEvict` and `@Caching` on a class apply
to every public method that has no cache annotation of its own (not to
getters, setters or `toString`), as in Spring.

Class-level annotations and `@CacheConfig` are read from the class that
declares the method's body and, when it has none, from its superclasses
(the nearest wins), as in Spring. So a base class with `@CacheConfig` or
`@Cacheable` serves the beans that extend it, while a subclass's
class-level annotations do not apply to the methods it inherits.

`@Cacheable('books')` names one cache. For several caches, or to take
them from `@CacheConfig`, use the `.of` constructor:
`@Cacheable.of(cacheNames: ['books', 'isbn'])` or
`@Cacheable.of(key: '#isbn')`; the same for `CachePut.of` and
`CacheEvict.of`.

Options of `@Cacheable` (and of the others, where they make sense):

| Option | Meaning |
|---|---|
| `key` | SpEL computing the key. Default: the arguments (see [Keys](#keys)). |
| `condition` | SpEL; the cache is used only when it is `true`. |
| `unless` | SpEL with `#result`; the result is not stored when it is `true`. It does not prevent a hit. |
| `sync` | For `Future` methods: concurrent calls with the same key share one call (see [Async methods](#async-methods)). |
| `keyGenerator` | The name of a `KeyGenerator` bean computing the key (not with `key`). |
| `cacheManager` | The name of the `CacheManager` bean to use. |
| `cacheResolver` | The name of a `CacheResolver` bean that picks the caches (not with `cacheManager`). |

`@CacheConfig` fills in only what an operation leaves open, as in Spring:
its cache names when the operation names none, its `keyGenerator` when the
operation sets neither `key` nor `keyGenerator`, and its `cacheResolver`
(else its `cacheManager`) when the operation sets neither of those.

The annotations of every proxied bean are checked when the bean is
created, so a wrong combination fails the startup, naming the member,
rather than the first call: `key` with `keyGenerator`, `cacheManager` with
`cacheResolver`, `sync` with other operations, several caches or `unless`,
an operation without cache names (unless a cache resolver picks them),
`@Cacheable` / `@CachePut` on a method returning a `Stream`.

That check is the bean `cacheOperationValidator`, in a module of its own
(`springBootStarterCacheStartupChecksAutoConfiguration`) that the
generator puts into the build by `spring.main.startup-checks.enabled`:
not set, in debug builds only, so a release build ships none
of its code and a wrong annotation fails at the member's first call;
`true` in `application.yml` or `application.properties` keeps it in every
build, `false` in none.

## Keys

Without `key`, the key is made of the arguments, as Spring's
`SimpleKeyGenerator` does: no arguments → `SimpleKey.empty`, one argument
→ the argument itself, several → `SimpleKey([...])`, which compares by
content (lists, sets and maps inside too).

`key`, `condition` and `unless` are SpEL expressions, written plain,
without `#{}`:

| Expression | Value |
|---|---|
| `#isbn` | the argument named `isbn` |
| `#p0`, `#a0` | the first argument |
| `#result` | the result (in `unless`; in `key` and `condition` of `@CachePut`; in `@CacheEvict` after the call); a call that throws has none ([When the call fails](#when-the-call-fails)); in the `key` or `condition` of `@Cacheable`, which run before the call, it is a build error |
| `#root.methodName` | `find` |
| `#root.method.name` | `find` (also `returnType`, `parameterTypes`, `parameterNames`, `parameterCount`) |
| `#root.args` | all arguments, `#root.args[1]` |
| `#root.target` | the bean |
| `#root.targetClass` | the bean's class name, `Books` |
| `#root.caches` | the cache names of the operation |
| `methodName`, `method`, `args`, `target`, `targetClass`, `caches` | the same without `#root.` (the `CacheExpressionRoot`) |
| `@region` | the bean named `region` |
| `authentication?.name`, `tenant` | a name an `EvaluationContextExtension` bean gives (see [Names of your own](#names-of-your-own-evaluationcontextextension)) |

A key that comes out `null` (from `key` or a key generator) fails the
call with an `ArgumentError`, as in Spring.

```dart
@Cacheable('books', key: '#isbn')                         // ignore the other arguments
Book find(String isbn, bool includeReviews) => ...;

@Cacheable('books', key: "#isbn + '-' + #lang")            // a combined key
Book translated(String isbn, String lang) => ...;

@Cacheable('books', condition: '#isbn.length() == 13')     // cache 13-digit ISBNs only
Book findIsbn(String isbn) => ...;

@Cacheable('books', unless: '#result == null')            // do not remember misses
Book? maybe(String isbn) => ...;

@CachePut('books', key: '#result.isbn')                   // Book is @Introspected
Book save(Book book) => ...;
```

Reading properties or calling methods of your own objects (`#book.isbn`,
`#result.isbn`, `@clock.zone()`) needs `@Introspected()` on their class:
Dart has no reflection, so the generator writes the accessors SpEL uses.
Strings, numbers, lists and maps work as they are (`#isbn.length()`,
`#tags.size()`).

### Compiled by the build

The build compiles each `key`, `condition` and `unless` to Dart with the
method's types: `#isbn` is the `String` argument, `#result` the result as
its type, `methodName` the method's name. The interceptor calls the
compiled function instead of interpreting the text. A misspelt argument or
member (`#book.titel`, with "did you mean 'title'?") is a build error, and
so is `#result` where the call has not run yet, all in the build's one
report. A property of a value the build sees as `Object` is read by its
name through the property accessors the interpreter's context has. What
the build does not compile (`T(...)`, a selection, a String method such
as `length()`, a method of a value of type `Object`) and an expression
that uses a name of an extension (below) are interpreted at each call; a
compiled function that throws is interpreted again, and the interpreter's
value or error is the answer.

Operations written in code take the compiled form next to the text, a
function of a `SpelInput` (the arguments, the `CacheExpressionRoot`, the
result). A `CacheOperationSource` of yours gives them to an interceptor
built by hand:

```dart
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

/// `find` of any bean is cached in `books`, by its name and first argument.
final class FindCaching implements CacheOperationSource {
  @override
  List<CacheOperation> getCacheOperations(MethodSignature signature) => [
    if (signature.name == 'find')
      CacheableOperation(
        name: '${signature.declaringType}.find',
        cacheNames: const ['books'],
        key: "methodName + '-' + #p0",
        compiledKey: (input) =>
            '${(input.root! as CacheExpressionRoot).methodName}-'
            '${input.arguments[0]}',
        unless: '#result == null',
        compiledUnless: (input) => input.result == null,
      ),
  ];
}

final interceptor = CacheInterceptor(
  cacheManager: InMemoryCacheManager(),
  cacheOperationSource: FindCaching(),
);
```

Without `compiledKey`, the interceptor interprets `key`; the two must say
the same.

### Names of your own: `EvaluationContextExtension`

The expressions read the names of the application's
`EvaluationContextExtension` beans (spring_core_dart's), as the queries and
method security do. With spring_security_core, Spring Security's extension
gives the current user (`authentication`, `principal`, `hasRole(...)`):

```dart
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

@Service()
class Notes {
  /// One entry per user.
  @Cacheable('notes', key: 'authentication?.name')
  Future<List<String>> mine() async => ['first note'];
}
```

Without a key that reads the user, `mine()` would have one entry, the
first caller's, for everyone. On a repository query that reads the user
(`@Query('... where owner = :#{authentication?.name}')`), such a
`@Cacheable` or `@CachePut` is a build error that gives the key to write;
on a method of your own the build cannot see what the method reads, so the
key is yours to get right (spring_boot_starter_data's README, "Caching a
query that reads the user").

An extension of yours gives names of its own:

```dart
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

/// The tenant of the current request; a filter of the application sets it.
@Component()
class TenantHolder {
  String current = 'default';
}

/// `tenant` in every expression.
@Component()
class TenantExtension extends EvaluationContextExtension {
  TenantExtension(this.holder);

  final TenantHolder holder;

  @override
  String get extensionId => 'tenancy';

  @override
  Map<String, Object?> get properties => {'tenant': holder.current};
}

@Service()
class Catalog {
  /// One entry per tenant and ISBN.
  @Cacheable('books', key: "tenant + ':' + #isbn")
  Future<String> title(String isbn) async => 'Title of $isbn';
}
```

The same extension, given to an interceptor built by hand:

```dart
final interceptor = CacheInterceptor(
  cacheManager: InMemoryCacheManager(),
  extensions: [TenantExtension(TenantHolder())],
);
```

An expression that uses a name of an extension is interpreted at each call.
The build reads the extension's names from its code (the literal keys of
`properties` here, and its id): the other expressions are still compiled,
and a misspelt name is still a build error. Keys the code cannot show (read
from the configuration) are declared with `@SpelContributes`; without it,
every name the build does not know is left to the interpreter. The names of the root (`methodName`, `method`, `args`,
`target`, `targetClass`, `caches`) keep their meaning whatever an extension
gives, and an extension that declares one fails the build. The interceptor
reads the extensions at the first expression, so the beans an extension
needs (a cached one, say) are still advised.

The extension's id, `tenancy`, is none of its names. As in Spring Data, a
bare name that is an extension's id is the extension itself, before any
property of that name: with an id `tenant` beside the property `tenant`, a
key `tenant` would read the extension, the same for every tenant, and only
`tenant.tenant` the property. Of two extensions that give a name, the one
sorted later answers it (by `Ordered`, then the order of the beans).

## Async methods

Methods returning a `Future` cache the **value**, not the future: the
value is stored when the future completes, a hit returns an already
completed `Future`, and errors are never cached, so the next call tries
again.

```dart
// Callers asking for the same price at the same time share one request.
@Cacheable('prices', sync: true)
Future<double> price(String isbn) => api.price(isbn);
```

With `sync: true`, calls that arrive while the first one is still running
wait for it instead of calling `api.price` again. As in Spring, a `sync`
operation must be the only cache annotation of the method, use one cache
and have no `unless`. The waiting is shared per cache and key, not per
method: two `sync` methods that use the same cache and compute the same
key share one pending result, even though they are different methods.
Inside a transaction it is shared only with the calls of the same
transaction (see [Transactions](#transactions)).

A `Stream` cannot be cached: it can be listened to once, so the cached
stream would fail every later caller. `@Cacheable` and `@CachePut` on a
method returning a `Stream` fail the build (and the startup, for
hand-written proxies). Collect the values instead:

```dart
@Cacheable('events')
Future<List<Event>> recent() => api.events().toList();
```

## Transactions

With the data starter (`spring_boot_starter_data`) a method can carry a
cache annotation and `@Transactional` together, and the cache knows the
transaction a call runs in.

### The cache is outside the transaction

The advice of a bean method runs in a fixed order (`AdvisorOrder` in
spring_core_dart), from the outside in: `@Retryable`, then the cache
annotations, then `@Transactional`. So:

- a hit returns the cached value without opening a transaction: no
  connection is checked out, no `BEGIN` and `COMMIT` go to the database;
- a miss runs the method in its transaction and stores the result once
  that transaction has committed; a method that throws, or whose commit
  fails, stores nothing, and the entries its `@CachePut` and
  `@CacheEvict` name are removed ([When the call fails](#when-the-call-fails));
- with `@Retryable`, each attempt is a new transaction, and a failed
  attempt caches nothing. The failure removal of a `@CachePut` or a
  `@CacheEvict` ([When the call fails](#when-the-call-fails)) is made once
  per failed attempt, since the cache is inside the retries: a method
  retried twice before it succeeds evicts its key twice, then puts the
  value of the attempt that succeeded after its commit; one that fails
  every attempt evicts once per attempt. Called inside a transaction it
  did not open, a `@Retryable` method is not retried at all (the data
  starter's rule), so there is one attempt and one removal.

Before 0.12 the cache ran inside the transaction: a hit still opened one,
and a result was stored before its commit, where a reader could see a
value that a rollback then took back.

```dart
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@Table('books')
class Book {
  Book({required this.isbn, required this.title, this.id});

  @Id()
  int? id;
  String isbn;
  String title;
}

abstract interface class BookRepository
    implements ListCrudRepository<Book, int> {
  Future<Book?> findByIsbn(String isbn);
}

@Service()
class Catalog {
  Catalog(this.books);
  final BookRepository books;

  // A hit answers without a transaction; a miss reads in a read-only one
  // and is stored once it has committed.
  @Cacheable('titles')
  @Transactional(readOnly: true)
  Future<String?> title(String isbn) async =>
      (await books.findByIsbn(isbn))?.title;

  // The entry goes once the new title is committed: a reader in between
  // cannot cache the old title again.
  @CacheEvict('titles', key: '#isbn')
  @Transactional()
  Future<void> rename(String isbn, String title) async {
    final book = await books.findByIsbn(isbn);
    if (book == null) {
      return;
    }
    book.title = title;
    await books.save(book);
  }
}
```

### When the call fails

Since the cache is outside the transaction, an error can reach it after
the method's transaction has committed: an `afterCommit` callback (a
`TransactionSynchronization`) threw, or the database committed but its
answer to `COMMIT` was lost, and the data starter throws a
`TransactionSystemException`. The data has changed, and the call failed.
So when the method throws, or its `Future` fails, the cache removes the
entries the call would have written whose keys the arguments give, before
the caller gets the error:

| Annotation | After the method returned | After it threw |
|---|---|---|
| `@Cacheable` | stores the result of a miss | stores nothing |
| `@CachePut` | stores the result under its key | removes its key; nothing with a key reading `#result` |
| `@CacheEvict` | removes its key | the same; nothing with a key reading `#result` |
| `@CacheEvict(allEntries: true)` | removes every entry | removes nothing |
| `@CacheEvict(beforeInvocation: true)` | removed before the call | removed before the call, nothing more |

- Any error counts. Seen from outside the transaction, an error after the
  commit looks like one before it, and a method can change data and then
  fail in other ways too: through a `TransactionTemplate` that committed,
  or a remote service it called. An eviction too many costs one miss; an
  entry left stale answers until it expires, and the caches in memory
  keep their entries for good unless a time to live is set.
- A failed call never empties a cache. Any caller can make a call fail
  (invalid input fails method validation, which runs inside the cache
  advice), so clearing a cache on an error would let an anonymous client
  send every read to the database, request after request. A failed call
  has no `#result`, so a `key` that reads it removes nothing, and an
  `allEntries` eviction clears only after a return. On methods that can
  fail, prefer keys made of the arguments:
  `@CachePut('books', key: '#book.isbn')` removes its entry after an
  error, where `key: '#result.isbn'` leaves it as it was. To empty a
  cache whatever the outcome, use
  `@CacheEvict('books', allEntries: true, beforeInvocation: true)`, as in
  Spring.
- A `condition` that reads `#result` counts as passing, and `unless` is
  not read.
- What does not need the result is decided as after a normal return: a
  `condition` on the arguments that is `false` removes nothing.
- The caller always gets the method's error. A removal that fails goes to
  the `CacheErrorHandler`; what the handler throws again (the default one
  does), and a key or a condition that cannot be computed, is logged at
  error level to `spring.cache`, with the cache's name and the type of the
  key, never the key.
- Inside a transaction the method joined, the removals wait for that
  transaction to end, like the other writes
  ([Writes wait for the commit](#writes-wait-for-the-commit)), and are
  made whether it commits or rolls back. With
  `spring.cache.transaction-aware: false` they are made at once.
- `sync: true` goes on a `@Cacheable` alone: a failed call stores
  nothing.

```dart
@Service()
class Titles {
  Titles(this.books);
  final BookRepository books;

  // When the answer to COMMIT is lost, the caller gets a
  // TransactionSystemException, and the entry is removed all the same:
  // the next read asks the database, which may hold the new title.
  @CacheEvict('titles', key: '#isbn')
  @Transactional()
  Future<void> fix(String isbn, String title) => _rename(isbn, title);

  // The new title is stored once the transaction has committed; after an
  // error the entry is removed. The key is an argument: a key reading
  // #result would leave the entry as it was after an error.
  @CachePut('titles', key: '#isbn')
  @Transactional()
  Future<String> retitle(String isbn, String title) async {
    await _rename(isbn, title);
    return title;
  }

  Future<void> _rename(String isbn, String title) async {
    final book = await books.findByIsbn(isbn);
    if (book == null) {
      throw StateError('No book with ISBN $isbn');
    }
    book.title = title;
    await books.save(book);
  }
}
```

Written by hand, with a `TransactionTemplate` and the cache itself, the
same two methods are:

```dart
@Component()
class TitleFixes {
  TitleFixes(this.transactions, this.books, CacheManager caches)
    : titles = caches.getCache('titles')!;

  final TransactionTemplate transactions;
  final BookRepository books;
  final Cache titles;

  // As @CacheEvict: the entry goes once the call is over, whether it
  // returned or threw.
  Future<void> fix(String isbn, String title) async {
    try {
      await transactions.executeWithoutResult((_) => _rename(isbn, title));
    } finally {
      titles.evict(isbn);
    }
  }

  // As @CachePut: the new title after a commit, no entry after an error.
  Future<String> retitle(String isbn, String title) async {
    try {
      await transactions.executeWithoutResult((_) => _rename(isbn, title));
    } on Object {
      titles.evict(isbn);
      rethrow;
    }
    titles.put(isbn, title);
    return title;
  }

  Future<void> _rename(String isbn, String title) async {
    final book = await books.findByIsbn(isbn);
    if (book == null) {
      throw StateError('No book with ISBN $isbn');
    }
    book.title = title;
    await books.save(book);
  }
}
```

When such methods run inside a transaction of their caller's, wrap
`titles` in a `TransactionAwareCacheDecorator`
([By hand](#by-hand-transactionawarecachedecorator)), so that their writes
wait for its end as the annotations' do. A `CacheInterceptor` you build
yourself, for a proxy made by hand, removes the entries of a failed call
as the starter's does.

Spring writes and removes nothing after an exception (but for
`beforeInvocation`): its cache advice has no fixed place around the
transaction, and an exception there usually means a rollback.

### Writes wait for the commit

A cached method often runs inside a transaction that someone else opened:
a `@Transactional` method calls it, or code runs it in a
`TransactionTemplate`. The method joins that transaction, so its own end
is not the commit. The starter then holds what the annotations put, evict
or clear until that outer transaction ends:

- when it commits, the writes are made, in the order they were asked for;
- until then, other callers read the cache as it was, and the
  transaction's own reads miss the entries it wrote (and every entry of a
  cache it cleared): a cached method called again in the same transaction
  runs, and sees what the transaction changed;
- when it does not commit (a rollback, or a commit whose outcome is
  unknown), it stores nothing of its own: what it would have put or
  evicted is evicted, and what it would have cleared is cleared. A method
  it called may have committed a transaction of its own
  (`Propagation.requiresNew`), and a commit that failed may have written,
  so the entries it touched are not trusted;
- a nested block that goes back to its savepoint (`Propagation.nested`)
  has what it wrote evicted instead, when the transaction ends; what was
  written before the savepoint is made as usual;
- `sync: true` callers share a running call only within one transaction,
  or outside all of them: a call that may read what its transaction has
  not committed is never handed to another caller;
- `putIfAbsent`, `evictIfPresent` and `invalidate`, which answer what the
  cache holds now, act at once, as in Spring.

```dart
@Service()
class Shelves {
  Shelves(this.catalog);
  final Catalog catalog;

  // One transaction for every rename: the entries go when it ends, not
  // one by one while it runs.
  @Transactional()
  Future<void> renameAll(Map<String, String> titles) async {
    for (final MapEntry(key: isbn, value: title) in titles.entries) {
      await catalog.rename(isbn, title);
    }
  }
}
```

**After the commit, at once.** Once the transaction has committed or
rolled back, nothing waits for its end any more: what the application's
`afterCommit` and `afterCompletion` callbacks (a
`TransactionSynchronization`) write, themselves or through a cached
method they call, is made at once. The writes the transaction held are
made before those callbacks run, so a newer value written in
`afterCommit` is not overwritten by an older one held for the commit. In Spring, a write made there through its
`TransactionAwareCacheDecorator` is held for a commit that has already
happened, and lost.

```dart
@Service()
class Editions {
  Editions(this.catalog);
  final Catalog catalog;

  @Transactional()
  Future<void> retitle(String isbn, String title) async {
    await catalog.rename(isbn, title); // the eviction waits for the commit
    TransactionSynchronizationManager.registerSynchronization(
      WarmTitle(catalog, isbn),
    );
  }
}

// Reads the title again once the rename has committed: the eviction is
// made first, then the new title is cached at once.
final class WarmTitle extends TransactionSynchronization {
  WarmTitle(this.catalog, this.isbn);
  final Catalog catalog;
  final String isbn;

  @override
  Future<void> afterCommit() async {
    await catalog.title(isbn);
  }
}
```

**On by default, unlike Spring.** Spring writes at once unless its cache
manager is made transaction-aware (`TransactionAwareCacheManagerProxy`,
or `setTransactionAware(true)`). Here the annotations hold their writes
whenever the application has a `TransactionLifecycleRegistry` bean (the
data starter's); without one they write at once. To write at once inside
transactions too, as Spring does:

```yaml
# lib/resources/application.yml
spring:
  cache:
    transaction-aware: false
```

**`false` also leaves the code out of the build.** The generator reads the
key in `application.yml` or `application.properties` without a profile.
There, `false` leaves out the module
`springBootStarterCacheTransactionAwareAutoConfiguration`, which holds the
writes: none of its code is compiled into the application. Not set, or
`true`, keeps it. In a build that has the module, `false` set in a profile
or at run time (an environment variable, a command-line argument) turns
it off as well. `true` set there cannot bring back what the build left
out: the start logs a warning on `spring.cache` that says to set the key
without a profile and run `build_runner` again, and the writes are made
at once.

A write made when the transaction ends that fails goes to the
`CacheErrorHandler`; when the handler throws it again (the default one
does), or for a decorator made without one, it is logged to
`spring.cache`, with the cache's name and the type of the key, never the
key: the caller has returned already, and the other writes are still
made.

### By hand: `TransactionAwareCacheDecorator`

Code that writes to a cache itself goes straight to it. Wrap the cache in
a `TransactionAwareCacheDecorator` to hold those writes too:

```dart
@Component()
class TitleCorrections {
  TitleCorrections(
    this.transactions,
    this.books,
    CacheManager caches,
    TransactionLifecycleRegistry registry,
  ) : titles = TransactionAwareCacheDecorator(
        caches.getCache('titles')!,
        registry,
      );

  final TransactionTemplate transactions;
  final BookRepository books;
  final Cache titles;

  Future<void> correct(String isbn, String title) =>
      transactions.executeWithoutResult((_) async {
        final book = await books.findByIsbn(isbn);
        if (book == null) {
          return;
        }
        book.title = title;
        await books.save(book);
        titles.put(isbn, title); // made once the transaction has committed
      });
}
```

Or wrap the whole manager in a `TransactionAwareCacheManagerProxy`, for
the code that reaches the caches by hand, or to keep some caches waiting
when `spring.cache.transaction-aware` is `false`:

```dart
@Configuration()
class CacheSetup {
  // Every cache of the manager holds its writes until the commit, for the
  // annotations and for code that uses the caches by hand.
  @Bean()
  CacheManager cacheManager(TransactionLifecycleRegistry registry) =>
      TransactionAwareCacheManagerProxy(
        InMemoryCacheManager(cacheNames: ['titles']),
        registry,
      );
}
```

An `AsyncCache` (the caches on disk) stays one behind the decorator, and
a `KeyScopingCache` keeps its own keys.

The annotations reach the decorator through a `CachePostProcessor` bean
([below](#8-around-every-cache-cachepostprocessor)),
`TransactionAwareCachePostProcessor`, which the module above declares. A `CacheInterceptor` you build yourself, for a proxy made by
hand, takes it in the same way:
`CacheInterceptor(cachePostProcessors: [TransactionAwareCachePostProcessor(registry)])`.

## The default: caches in memory

Without any setup the starter creates the `cacheManager` bean, an
`InMemoryCacheManager` (Spring's `ConcurrentMapCacheManager`):

- each cache is an `InMemoryCache`, a map in the memory of the running
  app, created the first time an annotation names it (`'books'`, ...);
- entries are lost when the app stops, and when the context restarts
  (also on a hot reload that changes beans): the cache starts empty;
- nothing expires and there is no size limit unless you set them (below);
  the time to live is measured on a monotonic clock, as Caffeine's
  ticker, so setting the device's or server's clock neither keeps
  entries longer nor drops them early;
  expired entries are dropped when they are read, and writes sweep out
  the others now and then (after a burst of writes, the writes a time to
  live or two later do; a cache no longer written keeps them until they
  are read);
- `null` results are stored too: a stored `null` is a hit, as in Spring;
- one app, one isolate: the cache is not shared between processes,
  isolates or devices.

That is right for most caches: results of slow calls that are cheap to
recompute after a restart.

### Properties

The default manager is built from `spring.cache.*`, only when the
application declares no `CacheManager` of its own:

| Property | Default | Meaning |
|---|---|---|
| `spring.cache.type` | `generic` with `Cache` beans, else `simple` | `generic`: a `SimpleCacheManager` of the `Cache` beans (at least one needed); `simple`: caches in memory; `disk`: caches on disk that outlive a restart (below; not Spring Boot's); `none`: cache nothing (the annotations stay, the methods always run). Another value fails the start |
| `spring.cache.cache-names` | — | a fixed set of caches, such as `books,authors` or a YAML list; an annotation naming another cache then fails. Without it (or empty), caches are created on first use |
| `spring.cache.simple.time-to-live` | none | how long entries live: `10m`, `30s`, `PT1H`, or milliseconds. `0` or more: `0` keeps nothing (as Caffeine's `expireAfterWrite(Duration.ZERO)`); a negative value fails the start with an error naming the property, as Caffeine refuses one |
| `spring.cache.simple.max-size` | none | the most entries per cache; the least recently used go first. `0` or more: `0` keeps nothing (as Caffeine's `maximumSize(0)`); a negative value fails the start with an error naming the property |
| `spring.cache.simple.caches.<name>.time-to-live` | — | the same for one cache (also checked at the start) |
| `spring.cache.simple.caches.<name>.max-size` | — | the same for one cache (also checked at the start) |
| `spring.cache.disk.time-to-live` | none | `type: disk`: how long entries live, by the wall clock (it outlives a restart) |
| `spring.cache.disk.caches.<name>.time-to-live` | — | the same for one cache |
| `spring.cache.disk.max-size` | none | the most bytes each cache keeps on disk, only its own folder counted; the oldest written go first |
| `spring.cache.disk.directory` | `.spring/cache` | the folder where no `CacheStore` bean gives a place (a server; a Flutter app keeps them in its `cache` place) |
| `spring.cache.disk.version` | none | the version entries are written by; an entry of another one is not read |
| `spring.cache.resource-version` | `false` | a key made of a resource that knows its content's version is its address and that version |
| `spring.cache.transaction-aware` | `true` | what the annotations put, evict or clear inside a transaction waits for its commit (see [Transactions](#transactions)); `false` writes at once, as Spring does. Read by the build too: `false` without a profile leaves the code that holds the writes out of the application, and `true` set only in a profile or at run time is reported at the start. Not Spring Boot's; it applies whatever the cache manager, the application's own included |

A cache name with dots goes in brackets, as in any Spring Boot map
(`spring.cache.simple.caches[books.byIsbn].max-size=2`; in YAML the key
`"[books.byIsbn]":`); written plainly
(`spring.cache.simple.caches.books.byIsbn.max-size`) it works too: the
property is the end of the key (`max-size`, `time-to-live`, or a relaxed
form: `maxSize`, `max_size`, `MAXSIZE`), the rest the cache name. Every
per-cache value is checked at the start, whether the cache exists yet or
not.

In environment variables, as in Spring Boot:
`SPRING_CACHE_SIMPLE_CACHES_BOOKS_MAX_SIZE=5` or `..._BOOKS_MAXSIZE=5`,
`SPRING_CACHE_SIMPLE_CACHES_PRICES_TIME_TO_LIVE=30s` or
`..._PRICES_TIMETOLIVE=30s`. The cache name comes out in lower case, so a
name with capitals or dashes cannot be set this way (in Boot neither); a
`_` inside it is a dot here (`..._BOOKS_BYISBN_MAX_SIZE` sets the cache
`books.byisbn`; Boot binds nothing for it).

```properties
# lib/resources/application.properties
spring.cache.simple.time-to-live=10m
spring.cache.simple.max-size=1000
spring.cache.simple.caches.prices.time-to-live=30s     # prices go stale faster
```

Inject the manager to look at or clear caches by hand:

```dart
// An admin action: drop every cached book.
@Component()
class CacheAdmin {
  CacheAdmin(this.caches);
  final CacheManager caches;

  void clearBooks() => caches.getCache('books')?.clear();
}
```

To adjust the starter's manager without replacing it, for example to
create some caches at startup, declare a `CacheManagerCustomizer` bean:
each one is called once with the new manager. The function
`cacheManagerFromProperties(environment)` builds the same manager for a
`CacheManager` bean of your own, such as one that wraps it.

## Caches that outlive a restart: `type: disk`

```yaml
spring:
  cache:
    type: disk                # simple: memory; disk: kept across restarts
    disk:
      time-to-live: 1h        # by the wall clock: it outlives a restart
      max-size: 50MB          # per cache; the oldest written go first
      caches:
        profiles: { time-to-live: 10m }
```

Each entry is one file, `spring/caches/<cache>/<hash of the key>.json`,
in the application's `CacheStore`: a Flutter app's `cache` place
(IndexedDB in a browser; the Flutter starter gives it), a folder
elsewhere (`spring.cache.disk.directory`, `.spring/cache` by default). The
value goes through the application's `ObjectMapper`, so a cached class needs
`@Introspected()` or a JSON serializer; a `Resource` with an address is kept
as its address. The store answers later, so the caches are `AsyncCache` instances:
the methods return a `Future` (a method that does not is a start-up error
naming it).

The caches on disk hold data, the results of methods. The files an app
downloads (images, videos) are the Flutter starter's resources' cache,
`spring.flutter.resources.cache.*`: a folder of their own beside
`spring/caches/`, with a limit of their own; neither counts towards the
other's, and clearing one leaves the other.

```dart
@Cacheable('profiles')
Future<Profile> profile(String userId) => api.profile(userId);
```

### Several stores: memory in front of the disk

```dart
@Configuration()
class CacheConfig {
  @Bean()
  @Primary()
  CacheManager memory() => InMemoryCacheManager(
    defaultSpec: const CacheSpec(timeToLive: Duration(minutes: 1)),
  );

  @Bean()
  CacheManager disk(CacheStore store, ObjectMapper mapper,
          Introspector introspector) =>
      DiskCacheManager(store: store, mapper: mapper,
          introspector: introspector,
          timeToLive: const Duration(days: 1));

  // Not Spring's: memory first, then the disk; a hit on the disk is
  // copied into memory, a put and an evict go to both.
  @Bean()
  CacheManager layered(CacheManager memory, CacheManager disk) =>
      LayeredCacheManager([memory, disk]);
}

@Cacheable('books', cacheManager: 'layered')
Future<List<Book>> books() => api.books();
```

`CompositeCacheManager` (Spring's) instead asks several managers for a
cache name, the first that has it giving it.

A result made from a file the Flutter starter keeps can be keyed by the
version of that file's content: `spring.cache.resource-version: true` (off
by default, as the version is a digest of the file).

## Your own cache or manager

The annotations only talk to two interfaces, so anything can stand behind
them:

| Type | What it does | Built in |
|---|---|---|
| `CacheManager` | finds a cache by name (`getCache('books')`) | `InMemoryCacheManager`, `SimpleCacheManager`, `NoOpCacheManager` |
| `Cache` | one cache: `get`, `put`, `evict`, `clear`, ... | `InMemoryCache`, `NoOpCache` |

**Declare a `CacheManager` bean and the starter's one steps aside** (it is
created only when there is none). The `spring.cache.*` properties then no
longer apply: your bean decides.

### 1. The default, configured in code

```dart
@Configuration()
class CacheSetup {
  @Bean()
  CacheManager cacheManager() => InMemoryCacheManager(
    cacheNames: ['books', 'prices'],                     // only these two
    defaultSpec: const CacheSpec(timeToLive: Duration(minutes: 10)),
    specs: {'prices': const CacheSpec(timeToLive: Duration(seconds: 30))},
  );
}
```

### 2. Your own storage

To keep entries somewhere else, such as a file or a key-value database so
they survive a restart, implement `Cache`. With the `CacheDefaults` mixin
four methods are enough; `putIfAbsent`, `evictIfPresent` and `invalidate`
are derived from them. Then hand your caches to a `SimpleCacheManager`
(Spring's `SimpleCacheManager`), alone or mixed with in-memory ones:

```dart
import 'dart:convert';

/// Any synchronous key-value storage: a file, a key-value database, ...
abstract interface class KeyValueStore {
  String? read(String key);
  void write(String key, String value);
  void delete(String key);
  void deleteAll({required String prefix});
}

/// Entries kept in the store as JSON, so they survive a restart.
final class StoreCache with CacheDefaults implements Cache {
  StoreCache(this.name, this.store);

  @override
  final String name;
  final KeyValueStore store;

  String _key(Object? key) => '$name:$key';

  @override
  ValueWrapper? get(Object? key) => switch (store.read(_key(key))) {
    null => null,                               // a miss: the method runs
    final json => ValueWrapper(jsonDecode(json)), // a hit (also a stored null)
  };

  @override
  void put(Object? key, Object? value) =>
      store.write(_key(key), jsonEncode(value));

  @override
  void evict(Object? key) => store.delete(_key(key));

  @override
  void clear() => store.deleteAll(prefix: '$name:');
}

@Configuration()
class CacheSetup {
  @Bean()
  CacheManager cacheManager(KeyValueStore store) => SimpleCacheManager([
    StoreCache('books', store),   // kept in the store
    InMemoryCache('prices'),      // in memory
  ]);
}
```

What to keep in mind:

- **Return `ValueWrapper` for a hit and `null` for a miss.**
  `ValueWrapper(null)` is a cached `null`; returning plain `null` makes the
  method run again.
- **Keys** are the method arguments (one argument: the argument itself;
  several: a `SimpleKey`), or what `key:` computes. A store that needs
  strings must turn them into strings: `'$key'` works for strings, numbers
  and `SimpleKey`; for your own classes override `toString`, or set
  `key: '#isbn'` so the key is a string anyway.
- **Values** are whatever the methods return. A store outside memory must
  serialize them: JSON for maps, lists, strings and numbers; your classes
  need `toJson` / `fromJson` (decode in `get` into the right type).
- **`invalidate()`** of `CacheDefaults` always returns `true`, also for an
  empty cache. The annotations never call it; implement it yourself if
  your code needs to know whether there were entries.
- **The `Cache` interface is synchronous**, as in Spring. For an
  asynchronous store (SQLite, `shared_preferences` in Flutter, a server),
  keep the entries in memory, load the stored ones in the background
  (until then calls are misses: the methods simply run) and write changes
  back in the background:

  ```dart
  import 'dart:async'; // unawaited

  final class WriteBehindCache with CacheDefaults implements Cache {
    WriteBehindCache(this.name, this.store) {
      unawaited(
        store.readAll(prefix: '$name:').then((entries) {
          entries.forEach((key, json) => _memory.putIfAbsent(
            key.substring(name.length + 1),
            () => jsonDecode(json),
          ));
        }),
      );
    }

    @override
    final String name;
    final AsyncStore store;               // Future-based API
    final _memory = <String, Object?>{};

    @override
    ValueWrapper? get(Object? key) =>
        _memory.containsKey('$key') ? ValueWrapper(_memory['$key']) : null;

    @override
    void put(Object? key, Object? value) {
      _memory['$key'] = value;
      unawaited(store.write('$name:$key', jsonEncode(value)));
    }

    @override
    void evict(Object? key) {
      _memory.remove('$key');
      unawaited(store.delete('$name:$key'));
    }

    @override
    void clear() {
      _memory.clear();
      unawaited(store.deleteAll(prefix: '$name:'));
    }
  }
  ```

- **Errors** thrown by your cache reach the caller of the cached method
  (Spring's default too); catch them inside the cache if a broken store
  should only mean "no cache", or see `CacheErrorHandler` in
  [section 7](#7-defaults-for-everything-cachingconfigurer).

### 3. Caches created on demand

`SimpleCacheManager` knows only the caches it was given:
`@Cacheable('other')` then fails with "Cannot find cache named 'other'".
To create caches when they are first named, implement `CacheManager`:

```dart
final class StoreCacheManager implements CacheManager {
  StoreCacheManager(this.store);
  final KeyValueStore store;
  final _caches = <String, Cache>{};

  @override
  Cache? getCache(String name) =>
      _caches.putIfAbsent(name, () => StoreCache(name, store));

  @override
  Iterable<String> get cacheNames => _caches.keys;
}
```

### 4. Several managers

To keep the starter's manager (or your main one) for most methods and use
another one for some, give the other one a name, hide it from injection by
type (`autowireCandidate: false`), and name it in the annotation:

```dart
@Configuration()
class CacheSetup {
  // Sessions are kept in the store; everything else stays in memory.
  @Bean(autowireCandidate: false)
  CacheManager sessionCaches(KeyValueStore store) =>
      SimpleCacheManager([StoreCache('sessions', store)]);
}

@Cacheable('sessions', cacheManager: 'sessionCaches')
Session load(String token) => ...;
```

### 5. Your own keys

When the arguments do not make a good key as they are, implement
`KeyGenerator`, declare it as a bean and name it in the annotation:

```dart
// "978-0-00" and "978000" are the same book.
final class IsbnKeys implements KeyGenerator {
  const IsbnKeys();

  @override
  Object? generate(Object target, MethodSignature method, List<Object?> args) =>
      (args.first! as String).replaceAll('-', '');
}

@Configuration()
class Keys {
  @Bean()
  KeyGenerator isbnKeys() => const IsbnKeys();
}

@Cacheable('books', keyGenerator: 'isbnKeys')
Book find(String isbn) => ...;
```

### 6. Choosing caches per call: `CacheResolver`

A `CacheResolver` decides at each call which caches an operation uses,
for example one cache per tenant. It sees the operation (its cache names,
key, ...), the bean, the method and the arguments. Declare it as a bean
and name it with `cacheResolver:`, in the annotation or in
`@CacheConfig`:

```dart
// Each tenant gets its own caches: "acme.books", "globex.books", ...
final class TenantCacheResolver implements CacheResolver {
  TenantCacheResolver(this.manager, this.tenants);
  final CacheManager manager;
  final TenantContext tenants;

  @override
  Iterable<Cache> resolveCaches(CacheOperationInvocationContext context) => [
    for (final name in context.operation.cacheNames)
      manager.getCache('${tenants.current}.$name')!,
  ];
}

@Configuration()
class CacheSetup {
  @Bean()
  CacheResolver tenantCacheResolver(CacheManager manager, TenantContext tenants) =>
      TenantCacheResolver(manager, tenants);
}

@Cacheable('books', cacheResolver: 'tenantCacheResolver')
Book find(String isbn) => ...;
```

Spring (Java):

```java
@Cacheable(cacheNames = "books", cacheResolver = "tenantCacheResolver")
Book find(String isbn) { ... }
```

Built in: `SimpleCacheResolver(manager)` (the default: the operation's
names in the cache manager) and `NamedCacheResolver(manager, ['audit'])`
(always the same caches; the operations then need no names). As in Spring
Boot, the starter's `cacheManager` backs off when a bean named
`cacheResolver` exists.

### 7. Defaults for everything: `CachingConfigurer`

One bean implementing `CachingConfigurer` sets the defaults of all cache
operations; a method returning `null` (the default) keeps the starter's:

| Method | Default |
|---|---|
| `cacheManager()` | the `CacheManager` bean |
| `cacheResolver()` | `SimpleCacheResolver` of the cache manager |
| `keyGenerator()` | `SimpleKeyGenerator` |
| `errorHandler()` | `SimpleCacheErrorHandler`: cache errors reach the caller |

```dart
@Configuration()
class CacheSetup with CachingConfigurer {
  @override
  KeyGenerator keyGenerator() => const IsbnKeys();

  // A cache that is down: log, run the method, carry on.
  @override
  CacheErrorHandler errorHandler() => const LoggingCacheErrorHandler();
}
```

Spring (Java):

```java
@Configuration
@EnableCaching
class CacheSetup implements CachingConfigurer {
  @Override
  public KeyGenerator keyGenerator() { return new IsbnKeys(); }

  @Override
  public CacheErrorHandler errorHandler() { return new LoggingCacheErrorHandler(); }
}
```

The methods are called once, when caching is first used. Return objects
(or beans injected into the configuration) rather than marking the
methods `@Bean`: Dart does not proxy `@Configuration` classes, so calling
a `@Bean` method creates a second instance.

With a `CacheErrorHandler` that does not rethrow, a failed `get` counts as
a miss (the method runs) and a failed `put`, `evict` or `clear` is
skipped. `LoggingCacheErrorHandler` logs them at warning level to
`spring.cache` (`logStackTraces: true` adds the stack trace), with the
cache's name and the type of the key, never the key: a key may hold an
e-mail address or a token. After a method that threw, the removals of
[When the call fails](#when-the-call-fails) report their failures to the
handler too, but the caller gets the method's error, and what the
handler throws is logged.

### 8. Around every cache: `CachePostProcessor`

A `CachePostProcessor` bean puts the caches the annotations use behind a
cache of its own, one that counts, logs or checks, without replacing the
cache manager or the resolver: code that reaches a cache by hand
(`caches.getCache('books')`) still gets it as it is. Each cache goes
through every `CachePostProcessor` once, the first time a call uses it,
in their order (`@Order`, `Ordered`), each one wrapping what the one
before returned; the annotations use what the last one returns.

```dart
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

/// Counts the hits and misses of every cache the annotations use.
@Component()
class CacheStatistics implements CachePostProcessor {
  final Map<String, int> hits = {};
  final Map<String, int> misses = {};

  @override
  Cache postProcessCache(Cache cache, CacheErrorHandler errorHandler) =>
      switch (cache) {
        // A cache on disk answers through AsyncCache.retrieve, and a
        // KeyScopingCache shares sync calls by its own keys: a counting
        // cache in front would hide both, so they stay as they are.
        AsyncCache() || KeyScopingCache() => cache,
        _ => CountingCache(cache, this),
      };

  void count(String cache, {required bool hit}) {
    final counts = hit ? hits : misses;
    counts[cache] = (counts[cache] ?? 0) + 1;
  }
}

/// Counts the reads of a cache, and leaves everything to it.
final class CountingCache implements Cache {
  CountingCache(this.target, this.statistics);

  final Cache target;
  final CacheStatistics statistics;

  @override
  String get name => target.name;

  @override
  ValueWrapper? get(Object? key) {
    final value = target.get(key);
    statistics.count(name, hit: value != null);
    return value;
  }

  @override
  void put(Object? key, Object? value) => target.put(key, value);

  @override
  ValueWrapper? putIfAbsent(Object? key, Object? value) =>
      target.putIfAbsent(key, value);

  @override
  void evict(Object? key) => target.evict(key);

  @override
  bool evictIfPresent(Object? key) => target.evictIfPresent(key);

  @override
  void clear() => target.clear();

  @override
  bool invalidate() => target.invalidate();
}
```

- `errorHandler` is the interceptor's (`CachingConfigurer.errorHandler()`,
  else `SimpleCacheErrorHandler`): a cache that writes later, when the
  call that asked has returned, reports its failures to it.
- The beans are looked up at the first cached call, not when the
  interceptor is made: a `CachePostProcessor` and what it injects are
  created then.
- A `CacheInterceptor` you build with `cachePostProcessors:` uses that
  list instead of the beans, the starter's
  `TransactionAwareCachePostProcessor` included: list it when its
  decorator is wanted.
- The starter's own, `TransactionAwareCachePostProcessor`
  ([Transactions](#transactions)), has the lowest precedence and comes
  after the application's: its decorator is in front of your cache, which
  sees the writes when they are made, at the commit.
- A cache whose readers do not all see the same entries implements
  `ReaderScopingCache`: `sync: true` callers share a running call only
  when their `readerScope` is equal. The transaction-aware decorator is
  one, whose scope is the transaction: only it sees what it wrote. A cache
  that keeps an entry under another key than the one it is asked with
  implements `KeyScopingCache` ([below](#differences-from-spring)). The
  interceptor asks the cache the last `CachePostProcessor` returned, so a
  wrapper of such a cache implements the interface too, and answers what
  the cache behind it answers.

## Testing

Cached results carry over between calls, which can hide behaviour in
tests. Switch caching off with a property:

```dart
final app = springBootTest(
  springApplication,
  properties: {'spring.cache.type': 'none'},
);
```

Or, declared with annotations on a test class:

```dart
@SpringBootTest(properties: {'spring.cache.type': 'none'})
class BooksTest {
  @Autowired()
  late Books books;
}
```

Or keep it on and check the cache through the `CacheManager` bean:
`app.getBean<CacheManager>().getCache('books')!.get('978-0')`, or an
`@Autowired() late CacheManager cacheManager;` field in a test class.

### Time to live in tests

The time to live runs on a monotonic stopwatch, in real time. A `clock`
given to `InMemoryCache` or `InMemoryCacheManager` moves expiry forward
but no longer holds entries alive (since 0.5.0): an entry expires once
its time to live has passed on the stopwatch **or** on the clock. With a
fixed clock and a time to live of 1 second, 0.4.3 still returned an
entry 1.2 seconds later; now it is gone. So, to test expiry:

- **Move a clock, don't wait.** A clock you move by hand needs nothing
  else:

  ```dart
  var now = DateTime.utc(2026);
  final cache = InMemoryCache('books',
      spec: const CacheSpec(timeToLive: Duration(minutes: 10)),
      clock: () => now);
  cache.put('978-0', book);
  now = now.add(const Duration(minutes: 9));
  expect(cache.get('978-0')?.value, book);
  now = now.add(const Duration(minutes: 1)); // the whole time to live
  expect(cache.get('978-0'), isNull);
  ```

- **`fake_async` alone expires nothing.** `async.elapse` moves fake time,
  not the stopwatch: a cache without a clock keeps its entries however
  far you elapse. Give it a clock that follows fake time,
  `() => clock.now()` (package `clock`, which `fakeAsync` fakes) or
  `async.getClock(start).now`, and write and read inside the same
  `fakeAsync`. Write the closure: the tear-off `clock.now` keeps the
  clock of the zone it was taken in, the real one outside `fakeAsync`.

  ```dart
  fakeAsync((async) {
    final cache = InMemoryCache('books',
        spec: const CacheSpec(timeToLive: Duration(minutes: 10)),
        clock: () => clock.now());
    cache.put('978-0', book);
    async.elapse(const Duration(minutes: 9));
    expect(cache.get('978-0')?.value, book);
    async.elapse(const Duration(minutes: 1));
    expect(cache.get('978-0'), isNull);
  });
  ```

- **Choose a long time to live.** Real time expires entries too, whatever
  the clock, so a time to live of a second can expire an entry the test
  still expects on a slow machine. Give minutes and move the clock past
  them. A clock set back before the write also counts as expired (it
  tells nothing then), so don't start a fake clock earlier than the
  writes it reads.
- **In an application test**, the `cacheManager` the starter makes from
  the properties has no clock: declare your own `InMemoryCacheManager`
  bean with the specs and a `clock` (it replaces the starter's), then
  move that clock.

## Differences from Spring

- No `@EnableCaching`: adding the starter turns caching on;
  `spring.cache.type=none` turns it off.
- `@Cacheable('books')` takes one name; several names go to
  `@Cacheable.of(cacheNames: [...])`, because a Dart constructor cannot
  have both an optional positional parameter and named ones.
- `#root.caches` holds cache names, `#root.targetClass` the class name,
  `#root.method` the `MethodSignature` (`name`, `returnType`, ... as
  text).
- The build compiles `key`, `condition` and `unless` to Dart with the
  method's types ([Compiled by the build](#compiled-by-the-build)), so a
  misspelt argument or member, and `#result` in the `key` or `condition`
  of `@Cacheable`, fail the build; Spring interprets them at each call
  and reports such mistakes there.
- The expressions read the names of the `EvaluationContextExtension`
  beans (`authentication?.name`, a `tenant` of yours); in Spring only the
  queries of Spring Data read them, which look a name up as here: an
  extension's id first, then the extensions sorted by their order and
  asked from the last.
- A `@Cacheable` or `@CachePut` on a repository query that reads the
  current user, with a key that does not, fails the build; Spring caches
  it under the arguments, and every user gets the rows cached for the
  first one.
- `CacheManagerCustomizer` is not generic: every customizer gets the
  manager and checks its type. The container finds beans by their exact
  type, so `CacheManagerCustomizer<InMemoryCacheManager>` could not be
  matched against a manager.
- `Future` results are cached by value (Spring 6.1 does the same for
  `CompletableFuture`).
- The `sync` wait is shared per cache and key, so two different `sync`
  methods with the same cache and key share one pending result; and per
  transaction, so a call inside one never hands its result to a caller
  outside it.
- The cache advice is always outside the transaction advice (and inside
  `@Retryable`), so a hit opens no transaction. Spring gives both
  advisors `LOWEST_PRECEDENCE` unless `@EnableCaching(order)` and
  `@EnableTransactionManagement(order)` order them.
- When the method throws, the keys of its `@CachePut` and the entries of
  its `@CacheEvict` are removed before the caller gets the error
  ([When the call fails](#when-the-call-fails)); Spring writes and removes
  nothing after an exception, unless `beforeInvocation`. Outside the
  transaction, the error may come after the commit.
- `LoggingCacheErrorHandler` and the log of the transaction-aware
  decorator name the type of the key, not the key; Spring's messages hold
  the key itself.
- Inside a transaction the annotations' writes wait for its commit by
  default (`spring.cache.transaction-aware`); Spring writes at once unless
  the manager is wrapped in a `TransactionAwareCacheManagerProxy` or set
  `transactionAware`. And where Spring's `TransactionAwareCacheDecorator`
  drops the writes of a transaction that does not commit and lets the
  transaction read the cache as it is, this one evicts the entries such a
  transaction wrote, and the transaction's own reads miss them.
- A write made in a transaction's `afterCommit` or `afterCompletion` is
  made at once. Spring's `TransactionAwareCacheDecorator` registers a
  synchronization for it then, whose `afterCommit` is never called: the
  write is lost.
- The annotations reach the transaction-aware decorator through a
  `CachePostProcessor`, an interface of this starter that wraps every
  cache the annotations use; Spring's `CacheInterceptor` uses the caches
  as the resolver gives them. `ReaderScopingCache` (a cache whose readers
  see different entries, so `sync: true` callers of different scopes never
  share a call) is this starter's too.
- Spring leaves the waiting of `sync` to the cache
  (`Cache.get(key, Callable)`). `Cache` has no value loader here: the
  interceptor keeps the calls that are running, by the cache's name and
  the key. A cache that keeps its entries under another key than the one
  it is asked with (one that adds the caller or a tenant) implements
  `KeyScopingCache`, whose `storedKey(key)` is then what the calls are
  shared by; without it two callers that the cache keeps apart would
  share one answer. `KeyScopingCache` is this starter's own interface.
- Built-in stores: memory, with time to live and size limit (Spring's
  `ConcurrentMapCacheManager` has neither; it needs Caffeine for that),
  and the disk (`type: disk`, `DiskCacheManager`), which Spring Boot does
  not have.
- `spring.cache.simple.time-to-live`, `spring.cache.simple.max-size` and
  `spring.cache.simple.caches.<name>.*` are this starter's: Spring Boot's
  `simple` type has no settings (time to live and size come from Caffeine
  or Redis there, under `spring.cache.caffeine.*` /
  `spring.cache.redis.*`). `spring.cache.type` knows `generic`, `simple`,
  `none` and this starter's `disk` (no `caffeine`, `redis`, `jcache`).
- `SimpleKeyGenerator` wraps a single collection argument in a
  `SimpleKey`, because Dart lists, sets and maps compare by identity and
  the key compares by content; Spring wraps only arrays.
- `Stream` results cannot be cached: `@Cacheable` / `@CachePut` on a
  method returning a `Stream` fail the build. Spring 6.1 collects a `Flux`
  into a list and replays it; a generic interceptor cannot create a
  `Stream<T>` of the right type without reflection. Return a
  `Future<List<T>>`.
- The `Cache` API is a subset of Spring's: `name`, `get`, `put`,
  `putIfAbsent`, `evict`, `evictIfPresent`, `clear`, `invalidate`, and
  `retrieve` on an `AsyncCache` (a cache whose store answers later, as the
  caches on disk). There is no `get(key, Class)`, `get(key, Callable)`
  (value loader) or `getNativeCache`.
- `invalidate()` returns `true` for a cache that had nothing left to
  remove in two cases: `CacheDefaults` always returns `true`, and
  `InMemoryCache` counts entries that have expired but were neither read
  nor swept out yet.
- `CachingConfigurer` methods are called once; they must not be `@Bean`
  methods (no `@Configuration` proxies in Dart). `CacheErrorHandler`
  methods receive the stack trace next to the error.
- Annotations are checked when the bean is created, for every member;
  the `sync` rules too (Spring checks those at the first call).
