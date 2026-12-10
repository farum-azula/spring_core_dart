// What other starters learn of the running transaction through core's
// TransactionLifecycleRegistry: which one runs, and how it ends. A
// transaction that was not committed (rolled back, or its end unknown
// because the commit failed) is told as such, under that name.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import 'support/recording_transaction_manager.dart';

final class _Listener implements TransactionLifecycleListener {
  _Listener({this.fail = false, this.log, this.name = ''});

  final bool fail;
  final List<String>? log;
  final String name;
  final events = <String>[];
  final error = StateError('listener failed');

  void _told(String event) {
    events.add(event);
    log?.add('$name $event');
    if (fail) {
      throw error;
    }
  }

  @override
  void savepoint(Object savepoint) => _told('savepoint');

  @override
  void savepointRollback(Object savepoint) => _told('savepointRollback');

  @override
  void afterCommit() => _told('afterCommit');

  @override
  void afterRollbackOrUnknown() => _told('afterRollbackOrUnknown');
}

void main() {
  const TransactionLifecycleRegistry registry =
      DataTransactionLifecycleRegistry();
  late RecordingTransactionManager manager;
  late _Listener listener;

  setUp(() {
    manager = RecordingTransactionManager();
    listener = _Listener();
  });

  test('no transaction: no key', () {
    expect(registry.transactionKey, isNull);
  });

  test('a commit is told as one', () async {
    await TransactionTemplate(manager).execute((_) async {
      expect(registry.transactionKey, isNotNull);
      registry.registerListener(listener);
    });
    expect(listener.events, ['afterCommit']);
  });

  test('a rollback is told as no commit', () async {
    await expectLater(
      TransactionTemplate(manager).execute<void>((_) async {
        registry.registerListener(listener);
        throw StateError('no');
      }),
      throwsStateError,
    );
    expect(listener.events, ['afterRollbackOrUnknown']);
  });

  test('a failed commit, whose end is unknown, is told as no commit', () async {
    manager.failCommit = 'disk full';
    await expectLater(
      TransactionTemplate(manager).execute((_) async {
        registry.registerListener(listener);
      }),
      throwsA(isA<TransactionSystemException>()),
    );
    expect(listener.events, ['afterRollbackOrUnknown']);
  });

  group('once the outcome is decided', () {
    test('no key in afterCommit and afterCompletion, while the transaction '
        'is still the current one', () async {
      final seen = <String>[];
      void probe(String phase) => seen.add(
        '$phase: key ${registry.transactionKey}, active '
        '${TransactionSynchronizationManager.isActualTransactionActive}',
      );
      await TransactionTemplate(manager).execute((_) {
        expect(registry.transactionKey, isNotNull);
        TransactionSynchronizationManager.registerSynchronization(
          _Callbacks(
            afterCommit: () => probe('afterCommit'),
            afterCompletion: (status) => probe('afterCompletion'),
          ),
        );
      });
      await expectLater(
        TransactionTemplate(manager).execute<void>((_) {
          TransactionSynchronizationManager.registerSynchronization(
            _Callbacks(afterCompletion: (status) => probe(status.name)),
          );
          throw StateError('no');
        }),
        throwsStateError,
      );
      expect(seen, [
        'afterCommit: key null, active true',
        'afterCompletion: key null, active true',
        'rolledBack: key null, active true',
      ]);
    });

    test('registering a listener fails', () async {
      Object? refused;
      await TransactionTemplate(manager).execute((_) {
        TransactionSynchronizationManager.registerSynchronization(
          _Callbacks(
            afterCommit: () {
              try {
                registry.registerListener(listener);
              } on IllegalTransactionStateException catch (error) {
                refused = error;
              }
            },
          ),
        );
      });
      expect(refused, isA<IllegalTransactionStateException>());
      expect(listener.events, isEmpty);
    });

    test('a requiresNew transaction from afterCommit has a key of its '
        'own', () async {
      final inner = _Listener();
      await TransactionTemplate(manager).execute((_) {
        TransactionSynchronizationManager.registerSynchronization(
          _Callbacks(
            afterCommitAsync: () => TransactionTemplate(
              manager,
              const TransactionDefinition(
                propagation: Propagation.requiresNew,
              ),
            ).execute((_) => registry.registerListener(inner)),
          ),
        );
      });
      expect(inner.events, ['afterCommit']);
    });
  });

  group('every listener', () {
    test('is told of a commit even when one before it throws; the first '
        'error is thrown to the code that committed', () async {
      final failing = _Listener(fail: true);
      final records = <SpringLogRecord>[];
      final stop = SpringLog.listen(records.add);
      addTearDown(stop);
      final failingToo = _Listener(fail: true);
      await expectLater(
        TransactionTemplate(manager).execute((_) {
          registry
            ..registerListener(failing)
            ..registerListener(listener)
            ..registerListener(failingToo);
        }),
        throwsA(same(failing.error)),
      );
      expect(failing.events, ['afterCommit']);
      expect(listener.events, ['afterCommit']);
      expect(failingToo.events, ['afterCommit']);
      expect(
        [
          for (final record in records)
            if (record.error != null) record.error,
        ],
        [same(failingToo.error)],
      );
    });

    test('is told of a rollback even when one before it throws', () async {
      final failing = _Listener(fail: true);
      await expectLater(
        TransactionTemplate(manager).execute<void>((_) {
          registry
            ..registerListener(failing)
            ..registerListener(listener);
          throw StateError('no');
        }),
        throwsStateError,
      );
      expect(failing.events, ['afterRollbackOrUnknown']);
      expect(listener.events, ['afterRollbackOrUnknown']);
    });

    test("hears of the commit before the application's synchronizations, "
        'whenever it was registered', () async {
      final order = <String>[];
      final early = _Listener(log: order, name: 'listener');
      await TransactionTemplate(manager).execute((_) {
        TransactionSynchronizationManager.registerSynchronization(
          _Callbacks(afterCommit: () => order.add('application afterCommit')),
        );
        registry.registerListener(early);
      });
      expect(order, ['listener afterCommit', 'application afterCommit']);
    });
  });
}

final class _Callbacks extends TransactionSynchronization {
  _Callbacks({
    this._afterCommit,
    this._afterCommitAsync,
    this._afterCompletion,
  });

  final void Function()? _afterCommit;
  final Future<void> Function()? _afterCommitAsync;
  final void Function(TransactionCompletion status)? _afterCompletion;

  @override
  Future<void> afterCommit() async {
    _afterCommit?.call();
    await _afterCommitAsync?.call();
  }

  @override
  void afterCompletion(TransactionCompletion status) =>
      _afterCompletion?.call(status);
}
