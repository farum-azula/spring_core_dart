import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_embedding_model.dart';

/// The `spring.ai.supabase.embedding.*` properties: the settings of the
/// Supabase Edge Runtime's embedding model, which
/// `spring.ai.model.embedding: supabase` selects.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       embedding: supabase
///     supabase:
///       embedding:
///         normalize: true
/// ```
///
/// Spring AI (Java): no counterpart.
@ConfigurationProperties('spring.ai.supabase.embedding')
class SupabaseEmbeddingProperties {
  /// The model of `Supabase.ai.Session`: the Edge Runtime has `gte-small`
  /// (384 numbers a vector, 512 tokens a text). Default: `gte-small`.
  String model = SupabaseEmbeddingModel.gteSmall;

  /// Whether a text's vector is the mean of its tokens' vectors
  /// (`mean_pool`); otherwise it is every token's vector, one after
  /// another. Default: `true`.
  bool meanPool = true;

  /// Whether the vector is scaled to a length of 1 (`normalize`), so its
  /// dot product with another is their cosine similarity. Default: `true`.
  bool normalize = true;

  /// The embedding model's default options of these properties.
  SupabaseEmbeddingOptions toOptions() => SupabaseEmbeddingOptions(
    model: model,
    meanPool: meanPool,
    normalize: normalize,
  );
}
