import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_messages.dart';

/// A request of `POST /api/embed`: the vectors of [input].
///
/// Spring AI (Java): `OllamaApi.EmbeddingsRequest`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OllamaEmbedRequest {
  /// The request of [input] for [model].
  const OllamaEmbedRequest({
    required this.model,
    required this.input,
    this.keepAlive,
    this.options,
    this.truncate,
    this.dimensions,
  });

  /// The model, such as `embeddinggemma`.
  final String model;

  /// The texts, in order.
  final List<String> input;

  /// How long the model stays loaded after the request.
  final String? keepAlive;

  /// The model's parameters (`num_ctx`, ...).
  final Map<String, Object?>? options;

  /// Whether a text over the context window is cut instead of refused.
  final bool? truncate;

  /// The length of the vectors.
  final int? dimensions;
}

/// The answer of `POST /api/embed`: a vector per text, in order.
///
/// It brings the JSON of `OllamaProgressResponse` into this module: the
/// embedding model's `OllamaModelManager` reads a pull's progress lines.
///
/// Spring AI (Java): `OllamaApi.EmbeddingsResponse`.
@Introspected(classes: [OllamaProgressResponse])
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OllamaEmbedResponse {
  /// The answer of [embeddings].
  const OllamaEmbedResponse({
    this.model,
    this.embeddings = const [],
    this.totalDuration,
    this.loadDuration,
    this.promptEvalCount,
  });

  /// The model that answered.
  final String? model;

  /// The vectors (L2-normalized), in the order of the texts.
  final List<List<double>> embeddings;

  /// The time of the whole request, in nanoseconds.
  final int? totalDuration;

  /// The time spent loading the model, in nanoseconds.
  final int? loadDuration;

  /// The texts' tokens.
  final int? promptEvalCount;
}
