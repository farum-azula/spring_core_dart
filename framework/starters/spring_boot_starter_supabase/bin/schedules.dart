// `dart run spring_boot_starter_supabase:schedules`, in the application's
// package: the migration that has pg_cron call its @Scheduled methods
// (spring.supabase.scheduling.mode: pg-cron), or with --check how the jobs
// ran. See PgCronSchedulesCommand.
import 'dart:io';

import 'package:spring_boot_starter_supabase/src/scheduling/command/pg_cron_schedules_command.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await PgCronSchedulesCommand(
    packageDirectory: Directory.current,
  ).run(arguments);
}
