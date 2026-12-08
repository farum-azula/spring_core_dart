import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/document/content_formatter.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_embedding/mistral_ai_embedding_model.dart';

/// The `spring.ai.mistralai.embedding.*` properties: the connection of the
/// embedding model (the shared `spring.ai.mistralai.base-url` and
/// `api-key` when not set) and its settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       embedding: mistral
///     mistralai:
///       api-key: ${MISTRAL_API_KEY}
///       embedding:
///         model: mistral-embed
/// ```
///
/// Spring AI (Java): `MistralAiEmbeddingProperties`
/// (`spring.ai.mistralai.embedding.*`, without the `.options` segment of
/// 1.x).
@ConfigurationProperties('spring.ai.mistralai.embedding')
class MistralAiEmbeddingProperties {
  /// Where the API is: the path `/v1/embeddings` is added to it. Default:
  /// `spring.ai.mistralai.base-url`, else `https://api.mistral.ai`.
  String? baseUrl;

  /// The API key, sent as `Authorization: Bearer`. Default:
  /// `spring.ai.mistralai.api-key`, else none.
  String? apiKey;

  /// The model, such as `mistral-embed`. Required: no default model.
  String? model;

  /// How the vectors are written: `float` or `base64`. Default: none
  /// (Mistral AI's, `float`).
  MistralAiEmbeddingEncodingFormat? encodingFormat;

  /// The length of the vectors, sent as `output_dimension` (models that
  /// take it, such as `codestral-embed`), and what `dimensions()` answers
  /// without asking the model. Default: none (the model's own).
  int? dimensions;

  /// The metadata a document is embedded with: `all`, `embed`,
  /// `inference` or `none`. Default: `embed`, as in Spring AI.
  MetadataMode metadataMode = MetadataMode.embed;

  /// The embedding model's default options of these properties.
  MistralAiEmbeddingOptions toOptions() => MistralAiEmbeddingOptions(
    model: model,
    dimensions: dimensions,
    encodingFormat: encodingFormat,
  );
}
