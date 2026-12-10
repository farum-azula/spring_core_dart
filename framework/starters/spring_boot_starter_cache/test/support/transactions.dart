// The transactions of the tests: a TransactionLifecycleRegistry over a
// zone value, whose listeners hear of the savepoints and of the end the
// way the data starter's do (the transaction is still the current one
// while they run).
import 'dart:async';

import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

/// Runs code in transactions and tells their listeners how they go.
final class Transactions implements TransactionLifecycleRegistry {
  final _zoneKey = Object();

  /// How many transactions have begun.
  int begun = 0;

  @override
  Object? get transactionKey => Zone.current[_zoneKey];

  @override
  void registerListener(TransactionLifecycleListener listener) {
    final transaction = Zone.current[_zoneKey];
    if (transaction is! Transaction) {
      throw StateError('No transaction to register a listener with');
    }
    transaction.listeners.add(listener);
  }

  /// Runs [body] in a new transaction, which commits when [body] completes
  /// and rolls back when it fails or [commit] is `false`.
  Future<T> run<T>(
    FutureOr<T> Function(Transaction transaction) body, {
    bool commit = true,
  }) {
    final transaction = Transaction._();
    begun++;
    return runZoned(() async {
      final T result;
      try {
        result = await body(transaction);
      } on Object {
        transaction.end(committed: false);
        rethrow;
      }
      transaction.end(committed: commit);
      return result;
    }, zoneValues: {_zoneKey: transaction});
  }

  /// Runs [body] outside every transaction.
  R outside<R>(R Function() body) =>
      runZoned(body, zoneValues: {_zoneKey: null});
}

/// One transaction of [Transactions].
final class Transaction {
  Transaction._();

  /// What hears how it goes, in the order of registration.
  final listeners = <TransactionLifecycleListener>[];

  /// Makes [savepoint] (a nested block starts).
  void savepoint(Object savepoint) {
    for (final listener in [...listeners]) {
      listener.savepoint(savepoint);
    }
  }

  /// Goes back to [savepoint] and goes on.
  void rollbackTo(Object savepoint) {
    for (final listener in [...listeners]) {
      listener.savepointRollback(savepoint);
    }
  }

  /// Ends the transaction: a commit, or a rollback.
  void end({required bool committed}) {
    for (final listener in [...listeners]) {
      if (committed) {
        listener.afterCommit();
      } else {
        listener.afterRollbackOrUnknown();
      }
    }
  }
}
