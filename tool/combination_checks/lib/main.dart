// The application of the combination tests (test/): beans whose methods
// carry several of the framework's advice at once (method security, the
// cache, @Transactional, @Retryable) and an @Async listener, on SQLite.
// What the advice and the store do is written to the [Journal] in order:
// the transaction manager writes its begins, commits and rollbacks, a
// CachePostProcessor writes what reaches the caches, and the methods write
// when their body runs.
import 'dart:async';

import 'package:combination_checks/spring_gen/main.spring.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_security_core/spring_security_core.dart';

/// What happened, in order.
@Component()
class Journal {
  final List<String> lines = [];

  /// The bodies to fail: each attempt of a method takes the next one and
  /// throws it; with none left, the body returns.
  final List<Exception> failures = [];

  /// Throws in the afterCommit of the next transaction a body runs in.
  Exception? afterCommitFailure;

  /// How many transactions have begun since the last [reset].
  int begun = 0;

  void add(String line) => lines.add(line);

  /// The lines that start with one of [prefixes].
  List<String> of(List<String> prefixes) => [
    for (final line in lines)
      if (prefixes.any(line.startsWith)) line,
  ];

  void reset() {
    lines.clear();
    failures.clear();
    afterCommitFailure = null;
    begun = 0;
  }
}

/// An error that `noRollbackFor` lets commit.
class Declined implements Exception {
  const Declined([this.message = 'declined']);
  final String message;
  @override
  String toString() => 'Declined: $message';
}

/// A [Declined] that `rollbackFor` rolls back all the same.
class Refused extends Declined {
  const Refused() : super('refused');
}

/// A failure the retries try again.
class Busy implements Exception {
  const Busy();
  @override
  String toString() => 'Busy';
}

/// The transactions of the store, numbered from 1 (since the journal was
/// reset) in the order they begin, written to the journal: `begin #1`,
/// `commit #1`, `rollback #1`, `savepoint #1`, `back to savepoint #1`.
class RecordedTransactionManager extends DataSourceTransactionManager {
  RecordedTransactionManager(super.dataSource, this.journal);

  final Journal journal;
  final _numbers = Expando<int>('transaction numbers');

  /// The number of the transaction the current code runs in, or null.
  int? get current {
    final holder = TransactionSynchronizationManager.getResource(dataSource);
    return holder == null ? null : _numbers[holder];
  }

  int _numberOf(Object transaction) =>
      _numbers[(transaction as DataSourceTransactionObject).holder!]!;

  @override
  Future<void> doBegin(
    Object transaction,
    TransactionDefinition definition,
  ) async {
    await super.doBegin(transaction, definition);
    final number = ++journal.begun;
    _numbers[(transaction as DataSourceTransactionObject).holder!] = number;
    journal.add('begin #$number');
  }

  @override
  Future<void> doCommit(Object transaction) async {
    await super.doCommit(transaction);
    journal.add('commit #${_numberOf(transaction)}');
  }

  @override
  Future<void> doRollback(Object transaction) async {
    await super.doRollback(transaction);
    journal.add('rollback #${_numberOf(transaction)}');
  }

  @override
  Future<Object> createSavepoint(Object transaction) async {
    final savepoint = await super.createSavepoint(transaction);
    journal.add('savepoint #${_numberOf(transaction)}');
    return savepoint;
  }

  @override
  Future<void> rollbackToSavepoint(Object transaction, Object savepoint) async {
    await super.rollbackToSavepoint(transaction, savepoint);
    journal.add('back to savepoint #${_numberOf(transaction)}');
  }
}

@Configuration()
class Transactions {
  @Bean()
  RecordedTransactionManager transactionManager(
    DataSource dataSource,
    Journal journal,
  ) => RecordedTransactionManager(dataSource, journal);
}

/// Puts every cache the annotations use behind a [RecordedCache], inside
/// the transaction-aware decorator: the journal shows the writes when they
/// reach the cache.
@Component()
class CacheRecorder implements CachePostProcessor, Ordered {
  CacheRecorder(this.journal);

  final Journal journal;

  @override
  int get order => 0;

  @override
  Cache postProcessCache(Cache cache, CacheErrorHandler errorHandler) =>
      RecordedCache(cache, journal);
}

/// Writes the reads and the writes of [target] to the journal:
/// `get titles 1: hit`, `put titles 1 = A`, `evict titles 1`,
/// `clear titles`.
final class RecordedCache implements Cache {
  RecordedCache(this.target, this.journal);

  final Cache target;
  final Journal journal;

  @override
  String get name => target.name;

  @override
  ValueWrapper? get(Object? key) {
    final found = target.get(key);
    journal.add('get $name $key: ${found == null ? 'miss' : 'hit'}');
    return found;
  }

  @override
  void put(Object? key, Object? value) {
    journal.add('put $name $key = $value');
    target.put(key, value);
  }

  @override
  ValueWrapper? putIfAbsent(Object? key, Object? value) =>
      target.putIfAbsent(key, value);

  @override
  void evict(Object? key) {
    journal.add('evict $name $key');
    target.evict(key);
  }

