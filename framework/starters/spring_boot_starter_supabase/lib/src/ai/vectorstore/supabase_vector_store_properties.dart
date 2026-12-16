import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The `spring.ai.vectorstore.supabase.*` properties: Spring AI's vector
/// store in a table of the project with pgvector (`SupabaseVectorStore`).
///
/// Spring AI (Java): `PgVectorStoreProperties`, for the store of this
/// starter.
@ConfigurationProperties('spring.ai.vectorstore.supabase')
class SupabaseVectorStoreProperties {
  /// Whether the store is a bean. Also the build switch: off, none of its
  /// code is in the application.
  bool enabled = false;

  /// The table of the documents; its search function is
  /// `match_<table>`.
  String table = 'vector_store';

  /// The length of the vectors, 1 to 2000 (the most an HNSW index of
  /// pgvector takes). Unset, the embedding model's, asked at the start;
  /// set, checked against the model's at the start. The migration needs
  /// it.
  int? dimensions;

  /// The schema of the extension `vector` (Supabase's `extensions`).
  String extensionSchema = 'extensions';
}
