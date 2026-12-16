import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_scheduling/src/externally_triggered_scheduler.dart';
import 'package:spring_boot_starter_scheduling/src/scheduled_task_decorator.dart';
import 'package:spring_boot_starter_scheduling/src/task_scheduler.dart';
import 'package:spring_boot_starter_scheduling/src/trigger.dart';

const _log = SpringLog('spring.scheduling.lock');

/// Puts a lock around every `@Scheduled` run, so that the servers of an
/// application that share [registry] run each slot of a task once, and a
/// task never overlaps itself: the decorator of
/// `spring.task.scheduling.lock.enabled: true`.
///
/// Each task has a lock of its own, `registry.obtain(task.id)`
/// (`reportJobs.nightly`). A run first takes it:
///
/// - free (or its lease ran out), or this server's already: the run goes
///   on, its lease lasting until the task's next run is due (at least a
///   second, at most [maxHold]); while the run goes on, the lease is
///   renewed at half its length, so a long run is never overlapped;
/// - another server's: the run is skipped, logged at debug.
///
/// The lock is not given up when the run ends: it covers the slot until
/// the next run, so a server whose timer fires a little later does not
/// run the same slot again, and the server that ran it takes it again for
/// the next one. A fixed-delay task, whose next run comes a delay after
/// the end, keeps it that long. A server that stops or dies frees its
/// tasks when its leases run out, at most [maxHold] later.
///
/// When the registry's store fails, the run fails with its error (the
/// scheduler's `ErrorHandler`, or a log line) and the task keeps its
/// schedule: a run never goes on without its lock.
///
/// A task of an [ExternallyTriggeredScheduler] is left as it is: the
/// outside asks for each run, and the scheduler takes the locks of the run
/// itself (the lease until the next run would hold a call that comes on
/// time).
///
/// ```dart
/// // Without the starter's configuration: the locks of a scheduler of
/// // your own, through the processor of @Scheduled.
/// final processor = ScheduledAnnotationBeanPostProcessor(
///   scheduler,
///   environment,
///   decorators: [ScheduledTaskLockDecorator(JdbcLockRegistry(dataSource))],
/// );
/// ```
///
/// Spring has none: ShedLock's `@SchedulerLock` (`lockAtMostFor`,
/// `lockAtLeastFor`) does it per method, around Spring's `@Scheduled`.
final class ScheduledTaskLockDecorator implements ScheduledTaskDecorator {
  /// The locks of [registry], each lease at most [maxHold]. Throws an
  /// [ArgumentError] when [maxHold] is not positive.
  ScheduledTaskLockDecorator(
    this.registry, {
    this.maxHold = const Duration(minutes: 10),
  }) {
    if (maxHold <= Duration.zero) {
      throw ArgumentError.value(maxHold, 'maxHold', 'must be positive');
    }
  }

  /// Where the locks are.
  final LockRegistry registry;

  /// The longest lease (`spring.task.scheduling.lock.max-hold`).
  final Duration maxHold;

  /// The shortest lease, however soon the next run is due: renewing a
  /// lease of a few milliseconds would keep the store busy.
  static const shortestLease = Duration(seconds: 1);

  @override
  ScheduledFunction decorate(
    ScheduledFunction run,
    ScheduledTaskDefinition task,
  ) {
    if (task.scheduler is ExternallyTriggeredScheduler) {
      return run;
    }
    final lock = registry.obtain(task.id);
    return () => _run(run, task, lock);
  }

  /// The lease of a run at [now] whose task runs next at [next]: until
  /// then, at least [shortestLease], at most [maxHold]; [maxHold] when no
  /// run follows.
  Duration leaseUntil(DateTime? next, DateTime now) {
    if (next == null) {
      return maxHold;
    }
    final until = next.difference(now);
    final lease = until < shortestLease ? shortestLease : until;
    return lease > maxHold ? maxHold : lease;
  }

  // When [trigger] runs next, as seen at [at] for a run that began at
  // [start] and has ended by [at].
  static DateTime? _next(Trigger trigger, DateTime start, DateTime at) =>
      trigger.nextExecution(
        TriggerContext(
          now: at,
          lastScheduledExecution: start,
          lastActualExecution: start,
          lastCompletion: at,
        ),
      );

  Future<void> _run(
    ScheduledFunction run,
    ScheduledTaskDefinition task,
    DistributedLock lock,
  ) async {
    final scheduler = task.scheduler;
    final start = scheduler.now();
    final nextAtStart = _next(task.trigger, start, start);
    final lease = leaseUntil(nextAtStart, start);
    if (!await lock.tryLock(lease: lease)) {
      _log.debug(
        () =>
            '@Scheduled ${task.name} skipped: another holder has its lock '
            "'${task.id}'",
      );
      return;
    }
    final renewal = _renewWhileRunning(task, lock, lease);
    try {
      await run();
    } finally {
      renewal?.cancel();
      final end = scheduler.now();
      final nextAtEnd = _next(task.trigger, start, end);
      // A fixed delay: the next run comes a delay after this end, later
      // than the lease taken at the start covers.
      if (nextAtEnd != null &&
          nextAtStart != null &&
          nextAtEnd.isAfter(nextAtStart)) {
        await _renew(task, lock, leaseUntil(nextAtEnd, end));
      }
    }
  }

  // Renews the lease at half its length until the run ends; null when the
  // scheduler shut down meanwhile (the context is closing).
  ScheduledTask? _renewWhileRunning(
    ScheduledTaskDefinition task,
    DistributedLock lock,
    Duration lease,
  ) {
    final half = lease ~/ 2;
    late final ScheduledTask renewal;
    try {
      renewal = task.scheduler.scheduleWithFixedDelay(
        () async {
          if (!await _renew(task, lock, lease)) {
            renewal.cancel();
          }
        },
        half,
        initialDelay: half,
        name: '${task.name} lock renewal',
      );
    } on StateError {
      _log.debug(
        () =>
            "The lease of the lock '${task.id}' is not renewed during this "
            'run of ${task.name}: the scheduler has shut down',
      );
      return null;
    }
    return renewal;
  }

  // Gives the lock a new lease; false when it was lost, which is logged.
  Future<bool> _renew(
    ScheduledTaskDefinition task,
    DistributedLock lock,
    Duration lease,
  ) async {
    try {
      await lock.renew(lease);
      return true;
    } on LockLostException {
      _log.warning(
        "The lease of the lock '${task.id}' ran out during a run of "
        '${task.name} and another holder took it: the task may have run '
        'twice at once. Raise spring.task.scheduling.lock.max-hold above '
        'the longest run, or look for a server whose runs stall',
      );
      return false;
    } on Object catch (error) {
      _log.warning(
        "The lease of the lock '${task.id}' of ${task.name} could not be "
        'renewed ($error); it is tried again while the run goes on',
      );
      return true;
    }
  }

  @override
  String toString() =>
      'ScheduledTaskLockDecorator($registry, maxHold: $maxHold)';
}
