/// What the build knows of the syntax of Spring Data queries, without the
/// analyzer: the SQL lexer of `@Query` texts, the grammar of derived query
/// names, the naming of tables and columns, the reading of `@PostgrestQuery`
/// texts, the schema the migrations make (those of `lib/resources/` and of
/// the package's Supabase project), the extensions of the queries' SpEL a
/// package gives (Spring Security's `authentication`) and the words of a
/// bare name more than one of them gives, and whether the key of a cached
/// query that reads the current user reads it too. The
/// language server reads queries with the same code the build checks them
/// with, so the editor and the build agree.
library;

export 'package:spring_core_dart_generator/src/core/builder/closest_name.dart'
    show closestName;
export 'package:spring_core_dart_generator/src/data/cached_caller_reads.dart';
export 'package:spring_core_dart_generator/src/data/data_schema.dart'
    show
        DataSchema,
        EntityDescription,
        EntityProperty,
        EntityPropertyKind,
        SchemaTable;
export 'package:spring_core_dart_generator/src/data/part_tree.dart';
export 'package:spring_core_dart_generator/src/data/part_tree_reader.dart';
export 'package:spring_core_dart_generator/src/data/query_extension_descriptions.dart';
export 'package:spring_core_dart_generator/src/data/schema_sources.dart'
    show SchemaSources;
export 'package:spring_core_dart_generator/src/data/sql_lexer.dart';
export 'package:spring_core_dart_generator/src/supabase/postgrest_query_syntax.dart'
    show
        PostgrestColumn,
        PostgrestColumnUse,
        PostgrestPlaceholder,
        PostgrestProblem,
        PostgrestQuerySource,
        PostgrestResource,
        PostgrestToken,
        PostgrestTokenKind,
        closingBrace,
        entityNameTemplate,
        postgrestOperators,
        postgrestSchemaProblems;
export 'package:spring_core_dart_generator/src/supabase/postgrest_update_syntax.dart'
    show PostgrestUpdateColumn, PostgrestUpdateSource;
export 'package:spring_core_dart_generator/src/supabase/supabase_migrations.dart'
    show SupabaseMigrations;
