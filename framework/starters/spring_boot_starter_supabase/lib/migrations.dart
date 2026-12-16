/// The SQL migration of the Supabase starter's tables, and the command
/// that writes it:
///
/// ```bash
/// dart run spring_boot_starter_supabase:migrations \
///   --output supabase/migrations --profiles prod
/// ```
///
/// It reads the application's configuration as the running application
/// does and writes one file for the features that are on (the locks of
/// `spring.task.scheduling.lock.registry: supabase`, the sessions of
/// `spring.ai.session.repository.supabase.enabled`, the vector store of
/// `spring.ai.vectorstore.supabase.enabled`), and none when the newest
/// file it wrote holds the same SQL. The deploy applies it; the running
/// application never changes the database's tables, grants or jobs.
///
/// A library of the build machine (it reads and writes files): no
/// application imports it.
library;

export 'src/migrations/migration_files.dart';
export 'src/migrations/supabase_migration.dart';
