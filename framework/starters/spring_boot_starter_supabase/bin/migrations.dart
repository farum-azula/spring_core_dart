// dart run spring_boot_starter_supabase:migrations --output supabase/migrations
//
// Writes the SQL migration of the starter's tables that the application's
// configuration switches on (runMigrationsCommand).
import 'dart:io';

import 'package:spring_boot_starter_supabase/migrations.dart';

Future<void> main(List<String> args) async {
  exitCode = await runMigrationsCommand(args);
}
