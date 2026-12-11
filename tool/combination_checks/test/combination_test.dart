// The combination matrix (combinations.dart) in the application started by
// springBootTest. combination_spring_boot_test.dart runs the same
// scenarios as @SpringBootTest classes.
import 'dart:io';

import 'package:combination_checks/main.dart';
import 'package:combination_checks/spring_gen/main.spring.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'combinations.dart';

void main() {
  final directory = Directory.systemTemp.createTempSync('combinations');
  final app = springBootTest(
    springApplication,
    properties: {
      'spring.datasource.url':
          'jdbc:sqlite:file:${directory.path}/programmatic.db',
    },
  );
  late Combinations matrix;

  setUp(() async {
    matrix = Combinations(
      journal: app.getBean<Journal>(),
      store: app.getBean<Store>(),
      vault: app.getBean<Vault>(),
      prices: app.getBean<Prices>(),
      shelf: app.getBean<Shelf>(),
      steps: app.getBean<ShelfSteps>(),
      restocker: app.getBean<Restocker>(),
      notes: app.getBean<NoteRepository>(),
      caches: app.getBean<CacheManager>(),
      transactions: app.getBean<TransactionTemplate>(),
    );
    await matrix.reset();
  });

  group('security outermost:', () {
    test('a denied call touches no cache, no transaction, no retry', () {
      return matrix.aDeniedCallTouchesNothing();
    });
    test('a denied synchronous call touches nothing', () {
      return matrix.aDeniedSynchronousCallTouchesNothing();
    });
    test('@PostAuthorize denies a cached hit', () {
      return matrix.postAuthorizeDeniesACachedHit();
    });
    test('@PostAuthorize denies a synchronous cached hit', () {
      return matrix.postAuthorizeDeniesASynchronousCachedHit();
    });
    test('@PostFilter filters each hit for its user', () {
      return matrix.postFilterFiltersEachHitForItsUser();
    });
    test('@PreFilter gives each attempt the filtered list', () {
      return matrix.preFilterGivesEachAttemptTheFilteredList();
    });
    test('the user is in the cache key', () {
      return matrix.theUserIsInTheCacheKey();
    });
  });

  group('retry around cache and transaction:', () {
    test('each attempt gets a fresh transaction; a hit is not retried', () {
      return matrix.eachAttemptGetsAFreshTransaction();
    });
    test('a synchronous retry caches the attempt that succeeds', () {
      return matrix.aSynchronousRetryCachesTheAttemptThatSucceeds();
    });
    test('a failed @CachePut evicts once per attempt', () {
      return matrix.aFailedPutEvictsOncePerAttempt();
    });
    test('@CacheEvict evicts once per attempt', () {
      return matrix.anEvictionIsMadeOncePerAttempt();
    });
    test('a retried error of noRollbackFor commits each attempt', () {
      return matrix.aRetriedErrorOfNoRollbackForCommitsEachAttempt();
    });
    test('a joined call is not retried', () {
      return matrix.aJoinedCallIsNotRetried();
    });
    test('a joined call of noRollbackFor is not retried', () {
      return matrix.aJoinedCallOfNoRollbackForIsNotRetried();
    });
  });

  group('cache outside the transaction:', () {
    test('a hit opens no transaction', () {
      return matrix.aHitOpensNoTransaction();
    });
    test('a rollback evicts the key', () {
      return matrix.aRollbackEvictsTheKey();
    });
    test('an outer rollback evicts what the call put', () {
      return matrix.anOuterRollbackEvictsWhatTheCallPut();
    });
    test('an outer commit makes the held writes', () {
      return matrix.anOuterCommitMakesTheHeldWrites();
    });
    test('a requiresNew miss waits for the outer transaction', () {
      return matrix.aRequiresNewMissWaitsForTheOuterTransaction();
    });
    test('noRollbackFor commits and evicts; rollbackFor rolls back', () {
      return matrix.noRollbackForCommitsAndEvicts();
    });
    test('noRollbackFor in an outer transaction', () {
      return matrix.noRollbackForInAnOuterTransaction();
    });
    test('a savepoint rollback evicts what the block put', () {
      return matrix.aSavepointRollbackEvictsWhatTheBlockPut();
    });
    test('an error after the commit evicts', () {
      return matrix.anErrorAfterTheCommitEvicts();
    });
  });

  group('@Async listeners:', () {
    test("an @Async listener runs outside the publisher's transaction", () {
      return matrix.anAsyncListenerRunsOutsideThePublishersTransaction();
    });
    test("an @Async listener runs after the publisher's commit", () {
      return matrix.anAsyncListenerRunsAfterThePublishersCommit();
    });
  });
}
