import 'dart:async';

import 'package:spring_boot_starter_scheduling/spring_boot_starter_scheduling.dart';
import 'package:spring_boot_starter_supabase/src/scheduling/pg_cron_schedule.dart';

const _log = SpringLog('spring.scheduling');

/// The `TaskScheduler` of `spring.supabase.scheduling.mode: pg-cron`: it
/// starts no timer. Each `@Scheduled` method is registered with its
/// pg_cron schedule (`PgCronSchedule`, checked now, so a form pg_cron
/// cannot run stops the start), and runs when pg_cron calls the endpoint
/// of `PgCronScheduledTaskEndpoint` for it.
///
/// A schedule made in code (`schedule`, `scheduleAtFixedRate`, ...)
/// throws: in a function, nothing would ever run it. A run's error goes to
/// [errorHandler], or is logged at error level to `spring.scheduling` as
/// the timers' scheduler does.
///
/// ```dart
/// final tasks = context.getBean<PgCronTaskScheduler>();
/// for (final task in tasks.tasks) {
///   log.info('${task.id}: ${task.schedule}'); // reportJobs.nightly: 0 3 * * *
/// }
/// ```
///
/// Spring (Java): none.
final class PgCronTaskScheduler implements ExternallyTriggeredScheduler {
  /// The scheduler, reading the time from [now] (the clock by default).
  PgCronTaskScheduler({DateTime Function()? now, this.errorHandler})
    // A named parameter cannot be private, so no `this._now`.
    // ignore: prefer_initializing_formals
    : _now = now;

  /// Receives the errors of the runs; without it they are logged.
  final ErrorHandler? errorHandler;

  final DateTime Function()? _now;
  final _tasks = <String, PgCronTask>{};

  @override
  DateTime now() => _now?.call() ?? DateTime.now();

  /// The tasks registered and not cancelled, in the order of registration.
  List<PgCronTask> get tasks => List.unmodifiable(_tasks.values);

  /// The task whose id is [id] (`reportJobs.nightly`), or `null`.
  PgCronTask? task(String id) => _tasks[id];

  @override
  PgCronTask register(ScheduledFunction run, ScheduledTaskDefinition task) {
    final schedule = PgCronSchedule.ofTrigger(task.name, task.trigger);
    final registered = PgCronTask._(this, task, schedule, run);
    _tasks[task.id] = registered;
    return registered;
  }

  @override
  ScheduledTask schedule(
    ScheduledFunction task,
    Trigger trigger, {
    String? name,
  }) => _noTimers(name);

  @override
  ScheduledTask scheduleAt(
    ScheduledFunction task,
    DateTime startTime, {
    String? name,
  }) => _noTimers(name);

  @override
  ScheduledTask scheduleAtFixedRate(
    ScheduledFunction task,
    Duration period, {
    Duration initialDelay = Duration.zero,
    String? name,
  }) => _noTimers(name);

  @override
  ScheduledTask scheduleWithFixedDelay(
    ScheduledFunction task,
    Duration delay, {
    Duration initialDelay = Duration.zero,
    String? name,
  }) => _noTimers(name);

  Never _noTimers(String? name) => throw StateError(
    'TaskScheduler has no timers when spring.supabase.scheduling.mode is '
    'pg-cron: pg_cron calls the application for its @Scheduled methods, and '
    'a task scheduled in code${name == null ? '' : ' ($name)'} would never '
    'run. Make the work a @Scheduled method, or set '
    'spring.supabase.scheduling.mode: timers on a server that keeps running',
  );

  void _forget(PgCronTask task) {
    if (identical(_tasks[task.id], task)) {
      _tasks.remove(task.id);
    }
  }

  @override
  String toString() => 'PgCronTaskScheduler(${_tasks.keys.join(', ')})';
}

/// A `@Scheduled` method waiting for pg_cron's calls: its [id], the name
/// of its job after the function's (`reports.reportJobs.nightly`) and of
/// its endpoint (`/_spring/scheduled/reportJobs.nightly`), and its
/// pg_cron [schedule].
final class PgCronTask implements ScheduledTask {
  PgCronTask._(this._scheduler, this.definition, this.schedule, this._run);

  final PgCronTaskScheduler _scheduler;
  final ScheduledFunction _run;

  /// The task as the processor of `@Scheduled` described it.
  final ScheduledTaskDefinition definition;

  /// Its pg_cron schedule.
  final PgCronSchedule schedule;

  var _runs = 0;
  var _cancelled = false;

  /// The id pg_cron calls it by: `<bean name>.<method>`, `#1`, `#2`... for
  /// a method with several `@Scheduled`.
  String get id => definition.id;

  @override
  String get name => definition.name;

  @override
  Trigger get trigger => definition.trigger;

  @override
  int get runs => _runs;

  @override
  bool get isCancelled => _cancelled;

  /// When pg_cron calls next, by its schedule in UTC; `null` once
  /// cancelled, and for a schedule in seconds (pg_cron counts those from
  /// when the job was scheduled).
  @override
  DateTime? get nextExecution {
    if (_cancelled || schedule.slot < const Duration(minutes: 1)) {
      return null;
    }
    final fields = schedule.expression.replaceAll(r'$', 'L');
    return CronExpression.parse(
      '0 $fields',
    ).next(_scheduler.now().toUtc());
  }

  /// Runs the method once; its error goes to the scheduler's
  /// `ErrorHandler` or to the log, never to the caller.
  Future<void> run() async {
    if (_cancelled) {
      return;
    }
    _runs++;
    try {
      await _run();
    } on Object catch (error, stackTrace) {
      _failed(error, stackTrace);
    }
  }

  void _failed(Object error, StackTrace stackTrace) {
    final handler = _scheduler.errorHandler;
    if (handler == null) {
      _log.error(
        'Scheduled task $name failed',
        error: error,
        stackTrace: stackTrace,
        fields: {'task': name},
      );
      return;
    }
    try {
      handler.handleError(error, stackTrace);
    } on Object catch (propagated, propagatedTrace) {
      // Spring: an error escaping the handler suppresses later runs.
      _log.error(
        'Scheduled task $name failed and will not run again',
        error: propagated,
        stackTrace: propagatedTrace,
        fields: {'task': name},
      );
      cancel();
    }
  }

  @override
  void cancel() {
    _cancelled = true;
    _scheduler._forget(this);
  }

  @override
  String toString() => 'PgCronTask($id, $schedule)';
}
