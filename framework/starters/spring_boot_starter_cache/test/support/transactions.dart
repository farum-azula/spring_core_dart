// The transactions of the tests: a TransactionLifecycleRegistry over a
// zone value, whose listeners hear of the savepoints and of the end the
// way the data starter's do: once the end is decided the registry reports
// no transaction (the code still runs in it), and every listener is told
// even when one before it throws.
import 'dart:async';

import 'package:spring_boot_starter_cache/spring_boot_starter_cache.dart';

/// Runs code in transactions and tells their listeners how they go.
final class Transactions implements TransactionLifecycleRegistry {
  final _zoneKey = Object();

  /// How many transactions have begun.
  int begun = 0;

  /// How many have committed, as their listeners were told.
  int committed = 0;

  @override
  Object? get transactionKey => switch (Zone.current[_zoneKey]) {
    final Transaction transaction when !transaction.ended => transaction,
    _ => null,
  };

  @override
  void registerListener(TransactionLifecycleListener listener) {
    final transaction = transactionKey;
    if (transaction is! Transaction) {
      throw StateError('No transaction to register a listener with');
    }
    transaction.listeners.add(listener);
  }

  /// Runs [body] in a new transaction, which commits when [body] completes
  /// and rolls back when it fails or [commit] is `false`.
  ///
  /// With [commitFailure], the commit throws it once the store has
  /// committed, as a commit whose answer was lost does: the outcome is
  /// unknown to the code that committed, so the listeners hear of a
  /// rollback or an unknown outcome, as the data starter's do.
  Future<T> run<T>(
    FutureOr<T> Function(Transaction transaction) body, {
    bool commit = true,
    Object? commitFailure,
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
      if (commitFailure != null) {
        transaction.end(committed: false);
        Error.throwWithStackTrace(commitFailure, StackTrace.current);
      }
      if (commit) {
        committed++;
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

  /// Whether its end is decided: its listeners are being told of it, or
  /// were.
  bool ended = false;

  /// Makes [savepoint] (a nested block starts).
  void savepoint(Object savepoint) =>
      _tellAll((listener) => listener.savepoint(savepoint));

  /// Goes back to [savepoint] and goes on.
  void rollbackTo(Object savepoint) =>
      _tellAll((listener) => listener.savepointRollback(savepoint));

  /// Ends the transaction: a commit, or a rollback.
  void end({required bool committed}) {
    ended = true;
    _tellAll(
      (listener) => committed
          ? listener.afterCommit()
          : listener.afterRollbackOrUnknown(),
    );
  }

  // Every listener is told, even when one before it throws; the first
  // error is thrown once all were told.
  void _tellAll(void Function(TransactionLifecycleListener listener) tell) {
    (Object, StackTrace)? first;
    for (final listener in [...listeners]) {
      try {
        tell(listener);
      } on Object catch (error, stackTrace) {
        first ??= (error, stackTrace);
      }
    }
    if (first case (final error, final stackTrace)) {
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
