import 'package:spring_core_dart/spring_core_dart.dart';

/// The `spring.task.scheduling.lock.*` properties: every `@Scheduled` run
/// first takes a lock named after its task from a `LockRegistry` that the
/// servers of the application share, and is skipped while another server
/// has it.
///
/// They live here, not in the scheduling starter, because the starters
/// that bring a registry (data, Supabase) read `enabled` and `registry`
/// (`ConditionalOnLockRegistry`) to decide whether theirs is the one, and
/// do not depend on the scheduling starter.
///
/// ```yaml
/// spring:
///   task:
///     scheduling:
///       lock:
///         enabled: true
///         registry: jdbc
/// ```
///
/// Spring Boot has none: Spring's `@Scheduled` runs on every server, and
/// a lock is the application's own (ShedLock's `@SchedulerLock`, Spring
/// Integration's `LockRegistry`).
@ConfigurationProperties('spring.task.scheduling.lock')
class SchedulingLockProperties {
  /// Whether each `@Scheduled` run takes the lock of its task
  /// (`<bean>.<method>`) and is skipped while another holder has it, so a
  /// task runs on one server per slot and never overlaps itself. Also read
  /// by the generator: `true` in `application.yml` or
  /// `application.properties` (without a profile, or in a profile's file)
  /// puts the locks' code in the build; without it the build has none of
  /// it.
  bool enabled = false;

  /// The built-in `LockRegistry` the locks take: `jdbc` (a table of the
  /// primary `DataSource`, data starter), `supabase` (Supabase starter),
  /// `memory` (this process only: every other server runs the tasks too),
  /// or the name another library gives its registry. Also read by the
  /// generator, which puts in the build the registries it names, without
  /// a profile and in every profile, so the active profile chooses one
  /// when the application starts. A `LockRegistry` bean of the application
  /// is used instead. Not set and no such bean: the start fails.
  @PropertyValues(['jdbc', 'supabase', 'memory'])
  String? registry;

  /// The longest lease of a lock: a run holds its lock until the task's
  /// next run is due, at most this long (and at least a second), renewed
  /// while the run goes on. A server that dies frees its tasks after it.
  Duration maxHold = const Duration(minutes: 10);
}
