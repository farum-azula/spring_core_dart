// The scenarios of the combination matrix, on the beans of lib/main.dart:
// combination_test.dart runs them in an application started by
// springBootTest, combination_spring_boot_test.dart in @SpringBootTest
// classes. Each one asserts what the journal shows against the order of
// AdvisorOrder (method security, retry, cache, transaction, from the
// outside in) and the cache starter's README.
import 'dart:async';

import 'package:combination_checks/main.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_security_core/spring_security_core.dart';
import 'package:spring_security_core/testing.dart';
import 'package:test/test.dart';

Future<T> asAdmin<T>(FutureOr<T> Function() body) =>
    withMockUser(body, username: 'root', roles: ['ADMIN']);
Future<T> asAda<T>(FutureOr<T> Function() body) =>
    withMockUser(body, username: 'ada');
Future<T> asBob<T>(FutureOr<T> Function() body) =>
    withMockUser(body, username: 'bob');

final Matcher denied = throwsA(isA<AccessDeniedException>());

/// The beans the scenarios use, and the scenarios.
final class Combinations {
  Combinations({
    required this.journal,
    required this.store,
    required this.vault,
    required this.prices,
    required this.shelf,
    required this.steps,
    required this.restocker,
    required this.notes,
    required this.caches,
    required this.transactions,
  });

  final Journal journal;
  final Store store;
  final Vault vault;
  final Prices prices;
  final Shelf shelf;
  final ShelfSteps steps;
  final Restocker restocker;
  final NoteRepository notes;
  final CacheManager caches;
  final TransactionTemplate transactions;

  Future<void> reset() async {
    await store.reset();
    prices.restart();
    restocker.done = Completer<void>();
  }

  List<String> get lines => journal.lines;

  /// What the cache [name] holds for [key], read past the advice.
  Object? cached(String name, Object key) =>
      caches.getCache(name)!.get(key)?.value;

  // ------------------------------------------------- security outermost

  /// @PreAuthorize + @Retryable + @Cacheable + @Transactional: a denied
  /// call reads no cache, opens no transaction, runs no body and is not
  /// retried, also once an admin's call has cached the value.
  Future<void> aDeniedCallTouchesNothing() async {
    await expectLater(asAda(() => vault.secret(1)), denied);
    await expectLater(
      vault.secret(1),
      throwsA(isA<AuthenticationCredentialsNotFoundException>()),
    );
    expect(lines, isEmpty);

    expect(await asAdmin(() => vault.secret(1)), 'secret 1');
    expect(lines, [
      'get secrets 1: miss',
      'begin #1',
      'body secret 1 in #1',
      'commit #1',
      'put secrets 1 = secret 1',
    ]);

    journal.lines.clear();
    await expectLater(asAda(() => vault.secret(1)), denied);
    expect(lines, isEmpty);
  }

  /// The same on a synchronous method (@PreAuthorize + @Retryable +
  /// @Cacheable): the denial is thrown, nothing else runs.
  Future<void> aDeniedSynchronousCallTouchesNothing() async {
    await expectLater(asAda(() => vault.secretNow(1)), denied);
    expect(lines, isEmpty);
    expect(await asAdmin(() => vault.secretNow(1)), 'secret 1');
    expect(lines, [
      'get secretsNow 1: miss',
      'body secretNow 1',
      'put secretsNow 1 = secret 1',
    ]);
    journal.lines.clear();
    await expectLater(asAda(() => vault.secretNow(1)), denied);
    expect(lines, isEmpty);
  }

  /// @PostAuthorize + @Cacheable + @Transactional: the owner's call caches
  /// the note; another user's call is a hit (no transaction, no body) that
  /// @PostAuthorize then denies; the owner still gets it.
  Future<void> postAuthorizeDeniesACachedHit() async {
    expect((await asAda(() => vault.owned(2))).owner, 'ada');
    expect(lines, [
      'get owned 2: miss',
      'begin #1',
      'body owned 2 in #1',
      'commit #1',
      'put owned 2 = ada:note 2',
    ]);
    journal.lines.clear();
    await expectLater(asBob(() => vault.owned(2)), denied);
    expect(lines, ['get owned 2: hit']);
    journal.lines.clear();
    expect((await asAda(() => vault.owned(2))).owner, 'ada');
    expect(lines, ['get owned 2: hit']);
  }

