// The end of a transaction as the cache sees it, as a @SpringBootTest class
// of an application with cached @Transactional methods: what the
// transaction held is written at its commit, what its afterCommit writes
// is written at once (the registry reports no transaction from the commit
// on), a failing afterCommit keeps no other from its own, and a rollback
// evicts. The generator writes
// spring_gen/data_test/cached_transactions_spring_boot.test.spring.dart.
import 'dart:async';

import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../spring_gen/data_test/cached_transactions_spring_boot.test.spring.dart';
import '../transaction/support/recording_transaction_manager.dart';
import 'cache_app/cache_app.dart';

@SpringBootTest(application: 'test/data_test/cache_app/cache_app.dart')
class CachedTransactionsSpringBootTest {
  // The application is not a dependant of the starter, which is what adds
  // its auto-configuration to an application (the generator).
  @ContextInitializer()
  static void addTheStarter(ConfigurableApplicationContext context) =>
      context.register(springBootStarterDataAutoConfiguration);

  @Autowired()
  late Shelves shelves;

  @Autowired()
  late RecordingTransactionManager manager;

  @Autowired()
  late TransactionTemplate transactions;

  @Autowired()
  late TransactionLifecycleRegistry registry;

  @BeforeEach()
  void forget() => manager.events.clear();

  @Test()
  Future<void> aCachedWriteFromAfterCommitIsMadeAtOnce() async {
    await transactions.execute((_) async {
      TransactionSynchronizationManager.registerSynchronization(
        _AfterCommit(() async {
          expect(registry.transactionKey, isNull);
          await shelves.recount('1');
        }),
      );
      await shelves.count('1');
      expect(registry.transactionKey, isNotNull);
    });
    // recount took part in the transaction that had committed.
    expect(manager.calls, [
      startsWith('begin'),
      'count 1',
      startsWith('commit'),
      'recount 1',
    ]);
    // A hit, of what recount put, not of the value held for the commit.
    expect(await shelves.count('1'), 40 + shelves.calls);
    expect(manager.calls.where((call) => call == 'count 1'), hasLength(1));
  }

  @Test()
  Future<void> aFailingAfterCommitKeepsNoOtherFromItsOwn() async {
    final told = <String>[];
    await expectLater(
      transactions.execute((_) async {
        TransactionSynchronizationManager.registerSynchronization(
          _AfterCommit(() => throw StateError('the mail server is down')),
        );
        await shelves.count('2');
        TransactionSynchronizationManager.registerSynchronization(
          _AfterCommit(() => told.add('the other afterCommit')),
        );
      }),
      throwsStateError,
    );
    expect(told, ['the other afterCommit']);
    expect(await shelves.count('2'), shelves.calls + 40);
    expect(manager.calls.where((call) => call == 'count 2'), hasLength(1));
  }

  @Test()
  Future<void> aRollbackEvictsWhatTheTransactionHeld() async {
    await expectLater(
      transactions.execute<void>((_) async {
        await shelves.count('3');
        throw StateError('the order failed');
      }),
      throwsStateError,
    );
    await shelves.count('3');
    expect(manager.calls.where((call) => call == 'count 3'), hasLength(2));
  }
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

void main() => runSpringTests();