  @override
  bool evictIfPresent(Object? key) => target.evictIfPresent(key);

  @override
  void clear() {
    journal.add('clear $name');
    target.clear();
  }

  @override
  bool invalidate() => target.invalidate();
}

/// Throws [failure] once its transaction has committed.
final class FailingAfterCommit extends TransactionSynchronization {
  FailingAfterCommit(this.failure);

  final Exception failure;

  @override
  void afterCommit() => throw failure;
}

@Table('notes')
class Note {
  Note({required this.owner, required this.text, this.id});

  @Id()
  int? id;
  String owner;
  String text;

  @override
  String toString() => '$owner:$text';
}

abstract interface class NoteRepository
    implements ListCrudRepository<Note, int> {
  /// One entry for each user: the query and the key read the user.
  @Cacheable('mine', key: 'authentication?.name')
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> findMine();
}

/// The schema, and a fresh start for each test.
@Component()
class Store {
  Store(this.jdbc, this.caches, this.journal);

  final JdbcTemplate jdbc;
  final CacheManager caches;
  final Journal journal;

  Future<void> reset() async {
    await jdbc.update('delete from notes');
    for (final name in caches.cacheNames) {
      caches.getCache(name)?.clear();
    }
    journal.reset();
  }

  /// The texts of the rows, in the order they were written.
  Future<List<String>> texts() =>
      jdbc.queryForList<String>('select text from notes order by id');
}

