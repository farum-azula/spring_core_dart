import 'package:spring_boot_dart/spring_boot_dart.dart'
    show Ordered, TransactionLifecycleListener, TransactionLifecycleRegistry;
import 'package:spring_boot_starter_data/src/transaction/transaction_synchronization_manager.dart';

/// The data starter's [TransactionLifecycleRegistry]: the current
/// transaction of [TransactionSynchronizationManager], whose listeners are
/// registered as synchronizations of it.
///
/// From the moment a transaction's outcome is decided (the store has
/// committed or rolled back, [TransactionInfo.outcome]) the registry
/// reports no transaction: the `afterCommit` and `afterCompletion`
/// callbacks still run in it, and what they write through the cache or a
/// signal is made at once instead of being held for a commit that has
/// already happened. The data access of those callbacks still takes part
/// in the transaction, as in Spring.
///
/// Spring (Java): `TransactionSynchronizationManager.registerSynchronization`.
final class DataTransactionLifecycleRegistry
    implements TransactionLifecycleRegistry {
  /// The registry.
  const DataTransactionLifecycleRegistry();

  /// Where the listeners stand among the synchronizations of their
  /// transaction ([TransactionSynchronization.order]): before those of the
  /// default order, so what they hold until the commit (the cache's
  /// writes, the signals' values) is made before an application's
  /// `afterCommit` runs, and a write from that `afterCommit` is not
  /// overwritten by an older one held for the commit.
  static const int listenerOrder = Ordered.lowestPrecedence - 1000;

  /// The current transaction, compared by identity; `null` outside one and
  /// once its outcome is decided.
  @override
  Object? get transactionKey {
    final transaction = TransactionSynchronizationManager.currentTransaction;
    return transaction == null || transaction.outcome != null
        ? null
        : transaction;
  }

  /// Registers [listener] as a synchronization of the current transaction,
  /// at [listenerOrder]. Throws an `IllegalTransactionStateException` when
  /// [transactionKey] is `null`: outside a transaction, and once its
  /// outcome is decided.
  @override
  void registerListener(TransactionLifecycleListener listener) =>
      TransactionSynchronizationManager.registerSynchronization(
        _ListenerSynchronization(listener),
      );
}

final class _ListenerSynchronization extends TransactionSynchronization {
  _ListenerSynchronization(this.listener);

  final TransactionLifecycleListener listener;

  @override
  int get order => DataTransactionLifecycleRegistry.listenerOrder;

  @override
  void savepoint(Object savepoint) => listener.savepoint(savepoint);

  @override
  void savepointRollback(Object savepoint) =>
      listener.savepointRollback(savepoint);

  @override
  void afterCommit() => listener.afterCommit();

  @override
  void afterCompletion(TransactionCompletion status) {
    if (status != TransactionCompletion.committed) {
      listener.afterRollbackOrUnknown();
    }
  }
}
