import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.task.scheduling.*` properties.
///
/// Spring Boot (Java): `TaskSchedulingProperties`.
@ConfigurationProperties('spring.task.scheduling')
class SchedulingProperties {
  /// `false`: no `@Scheduled` method runs, which keeps tests predictable.
  bool enabled = true;

  /// What closing the context does with the runs going on.
  SchedulingShutdown shutdown = SchedulingShutdown();

  /// Which isolates run the `@Scheduled` methods when the web server has
  /// a pool of them (`server.isolates.count`): `primary` (the default),
  /// so a job runs once for the application, or `all`, once in every
  /// isolate, for what each isolate must do for itself (refreshing what
  /// it keeps in memory).
  SchedulingIsolates isolates = SchedulingIsolates.primary;

  /// The locks that make a `@Scheduled` method run on one server of
  /// several.
  SchedulingLock lock = SchedulingLock();
}

/// Which isolates run `@Scheduled` methods
/// (`spring.task.scheduling.isolates`).
enum SchedulingIsolates {
  /// The application's first isolate only.
  primary,

  /// Every isolate.
  all,
}

/// The `spring.task.scheduling.shutdown.*` properties.
@Introspected()
class SchedulingShutdown {
  /// Closing the context with `closeAsync()` waits for the runs going on.
  bool awaitTermination = false;

  /// The longest such wait. Default: no limit.
  Duration? awaitTerminationPeriod;
}

/// The `spring.task.scheduling.lock.*` properties: every `@Scheduled` run
/// first takes a lock named after its task from a `LockRegistry` that the
/// servers of the application share, and is skipped while another server
/// has it.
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
@Introspected()
class SchedulingLock {
  /// Whether each `@Scheduled` run takes the lock of its task
  /// (`<bean>.<method>`) and is skipped while another holder has it, so a
  /// task runs on one server per slot and never overlaps itself. Also read
  /// by the generator: `true` in `application.yml` or
  /// `application.properties` without a profile puts the locks' code in
  /// the build; without it the build has none of it.
  bool enabled = false;

  /// The built-in `LockRegistry` the locks take: `jdbc` (a table of the
  /// primary `DataSource`, data starter), `supabase` (Supabase starter),
  /// `memory` (this process only: every other server runs the tasks too),
  /// or the name another library gives its registry. Also read by the
  /// generator, which puts only the registry it names in the build. A
  /// `LockRegistry` bean of the application is used instead. Not set and
  /// no such bean: the start fails.
  @PropertyValues(['jdbc', 'supabase', 'memory'])
  String? registry;

  /// The longest lease of a lock: a run holds its lock until the task's
  /// next run is due, at most this long (and at least a second), renewed
  /// while the run goes on. A server that dies frees its tasks after it.
  Duration maxHold = const Duration(minutes: 10);
}