  /// The same on a synchronous method.
  Future<void> postAuthorizeDeniesASynchronousCachedHit() async {
    expect((await asAda(() => vault.ownedNow(2))).owner, 'ada');
    journal.lines.clear();
    await expectLater(asBob(() => vault.ownedNow(2)), denied);
    expect(lines, ['get ownedNow 2: hit']);
  }

  /// @PostFilter + @Cacheable + @Transactional: the cache keeps the whole
  /// list, each user gets their own part of it from the one entry.
  Future<void> postFilterFiltersEachHitForItsUser() async {
    expect('${await asAda(vault.shared)}', '[ada:a, ada:c]');
    journal.lines.clear();
    expect('${await asBob(vault.shared)}', '[bob:b]');
    expect('${await asAda(vault.shared)}', '[ada:a, ada:c]');
    expect('${await asAdmin(vault.shared)}', '[]');
    expect(journal.of(['begin', 'body']), isEmpty);
  }

  /// @PreFilter + @Retryable + @Transactional: each attempt gets the
  /// filtered list as it was filtered, not as a failed attempt left it,
  /// in a transaction of its own.
  Future<void> preFilterGivesEachAttemptTheFilteredList() async {
    journal.failures.add(const Busy());
    final kept = await asAda(() => vault.keep(['ada 1', 'bob 1', 'ada 2']));
    expect(kept, ['ada 1', 'ada 2', 'added by the attempt']);
    expect(journal.of(['labels', 'begin', 'commit', 'rollback']), [
      'begin #1',
      'labels [ada 1, ada 2]',
      'rollback #1',
      'begin #2',
      'labels [ada 1, ada 2]',
      'commit #2',
    ]);
    expect(await store.texts(), ['keep']);
  }

  /// A cached repository query that reads the user, keyed by the user
  /// (the build refuses the same query keyed by its arguments alone), and
  /// a cached @PreAuthorize method keyed the same way: each user has an
  /// entry of their own.
  Future<void> theUserIsInTheCacheKey() async {
    await notes.saveAll([
      Note(owner: 'ada', text: 'ada 1'),
      Note(owner: 'bob', text: 'bob 1'),
      Note(owner: 'ada', text: 'ada 2'),
    ]);
    journal.lines.clear();
    expect('${await asAda(notes.findMine)}', '[ada:ada 1, ada:ada 2]');
    expect('${await asBob(notes.findMine)}', '[bob:bob 1]');
    expect('${await asAda(notes.findMine)}', '[ada:ada 1, ada:ada 2]');
    expect(journal.of(['get mine']), [
      'get mine ada: miss',
      'get mine bob: miss',
      'get mine ada: hit',
    ]);

    journal.lines.clear();
    expect(await asAda(vault.myLabels), ['ada 1', 'ada 2']);
    expect(await asBob(vault.myLabels), ['bob 1']);
    expect(await asAda(vault.myLabels), ['ada 1', 'ada 2']);
    expect(journal.of(['get labels', 'body']), [
      'get labels ada: miss',
      'body myLabels ada',
      'get labels bob: miss',
      'body myLabels bob',
      'get labels ada: hit',
    ]);
    journal.lines.clear();
    await expectLater(
      vault.myLabels(),
      throwsA(isA<AuthenticationCredentialsNotFoundException>()),
    );
    expect(lines, isEmpty);
  }

  // ------------------------------------- retry around cache and transaction

  /// @Retryable + @Cacheable + @Transactional: each attempt misses and runs
  /// in a new transaction, the failed one rolled back; the value of the
  /// attempt that succeeds is stored after its commit; a later call is a
  /// hit, which is not retried and opens no transaction.
  Future<void> eachAttemptGetsAFreshTransaction() async {
    journal.failures.add(const Busy());
    expect(await prices.price(1), 1);
    expect(lines, [
      'get prices 1: miss',
      'begin #1',
      'body price 1 in #1',
      'rollback #1',
      'get prices 1: miss',
      'begin #2',
      'body price 1 in #2',
      'commit #2',
      'put prices 1 = 1',
    ]);
    expect(await store.texts(), ['price 1']);

    journal
      ..lines.clear()
      ..failures.add(const Busy());
    expect(await prices.price(1), 1);
    expect(lines, ['get prices 1: hit']);
  }

  /// @Retryable + @Cacheable on a synchronous method: retried at once, the
  /// failed attempt stores nothing.
  Future<void> aSynchronousRetryCachesTheAttemptThatSucceeds() async {
    journal.failures.add(const Busy());
    expect(prices.priceNow(1), 1);
    expect(lines, [
      'get pricesNow 1: miss',
      'body priceNow 1',
      'get pricesNow 1: miss',
      'body priceNow 1',
      'put pricesNow 1 = 1',
    ]);
  }

