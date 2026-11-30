import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/google_genai_embedding/google_genai_text_embedding_model.dart';

/// The `spring.ai.google.genai.embedding.*` properties: the connection of
/// the embedding model (the chat model's `spring.ai.google.genai.base-url`
/// and `api-key` when not set) and its settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       embedding:
///         text: google-genai
///     google:
///       genai:
///         api-key: ${GEMINI_API_KEY}
///         embedding:
///           text:
///             model: gemini-embedding-001
///             dimensions: 768
/// ```
///
/// Only the Gemini API with an API key: Vertex AI is not possible yet.
///
/// Spring AI (Java): `GoogleGenAiEmbeddingConnectionProperties` and
/// `GoogleGenAiTextEmbeddingProperties`.
@ConfigurationProperties('spring.ai.google.genai.embedding')
class GoogleGenAiEmbeddingProperties {
  /// Where the Gemini API is, with its version: the paths
  /// `/models/{model}:embedContent` and `:batchEmbedContents` are added to
  /// it. Default: `spring.ai.google.genai.base-url`, else
  /// `https://generativelanguage.googleapis.com/v1beta`.
  String? baseUrl;

  /// The API key, sent as `x-goog-api-key`. Default:
  /// `spring.ai.google.genai.api-key`, else none.
  String? apiKey;

  /// The text embedding model's settings.
  GoogleGenAiTextEmbeddingProperties text =
      GoogleGenAiTextEmbeddingProperties();
}

/// The `spring.ai.google.genai.embedding.text.*` properties.
class GoogleGenAiTextEmbeddingProperties {
  /// The model, such as `gemini-embedding-001`. Required: no default
  /// model.
  String? model;

  /// What the vectors are for, such as `RETRIEVAL_QUERY` (a task gives
  /// other vectors than none). Default: none, not sent: Spring AI 2.1
  /// takes the task (its default `RETRIEVAL_DOCUMENT`) but sends none, so
  /// the vectors are the same as Spring AI's unless a task is set.
  GoogleGenAiTaskType? taskType;

  /// The title of the texts, with the task `RETRIEVAL_DOCUMENT` only (an
  /// error with another). Default: none.
  String? title;

  /// The length of the vectors (Google advises 768, 1536 or 3072).
  /// Default: none (the model's, 3072).
  int? dimensions;

  /// Whether a text over the model's limit is cut instead of refused.
  /// Default: none, not sent (as Spring AI 2.1, which sends none): the
  /// API cuts it.
  bool? autoTruncate;

  /// The embedding model's default options of these properties.
  GoogleGenAiTextEmbeddingOptions toOptions() =>
      GoogleGenAiTextEmbeddingOptions(
        model: model,
        dimensions: dimensions,
        taskType: taskType,
        title: title,
        autoTruncate: autoTruncate,
      );
}
