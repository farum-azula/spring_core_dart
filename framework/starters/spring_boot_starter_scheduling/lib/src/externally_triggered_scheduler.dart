import 'package:spring_boot_starter_scheduling/src/scheduled_task_decorator.dart';
import 'package:spring_boot_starter_scheduling/src/task_scheduler.dart';

/// A [TaskScheduler] whose `@Scheduled` tasks are run from outside the
/// process, not by its timers: a database's cron that calls an endpoint of
/// the application (the Supabase starter's
/// `spring.supabase.scheduling.mode: pg-cron`), a platform's schedule.
///
/// The `ScheduledAnnotationBeanPostProcessor` hands such a scheduler every
/// `@Scheduled` task through [register], with its definition (the id the
/// outside names it by, its trigger) and the call already wrapped by the
/// `ScheduledTaskDecorator` beans, instead of [schedule]. The scheduler
/// keeps it until the outside asks for a run. Since any instance of the
/// application may be asked, the tasks are registered in every isolate,
/// whatever `spring.task.scheduling.isolates` says, and the methods are not
/// listed as work on timers (`TimerDrivenWork`).
///
/// Such a scheduler runs each call once itself: the locks of
/// `spring.task.scheduling.lock.*` (`ScheduledTaskLockDecorator`) leave its
/// tasks alone, as their lease until the next run would hold a run the
/// outside asks for on time.
///
/// ```dart
/// final class QueueScheduler implements ExternallyTriggeredScheduler {
///   final tasks = <String, ScheduledFunction>{};
///
///   @override
///   ScheduledTask register(
///     ScheduledFunction run,
///     ScheduledTaskDefinition task,
///   ) {
///     tasks[task.id] = run; // a queue message names the task to run
///     return QueueTask(task);
///   }
///   // schedule(...) and the others throw: there are no timers.
/// }
/// ```
///
/// Spring (Java): none; a `SchedulingConfigurer` that takes the tasks out of
/// the `ScheduledTaskRegistrar` comes closest.
abstract interface class ExternallyTriggeredScheduler implements TaskScheduler {
  /// Keeps [run], the call of the `@Scheduled` method [task] describes,
  /// until the outside asks for it; the handle is listed among the
  /// processor's `scheduledTasks`, and cancelling it (the context closing)
  /// forgets the task. Throws when the scheduler cannot run the task as
  /// its trigger says, which stops the start.
  ScheduledTask register(ScheduledFunction run, ScheduledTaskDefinition task);
}
