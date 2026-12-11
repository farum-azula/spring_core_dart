// The combination matrix (combinations.dart) as @SpringBootTest classes,
// one per part of the matrix. combination_test.dart runs the same
// scenarios in an application started by springBootTest. The generator
// writes spring_gen/combination_spring_boot.test.spring.dart.
import 'dart:io';

import 'package:combination_checks/main.dart';
import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show
        Autowired,
        BeforeEach,
        DynamicPropertyRegistry,
        DynamicPropertySource,
        SpringBootTest,
        Test;

import 'combinations.dart';
import 'spring_gen/combination_spring_boot.test.spring.dart';

/// A database of its own for each class.
void database(DynamicPropertyRegistry registry, String name) {
  final directory = Directory.systemTemp.createTempSync('combinations');
  registry.add(
    'spring.datasource.url',
    () => 'jdbc:sqlite:file:${directory.path}/$name.db',
  );
}

/// The beans of the scenarios, injected into each test class, and the
/// matrix made of them before each test.
abstract class Beans {
  @Autowired()
  late Journal journal;
  @Autowired()
  late Store store;
  @Autowired()
  late Vault vault;
  @Autowired()
  late Prices prices;
  @Autowired()
  late Shelf shelf;
  @Autowired()
  late ShelfSteps steps;
  @Autowired()
  late Restocker restocker;
  @Autowired()
  late NoteRepository notes;
  @Autowired()
  late CacheManager caches;
  @Autowired()
  late TransactionTemplate transactions;

  late Combinations matrix;

  @BeforeEach()
  Future<void> startAfresh() async {
    matrix = Combinations(
      journal: journal,
      store: store,
      vault: vault,
      prices: prices,
      shelf: shelf,
      steps: steps,
      restocker: restocker,
      notes: notes,
      caches: caches,
      transactions: transactions,
    );
    await matrix.reset();
  }
}

@SpringBootTest(application: 'lib/main.dart')
class SecurityOutermostSpringBootTest extends Beans {
  @DynamicPropertySource()
  static void properties(DynamicPropertyRegistry registry) =>
      database(registry, 'security');

  @Test()
  Future<void> aDeniedCallTouchesNothing() =>
      matrix.aDeniedCallTouchesNothing();

  @Test()
  Future<void> aDeniedSynchronousCallTouchesNothing() =>
      matrix.aDeniedSynchronousCallTouchesNothing();

  @Test()
  Future<void> postAuthorizeDeniesACachedHit() =>
      matrix.postAuthorizeDeniesACachedHit();

  @Test()
  Future<void> postAuthorizeDeniesASynchronousCachedHit() =>
      matrix.postAuthorizeDeniesASynchronousCachedHit();

  @Test()
  Future<void> postFilterFiltersEachHitForItsUser() =>
      matrix.postFilterFiltersEachHitForItsUser();

  @Test()
  Future<void> preFilterGivesEachAttemptTheFilteredList() =>
      matrix.preFilterGivesEachAttemptTheFilteredList();

  @Test()
  Future<void> theUserIsInTheCacheKey() => matrix.theUserIsInTheCacheKey();
}

@SpringBootTest(application: 'lib/main.dart')
class RetryAroundCacheAndTransactionSpringBootTest extends Beans {
  @DynamicPropertySource()
  static void properties(DynamicPropertyRegistry registry) =>
      database(registry, 'retry');

  @Test()
  Future<void> eachAttemptGetsAFreshTransaction() =>
      matrix.eachAttemptGetsAFreshTransaction();

  @Test()
  Future<void> aSynchronousRetryCachesTheAttemptThatSucceeds() =>
      matrix.aSynchronousRetryCachesTheAttemptThatSucceeds();

  @Test()
  Future<void> aFailedPutEvictsOncePerAttempt() =>
      matrix.aFailedPutEvictsOncePerAttempt();

  @Test()
  Future<void> anEvictionIsMadeOncePerAttempt() =>
      matrix.anEvictionIsMadeOncePerAttempt();

  @Test()
  Future<void> aRetriedErrorOfNoRollbackForCommitsEachAttempt() =>
      matrix.aRetriedErrorOfNoRollbackForCommitsEachAttempt();

  @Test()
  Future<void> aJoinedCallIsNotRetried() => matrix.aJoinedCallIsNotRetried();

  @Test()
  Future<void> aJoinedCallOfNoRollbackForIsNotRetried() =>
      matrix.aJoinedCallOfNoRollbackForIsNotRetried();
}

@SpringBootTest(application: 'lib/main.dart')
class CacheOutsideTheTransactionSpringBootTest extends Beans {
  @DynamicPropertySource()
  static void properties(DynamicPropertyRegistry registry) =>
      database(registry, 'cache');

  @Test()
  Future<void> aHitOpensNoTransaction() => matrix.aHitOpensNoTransaction();

  @Test()
  Future<void> aRollbackEvictsTheKey() => matrix.aRollbackEvictsTheKey();

  @Test()
  Future<void> anOuterRollbackEvictsWhatTheCallPut() =>
      matrix.anOuterRollbackEvictsWhatTheCallPut();

  @Test()
  Future<void> anOuterCommitMakesTheHeldWrites() =>
      matrix.anOuterCommitMakesTheHeldWrites();

  @Test()
  Future<void> aRequiresNewMissWaitsForTheOuterTransaction() =>
      matrix.aRequiresNewMissWaitsForTheOuterTransaction();

  @Test()
  Future<void> noRollbackForCommitsAndEvicts() =>
      matrix.noRollbackForCommitsAndEvicts();

  @Test()
  Future<void> noRollbackForInAnOuterTransaction() =>
      matrix.noRollbackForInAnOuterTransaction();

  @Test()
  Future<void> aSavepointRollbackEvictsWhatTheBlockPut() =>
      matrix.aSavepointRollbackEvictsWhatTheBlockPut();

  @Test()
  Future<void> anErrorAfterTheCommitEvicts() =>
      matrix.anErrorAfterTheCommitEvicts();
}

@SpringBootTest(application: 'lib/main.dart')
class AsyncListenersSpringBootTest extends Beans {
  @DynamicPropertySource()
  static void properties(DynamicPropertyRegistry registry) =>
      database(registry, 'async');

  @Test()
  Future<void> anAsyncListenerRunsOutsideThePublishersTransaction() =>
      matrix.anAsyncListenerRunsOutsideThePublishersTransaction();

  @Test()
  Future<void> anAsyncListenerRunsAfterThePublishersCommit() =>
      matrix.anAsyncListenerRunsAfterThePublishersCommit();
}

void main() => runSpringTests();
