import 'package:spring_boot_starter_scheduling/src/task_scheduler.dart';
import 'package:spring_boot_starter_scheduling/src/trigger.dart';

/// Wraps the runs of every `@Scheduled` method: the extension point for
/// what must happen around each run, whatever the method.
///
/// The `ScheduledAnnotationBeanPostProcessor` asks every bean of this type
/// once per task, when the task starts, and schedules what [decorate]
/// returns instead of the bare call. The beans are applied in their order
/// (`@Order`, `Ordered`): the first wraps all the others. The locks of
/// `spring.task.scheduling.lock.*` are such a bean; so is a decorator that
/// times the runs or sets up a context for them:
///
/// ```dart
/// @Component()
/// class TimedRuns implements ScheduledTaskDecorator {
///   TimedRuns(this.metrics);
///   final Metrics metrics;
///
///   @override
///   ScheduledFunction decorate(
///     ScheduledFunction run,
///     ScheduledTaskDefinition task,
///   ) => () async {
///     final watch = Stopwatch()..start();
///     try {
///       await run();
///     } finally {
///       metrics.record(task.id, watch.elapsed);
///     }
///   };
/// }
/// ```
///
/// Tasks started through a `TaskScheduler` in code are not decorated.
///
/// Spring (Java): a `TaskDecorator` set on the scheduler, which wraps each
/// `Runnable` without knowing its method; here the decorator is told
/// which task it wraps.
abstract interface class ScheduledTaskDecorator {
  /// The function to schedule in place of [run], the call of the method
  /// [task] describes. It may return a `Future`; the run ends when it
  /// completes.
  ScheduledFunction decorate(
    ScheduledFunction run,
    ScheduledTaskDefinition task,
  );
}

/// A `@Scheduled` method as a [ScheduledTaskDecorator] sees it: which
/// method of which bean, its trigger and the scheduler that runs it.
final class ScheduledTaskDefinition {
  /// The task of [methodName] of the bean [beanName].
  const ScheduledTaskDefinition({
    required this.id,
    required this.name,
    required this.beanName,
    required this.methodName,
    required this.trigger,
    required this.scheduler,
  });

  /// What tells the task apart in the application, the same on every
  /// server: `<bean name>.<method>` (`reportJobs.nightly`), and for a
  /// method with several `@Scheduled`, `#1`, `#2`... after it, by their
  /// order. The lock of the task has this name.
  final String id;

  /// The name of the task in logs and in `ScheduledTask.name`:
  /// `<class>.<method>` (`ReportJobs.nightly`).
  final String name;

  /// The name of the bean whose method runs.
  final String beanName;

  /// The name of the method.
  final String methodName;

  /// When the task runs.
  final Trigger trigger;

  /// The scheduler that runs it, whose clock the runs are planned on.
  final TaskScheduler scheduler;

  @override
  String toString() => 'ScheduledTaskDefinition($id, $trigger)';
}