  /// @Retryable + @CachePut + @Transactional: the key is evicted after each
  /// failed attempt (the cache is inside the retries), and the value of the
  /// attempt that succeeds is put after its commit.
  Future<void> aFailedPutEvictsOncePerAttempt() async {
    expect(await prices.price(1), 1);
    journal
      ..lines.clear()
      ..failures.addAll([const Busy(), const Busy()]);
    expect(await prices.reprice(1), 2);
    expect(journal.of(['begin', 'commit', 'rollback', 'put', 'evict']), [
      'begin #2',
      'rollback #2',
      'evict prices 1',
      'begin #3',
      'rollback #3',
      'evict prices 1',
      'begin #4',
      'commit #4',
      'put prices 1 = 2',
    ]);
    expect(cached('prices', 1), 2);

    journal
      ..lines.clear()
      ..failures.addAll([const Busy(), const Busy(), const Busy()]);
    await expectLater(prices.reprice(1), throwsA(isA<Busy>()));
    expect(journal.of(['evict', 'put']), [
      'evict prices 1',
      'evict prices 1',
      'evict prices 1',
    ]);
    expect(cached('prices', 1), isNull);
  }

  /// @Retryable + @CacheEvict + @Transactional: one eviction per attempt,
  /// failed or not.
  Future<void> anEvictionIsMadeOncePerAttempt() async {
    journal.failures.add(const Busy());
    await prices.drop(1);
    expect(journal.of(['begin', 'commit', 'rollback', 'evict']), [
      'begin #1',
      'rollback #1',
      'evict prices 1',
      'begin #2',
      'commit #2',
      'evict prices 1',
    ]);
  }

  /// @Retryable + @CachePut + @Transactional(noRollbackFor): the failed
  /// attempt commits what it wrote and has its key evicted; the retry
  /// writes again in a transaction of its own, as in Spring.
  Future<void> aRetriedErrorOfNoRollbackForCommitsEachAttempt() async {
    journal.failures.add(const Declined());
    expect(await prices.repriceKeeping(1), 1);
    expect(journal.of(['begin', 'commit', 'rollback', 'put', 'evict']), [
      'begin #1',
      'commit #1',
      'evict prices 1',
      'begin #2',
      'commit #2',
      'put prices 1 = 1',
    ]);
    expect(await store.texts(), ['repriceKeeping 1', 'repriceKeeping 1']);
  }

  /// @Retryable inside a transaction it did not open is not retried; the
  /// eviction of its failed @CachePut waits for the outer transaction,
  /// which rolls back.
  Future<void> aJoinedCallIsNotRetried() async {
    journal.failures.addAll([const Busy(), const Busy()]);
    await expectLater(
      transactions.execute((_) => prices.reprice(1)),
      throwsA(isA<Busy>()),
    );
    expect(journal.of(['begin', 'body', 'commit', 'rollback', 'evict']), [
      'begin #1',
      'body reprice 1 in #1',
      'rollback #1',
      'evict prices 1',
    ]);
    expect(journal.failures, hasLength(1));
  }

  /// The same with an error of noRollbackFor: the rule does not look at what
  /// the failed attempt did to the transaction, so it is not retried either
  /// (Spring would retry it).
  Future<void> aJoinedCallOfNoRollbackForIsNotRetried() async {
    journal.failures.addAll([const Declined(), const Declined()]);
    await expectLater(
      transactions.execute((_) => prices.repriceKeeping(1)),
      throwsA(isA<Declined>()),
    );
    expect(journal.failures, hasLength(1));
    expect(journal.of(['begin', 'commit', 'rollback']), [
      'begin #1',
      'rollback #1',
    ]);
  }

  // ------------------------------------------ cache outside the transaction

  /// @Cacheable + @Transactional: a miss is stored after its commit, a hit
  /// opens no transaction.
  Future<void> aHitOpensNoTransaction() async {
    expect(await shelf.title(1), 'title 1');
    expect(lines, [
      'get titles 1: miss',
      'begin #1',
      'body title 1 in #1',
      'commit #1',
      'put titles 1 = title 1',
    ]);
    journal.lines.clear();
    expect(await shelf.title(1), 'title 1');
    expect(lines, ['get titles 1: hit']);
  }

