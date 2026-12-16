import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.ai.session.repository.supabase.*` properties: Spring AI's
/// sessions in the project's tables `ai_sessions` and `ai_session_events`
/// (`SupabaseSessionRepository`), with `spring.ai.session.enabled`.
///
/// Spring AI (Java): `JdbcSessionRepositoryProperties`, for the
/// repository of this starter.
@ConfigurationProperties('spring.ai.session.repository.supabase')
class SupabaseSessionRepositoryProperties {
  /// Whether the sessions are kept in the project's tables. Also the build
  /// switch: off, none of the repository's code is in the application.
  bool enabled = false;

  /// When pg_cron deletes the expired sessions, as a cron schedule of five
  /// fields or pg_cron's `<n> seconds`; `-` for never. Read by
  /// `dart run spring_boot_starter_supabase:migrations`, which writes the
  /// job into the migration: the running application schedules nothing.
  String cleanupCron = '17 * * * *';
}
