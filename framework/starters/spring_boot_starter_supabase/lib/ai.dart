/// Spring AI on the Supabase project's database: the sessions of
/// `SessionService` in two tables (`SupabaseSessionRepository`,
/// `spring.ai.session.repository.supabase.enabled`) and a vector store on
/// pgvector (`SupabaseVectorStore`, `spring.ai.vectorstore.supabase.*`),
/// both over the REST API as the service role.
///
/// ```yaml
/// spring:
///   ai:
///     session:
///       enabled: true
///       repository:
///         supabase:
///           enabled: true
///     vectorstore:
///       supabase:
///         enabled: true
///         dimensions: 1536
/// ```
///
/// Their tables, indexes and functions come from the migration
/// `dart run spring_boot_starter_supabase:migrations` writes; the running
/// application creates nothing in the database.
library;

export 'src/ai/session/supabase_session_repository.dart';
export 'src/ai/session/supabase_session_repository_properties.dart';
export 'src/ai/vectorstore/postgrest_filter_expression_converter.dart';
export 'src/ai/vectorstore/supabase_vector_store.dart';
export 'src/ai/vectorstore/supabase_vector_store_properties.dart';