  /// @CachePut + @Transactional that fails in its own transaction: rolled
  /// back, its key evicted, nothing put.
  Future<void> aRollbackEvictsTheKey() async {
    await shelf.title(1);
    journal
      ..lines.clear()
      ..failures.add(const Busy());
    await expectLater(shelf.retitle(1, 'B'), throwsA(isA<Busy>()));
    expect(journal.of(['commit', 'rollback', 'put', 'evict']), [
      'rollback #2',
      'evict titles 1',
    ]);
    expect(cached('titles', 1), isNull);
    expect(await store.texts(), ['title 1']);
  }

  /// A @CachePut joined to an outer transaction that rolls back: its put
  /// is held, then made an eviction at the rollback.
  Future<void> anOuterRollbackEvictsWhatTheCallPut() async {
    await shelf.title(1);
    journal.lines.clear();
    await expectLater(
      transactions.execute((_) async {
        await shelf.retitle(1, 'B');
        expect(journal.of(['put', 'evict']), isEmpty);
        throw const Declined('outer');
      }),
      throwsA(isA<Declined>()),
    );
    expect(journal.of(['commit', 'rollback', 'put', 'evict']), [
      'rollback #2',
      'evict titles 1',
    ]);
    expect(cached('titles', 1), isNull);
  }

  /// A @CachePut joined to an outer transaction that commits: the put
  /// waits for that commit; meanwhile the transaction's own read of the
  /// key misses it and runs the method in the same transaction; the writes
  /// are made in the order they were asked for.
  Future<void> anOuterCommitMakesTheHeldWrites() async {
    await transactions.execute((_) async {
      await shelf.retitle(1, 'B');
      expect(journal.of(['put', 'evict']), isEmpty);
      expect(await shelf.title(1), 'title 1');
    });
    expect(journal.of(['begin', 'body', 'commit', 'put', 'get']), [
      'begin #1',
      'body retitle 1 in #1',
      'body title 1 in #1',
      'commit #1',
      'put titles 1 = B',
      'put titles 1 = title 1',
    ]);
    expect(cached('titles', 1), 'title 1');
  }

  /// A @Cacheable with requiresNew inside an outer transaction: its own
  /// transaction commits, its value waits for the outer one, and is
  /// evicted when that rolls back.
  Future<void> aRequiresNewMissWaitsForTheOuterTransaction() async {
    await transactions.execute((_) async {
      await shelf.titleAlone(1);
      expect(journal.of(['put']), isEmpty);
    });
    expect(journal.of(['begin', 'commit', 'put']), [
      'begin #1',
      'begin #2',
      'commit #2',
      'commit #1',
      'put titles 1 = title 1 alone',
    ]);

    journal.lines.clear();
    await expectLater(
      transactions.execute((_) async {
        await shelf.titleAlone(2);
        throw const Declined('outer');
      }),
      throwsA(isA<Declined>()),
    );
    expect(journal.of(['begin', 'commit', 'rollback', 'put', 'evict']), [
      'begin #3',
      'begin #4',
      'commit #4',
      'rollback #3',
      'evict titles 2',
    ]);
  }

  /// @CachePut + @Transactional(noRollbackFor, rollbackFor): an error of
  /// noRollbackFor commits and evicts the key; its subtype listed in
  /// rollbackFor rolls back and evicts it.
  Future<void> noRollbackForCommitsAndEvicts() async {
    await shelf.title(1);
    journal
      ..lines.clear()
      ..failures.add(const Declined());
    await expectLater(shelf.retitleKeeping(1, 'B'), throwsA(isA<Declined>()));
    expect(journal.of(['commit', 'rollback', 'put', 'evict']), [
      'commit #2',
      'evict titles 1',
    ]);
    expect(await store.texts(), ['title 1', 'retitleKeeping 1']);

    await shelf.title(1);
    journal
      ..lines.clear()
      ..failures.add(const Refused());
    await expectLater(shelf.retitleKeeping(1, 'B'), throwsA(isA<Refused>()));
    expect(journal.of(['commit', 'rollback', 'put', 'evict']), [
      'rollback #4',
      'evict titles 1',
    ]);
    expect(await store.texts(), ['title 1', 'retitleKeeping 1', 'title 1']);
  }

