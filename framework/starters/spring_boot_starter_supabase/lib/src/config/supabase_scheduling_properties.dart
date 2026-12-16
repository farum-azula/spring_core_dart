import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.supabase.scheduling.*` properties: who runs the
/// `@Scheduled` methods of an application on Supabase.
///
/// ```yaml
/// # lib/resources/application.yml (no profile: the build reads it)
/// spring:
///   supabase:
///     scheduling:
///       mode: pg-cron
///       secret: ${SPRING_SCHEDULE_SECRET}
/// ```
///
/// Differs from Spring: Spring has no Supabase support; the keys are this
/// project's own.
@ConfigurationProperties('spring.supabase.scheduling')
class SupabaseSchedulingProperties {
  /// Who runs the `@Scheduled` methods: the timers of the scheduling
  /// starter (`timers`, the default), or pg_cron calling the application
  /// (`pg-cron`), for an Edge Function, whose timers do not outlive a
  /// request. A build switch: `pg-cron` is in the build only when it is
  /// set in `application.yml` or `application.properties` without a
  /// profile.
  SupabaseSchedulingMode mode = SupabaseSchedulingMode.timers;

  /// The secret pg_cron signs its calls with (HMAC-SHA256 of the task and
  /// the slot), at least 32 characters; the deploy puts the same value
  /// into Vault as `spring_schedule_<function>_secret`. Required with
  /// `pg-cron`; set it from the environment
  /// (`${SPRING_SCHEDULE_SECRET}`), never in a file.
  String? secret;

  /// Where pg_cron's calls come: `POST <path>/<task>`.
  String path = '/_spring/scheduled';

  /// How old the slot of a call may be: a call that arrives later, or is
  /// sent again later, is refused (404). Also how long the lock of a slot
  /// is kept.
  Duration window = const Duration(minutes: 5);

  /// How far ahead of the application's clock the slot of a call may be,
  /// for a database clock that runs a little ahead.
  Duration clockSkew = const Duration(seconds: 30);
}

/// Who runs the `@Scheduled` methods of an application on Supabase
/// (`spring.supabase.scheduling.mode`).
enum SupabaseSchedulingMode {
  /// The timers of the scheduling starter, in the application's process:
  /// for a server that keeps running.
  timers,

  /// pg_cron, which calls the application's endpoint at each time of a
  /// method (`pg-cron`); the migration of
  /// `dart run spring_boot_starter_supabase:schedules` sets the jobs up.
  pgCron,
}