/// The body every method runs: it writes [text] in the transaction it
/// runs in (if any), registers the afterCommit failure the journal holds,
/// then throws the next failure the journal holds.
Future<void> body(
  Journal journal,
  RecordedTransactionManager transactions,
  JdbcTemplate jdbc,
  String text,
) async {
  final number = transactions.current;
  journal.add('body $text${number == null ? '' : ' in #$number'}');
  if (number != null) {
    await jdbc.update('insert into notes(owner, text) values (?, ?)', [
      'store',
      text,
    ]);
    if (journal.afterCommitFailure case final failure?) {
      journal.afterCommitFailure = null;
      TransactionSynchronizationManager.registerSynchronization(
        FailingAfterCommit(failure),
      );
    }
  }
  if (journal.failures.isNotEmpty) {
    throw journal.failures.removeAt(0);
  }
}

/// Method security outside the rest.
@Service()
class Vault {
  Vault(this.journal, this.transactions, this.jdbc);

  final Journal journal;
  final RecordedTransactionManager transactions;
  final JdbcTemplate jdbc;

  @PreAuthorize("hasRole('ADMIN')")
  @Retryable(delay: Duration.zero)
  @Cacheable('secrets')
  @Transactional()
  Future<String> secret(int id) async {
    await body(journal, transactions, jdbc, 'secret $id');
    return 'secret $id';
  }

  @PreAuthorize("hasRole('ADMIN')")
  @Retryable(delay: Duration.zero)
  @Cacheable('secretsNow')
  String secretNow(int id) {
    journal.add('body secretNow $id');
    return 'secret $id';
  }

  @PostAuthorize('returnObject.owner == authentication.name')
  @Cacheable('owned')
  @Transactional()
  Future<Note> owned(int id) async {
    await body(journal, transactions, jdbc, 'owned $id');
    return Note(owner: id.isEven ? 'ada' : 'bob', text: 'note $id');
  }

  @PostAuthorize('returnObject.owner == authentication.name')
  @Cacheable('ownedNow')
  Note ownedNow(int id) {
    journal.add('body ownedNow $id');
    return Note(owner: id.isEven ? 'ada' : 'bob', text: 'note $id');
  }

  @PostFilter('filterObject.owner == authentication.name')
  @Cacheable('shared')
  @Transactional()
  Future<List<Note>> shared() async {
    await body(journal, transactions, jdbc, 'shared');
    return [
      Note(owner: 'ada', text: 'a'),
      Note(owner: 'bob', text: 'b'),
      Note(owner: 'ada', text: 'c'),
    ];
  }

  @PreFilter('filterObject.startsWith(authentication.name)')
  @Retryable(delay: Duration.zero)
  @Transactional()
  Future<List<String>> keep(List<String> labels) async {
    journal.add('labels $labels');
    labels.add('added by the attempt');
    await body(journal, transactions, jdbc, 'keep');
    return labels;
  }

  @PreAuthorize('isAuthenticated()')
  @Cacheable('labels', key: 'authentication?.name')
  @Transactional(readOnly: true)
  Future<List<String>> myLabels() {
    final user = SecurityContextHolder.getContext().authentication!.name;
    journal.add('body myLabels $user');
    return jdbc.queryForList<String>(
      'select text from notes where owner = ? order by id',
      [user],
    );
  }
}

/// Retries around the cache and the transaction.
@Service()
class Prices {
  Prices(this.journal, this.transactions, this.jdbc);

  final Journal journal;
  final RecordedTransactionManager transactions;
  final JdbcTemplate jdbc;

  int _next = 0;

  @Retryable(delay: Duration.zero, maxRetries: 2)
  @Cacheable('prices')
  @Transactional()
  Future<int> price(int id) async {
    await body(journal, transactions, jdbc, 'price $id');
    return ++_next;
  }

  @Retryable(delay: Duration.zero, maxRetries: 2)
  @CachePut('prices', key: '#id')
  @Transactional()
  Future<int> reprice(int id) async {
    await body(journal, transactions, jdbc, 'reprice $id');
    return ++_next;
  }

  @Retryable(delay: Duration.zero, maxRetries: 2)
  @CacheEvict('prices', key: '#id')
  @Transactional()
  Future<void> drop(int id) => body(journal, transactions, jdbc, 'drop $id');

  @Retryable(delay: Duration.zero, maxRetries: 2)
  @CachePut('prices', key: '#id')
  @Transactional(noRollbackFor: [Declined])
  Future<int> repriceKeeping(int id) async {
    await body(journal, transactions, jdbc, 'repriceKeeping $id');
    return ++_next;
  }

  @Retryable(delay: Duration.zero, maxRetries: 2)
  @Cacheable('pricesNow')
  int priceNow(int id) {
    journal.add('body priceNow $id');
    if (journal.failures.isNotEmpty) {
      throw journal.failures.removeAt(0);
    }
    return ++_next;
  }

  void restart() => _next = 0;
}

/// The cache outside the transaction.
@Service()
class Shelf {
  Shelf(this.journal, this.transactions, this.jdbc, this.events);

  final Journal journal;
  final RecordedTransactionManager transactions;
  final JdbcTemplate jdbc;
  final ApplicationEventPublisher events;

  @Cacheable('titles')
  @Transactional()
  Future<String> title(int id) async {
    await body(journal, transactions, jdbc, 'title $id');
    return 'title $id';
  }

  @Cacheable('titles')
  @Transactional(propagation: Propagation.requiresNew)
  Future<String> titleAlone(int id) async {
    await body(journal, transactions, jdbc, 'titleAlone $id');
    return 'title $id alone';
  }

  @CachePut('titles', key: '#id')
  @Transactional()
  Future<String> retitle(int id, String title) async {
    await body(journal, transactions, jdbc, 'retitle $id');
    return title;
  }

  @CacheEvict('titles', key: '#id')
  @Transactional()
  Future<void> forget(int id) =>
      body(journal, transactions, jdbc, 'forget $id');

  @CachePut('titles', key: '#id')
  @Transactional(noRollbackFor: [Declined], rollbackFor: [Refused])
  Future<String> retitleKeeping(int id, String title) async {
    await body(journal, transactions, jdbc, 'retitleKeeping $id');
    return title;
  }

  /// Publishes [Restocked] in its transaction and goes on in it for a
  /// while, the listener running meanwhile; then it fails when [fail] is
  /// true, which rolls its transaction back.
  @Transactional()
  Future<void> restock(int id, {required bool fail}) async {
    journal.add('publish $id in #${transactions.current}');
    events.publishEvent(Restocked(this, id));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (fail) {
      throw const Declined('after publishing');
    }
  }

  /// Publishes [Restocked] as the last thing its transaction does: the
  /// listener runs once the transaction has committed.
  @Transactional()
  Future<void> restockLast(int id) async {
    journal.add('publish $id in #${transactions.current}');
    events.publishEvent(Restocked(this, id));
  }
}

/// A nested block around a cached method of [Shelf].
@Service()
class ShelfSteps {
  ShelfSteps(this.shelf, this.journal);

  final Shelf shelf;
  final Journal journal;

  /// Retitles [id] in a savepoint, then fails when [fail] is true, which
  /// takes the transaction back to the savepoint.
  @Transactional(propagation: Propagation.nested)
  Future<void> retitleThenFail(
    int id,
    String title, {
    required bool fail,
  }) async {
    await shelf.retitle(id, title);
    if (fail) {
      throw const Declined('after the retitle');
    }
  }
}

class Restocked extends ApplicationEvent {
  Restocked(super.source, this.id);
  final int id;
}

/// Retitles the restocked entry on the TaskExecutor, away from the call
/// that published the event.
@Component()
class Restocker {
  Restocker(this.shelf, this.journal, this.transactions);

  final Shelf shelf;
  final Journal journal;
  final RecordedTransactionManager transactions;

  /// Completes when [onRestocked] has ended, with its error if it failed.
  Completer<void> done = Completer<void>();

  @EventListener()
  @Async()
  Future<void> onRestocked(Restocked event) async {
    try {
      journal.add(
        'listener ${event.id} in ${switch (transactions.current) {
          null => 'no transaction',
          final number => '#$number',
        }}',
      );
      await shelf.retitle(event.id, 'restocked');
      done.complete();
    } on Object catch (error, stackTrace) {
      journal.add('listener failed: ${error.runtimeType}');
      done.completeError(error, stackTrace);
    }
  }
}

@SpringBootApplication()
Future<void> main(List<String> args) async {
  await springApplication.runAsync(args);
}