  /// The same joined to an outer transaction that catches the error: an
  /// error of noRollbackFor leaves it to commit, the eviction waits for
  /// that commit; one of rollbackFor marks it rollback-only, and the
  /// eviction is made at its rollback.
  Future<void> noRollbackForInAnOuterTransaction() async {
    await shelf.title(1);
    journal
      ..lines.clear()
      ..failures.add(const Declined());
    await transactions.execute((_) async {
      try {
        await shelf.retitleKeeping(1, 'B');
      } on Declined {
        expect(journal.of(['evict']), isEmpty);
      }
    });
    expect(journal.of(['commit', 'rollback', 'put', 'evict']), [
      'commit #2',
      'evict titles 1',
    ]);

    await shelf.title(1);
    journal
      ..lines.clear()
      ..failures.add(const Refused());
    await expectLater(
      transactions.execute((_) async {
        try {
          await shelf.retitleKeeping(1, 'B');
        } on Refused {
          // Caught: the transaction is rollback-only all the same.
        }
      }),
      throwsA(isA<UnexpectedRollbackException>()),
    );
    expect(journal.of(['commit', 'rollback', 'put', 'evict']), [
      'rollback #4',
      'evict titles 1',
    ]);
  }

  /// A nested block (savepoint) around a @CachePut, in an outer
  /// transaction that commits: when the block goes back to its savepoint,
  /// the held put is made an eviction; when it does not, the put is made.
  Future<void> aSavepointRollbackEvictsWhatTheBlockPut() async {
    await shelf.title(1);
    journal.lines.clear();
    await transactions.execute((_) async {
      try {
        await steps.retitleThenFail(1, 'B', fail: true);
      } on Declined {
        // Back to the savepoint; the transaction goes on.
      }
    });
    expect(
      journal.of(['savepoint', 'back', 'commit', 'rollback', 'put', 'evict']),
      ['savepoint #2', 'back to savepoint #2', 'commit #2', 'evict titles 1'],
    );

    journal.lines.clear();
    await transactions.execute(
      (_) => steps.retitleThenFail(1, 'C', fail: false),
    );
    expect(journal.of(['commit', 'rollback', 'put', 'evict']), [
      'commit #3',
      'put titles 1 = C',
    ]);
  }

  /// An error after the commit (an afterCommit that throws): the data is
  /// committed and the caller gets the error, so @CachePut and @CacheEvict
  /// evict their key, and @Cacheable stores nothing.
  Future<void> anErrorAfterTheCommitEvicts() async {
    await shelf.title(1);
    journal
      ..lines.clear()
      ..afterCommitFailure = const Declined('after commit');
    await expectLater(shelf.retitle(1, 'B'), throwsA(anything));
    expect(journal.of(['commit', 'rollback', 'put', 'evict']), [
      'commit #2',
      'evict titles 1',
    ]);
    expect(cached('titles', 1), isNull);
    expect(await store.texts(), ['title 1', 'retitle 1']);

    journal
      ..lines.clear()
      ..afterCommitFailure = const Declined('after commit');
    await expectLater(shelf.title(2), throwsA(anything));
    expect(journal.of(['commit', 'put', 'evict']), ['commit #3']);
    expect(cached('titles', 2), isNull);

    journal
      ..lines.clear()
      ..afterCommitFailure = const Declined('after commit');
    await expectLater(shelf.forget(3), throwsA(anything));
    expect(journal.of(['commit', 'put', 'evict']), [
      'commit #4',
      'evict titles 3',
    ]);
  }

  // ------------------------------------------------------- @Async listeners

  /// An @Async listener of an event published inside a transaction runs
  /// on the TaskExecutor, outside the publisher's transaction, as in
  /// Spring: its cached @Transactional call opens a transaction of its
  /// own, and its put is made at that commit, whatever the publisher's
  /// transaction does after.
  Future<void> anAsyncListenerRunsOutsideThePublishersTransaction() async {
    await expectLater(
      shelf.restock(5, fail: true),
      throwsA(isA<Declined>()),
    );
    await restocker.done.future;
    expect(journal.of(['publish', 'listener', 'begin', 'commit', 'rollback']), [
      'begin #1',
      'publish 5 in #1',
      'listener 5 in no transaction',
      'begin #2',
      'commit #2',
      'rollback #1',
    ]);
    expect(cached('titles', 5), 'restocked');
    expect(await store.texts(), ['retitle 5']);
  }

  /// The same when the listener runs after the publisher's transaction
  /// has committed.
  Future<void> anAsyncListenerRunsAfterThePublishersCommit() async {
    await shelf.restockLast(6);
    await restocker.done.future;
    expect(journal.of(['listener', 'begin', 'commit', 'rollback']), [
      'begin #1',
      'commit #1',
      'listener 6 in no transaction',
      'begin #2',
      'commit #2',
    ]);
    expect(cached('titles', 6), 'restocked');
  }
}
