import 'package:spring_boot_dart/spring_boot_dart.dart';

// Alone in a folder no library imports: no scan reaches it, the metadata
// builder reads it (it reads every library of `lib/`), and nothing binds
// it.

/// `spring.ai.model.embedding.text`, Spring AI's key for Google GenAI's
/// text embedding model: a build switch read by the generator and by
/// Google's module's condition, bound by nothing. The class describes the
/// key for editors; it is abstract, so it is no bean either.
///
/// A YAML file holds `embedding: openai` or `embedding: {text:
/// google-genai}`, not both: with OpenAI's, Ollama's or Mistral's model
/// and Google's at once, write `spring.ai.model.embedding` and
/// `spring.ai.model.embedding.text` in `application.properties`.
///
/// Spring AI (Java): `SpringAIModelProperties.TEXT_EMBEDDING_MODEL`.
@ConfigurationProperties('spring.ai.model.embedding')
abstract final class TextEmbeddingModelSelectionProperties {
  /// The text embedding model: `google-genai`. Default: none.
  String? text;
}
