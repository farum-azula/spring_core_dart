import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/ollama_embedding/ollama_embedding_model.dart';

/// The `spring.ai.ollama.embedding.*` properties: the embedding model's
/// settings. Where Ollama is (`spring.ai.ollama.base-url`, `api-key`) and
/// what is pulled at startup (`spring.ai.ollama.init.*`) are shared with
/// the chat model.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       embedding: ollama
///     ollama:
///       embedding:
///         model: embeddinggemma
/// ```
///
/// Spring AI (Java): `OllamaEmbeddingProperties`
/// (`spring.ai.ollama.embedding.*`, without the `.options` segment of
/// 1.x).
@ConfigurationProperties('spring.ai.ollama.embedding')
class OllamaEmbeddingProperties {
  /// The model, such as `embeddinggemma`. Required: no default model.
  String? model;

  /// Whether a text over the context window is cut instead of refused.
  /// Default: none (Ollama's: cut).
  bool? truncate;

  /// How long the model stays loaded after a request, such as `5m`.
  /// Default: none (Ollama's, `5m`).
  String? keepAlive;

  /// The embedding model's default options of these properties.
  OllamaEmbeddingOptions toOptions() => OllamaEmbeddingOptions(
    model: model,
    truncate: truncate,
    keepAlive: keepAlive,
  );
}
