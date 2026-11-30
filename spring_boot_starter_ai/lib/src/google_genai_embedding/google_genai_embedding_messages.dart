import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of `POST /models/{model}:embedContent`, and one item of
/// `batchEmbedContents`: the [content] to embed with the [model].
///
/// The Gemini API's own JSON names (`embedContentConfig`, ...), not the
/// Interactions API's snake case.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiEmbedContentRequest {
  /// The request of [content] for [model] (`models/...`).
  const GoogleGenAiEmbedContentRequest({
    required this.model,
    required this.content,
    this.embedContentConfig,
  });

  /// The model's resource name, such as `models/gemini-embedding-001`.
  final String model;

  /// What to embed.
  final GoogleGenAiEmbeddingContent content;

  /// The task, the title, the length of the vector, the truncation.
  final GoogleGenAiEmbedContentConfig? embedContentConfig;
}

/// The content of an embedding request: its parts, embedded as one.
@Introspected()
class GoogleGenAiEmbeddingContent {
  /// The content of [parts].
  const GoogleGenAiEmbeddingContent({required this.parts});

  /// The parts.
  final List<GoogleGenAiEmbeddingPart> parts;
}

/// A part of an embedding request's content: text.
@Introspected()
class GoogleGenAiEmbeddingPart {
  /// The part of [text].
  const GoogleGenAiEmbeddingPart({required this.text});

  /// The text.
  final String text;
}

/// The settings of an embedding request.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiEmbedContentConfig {
  /// The settings of these values.
  const GoogleGenAiEmbedContentConfig({
    this.taskType,
    this.title,
    this.outputDimensionality,
    this.autoTruncate,
  });

  /// What the vector is for, such as `RETRIEVAL_DOCUMENT`.
  final String? taskType;

  /// The title of a document's text.
  final String? title;

  /// The length of the vector, its end cut off.
  final int? outputDimensionality;

  /// Whether a text over the model's limit is cut instead of refused.
  final bool? autoTruncate;
}

/// A request of `POST /models/{model}:batchEmbedContents`: one vector per
/// request, in order.
@Introspected()
class GoogleGenAiBatchEmbedContentsRequest {
  /// The batch of [requests].
  const GoogleGenAiBatchEmbedContentsRequest({required this.requests});

  /// The requests, each of the model of the path.
  final List<GoogleGenAiEmbedContentRequest> requests;
}

/// The answer of `embedContent`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GoogleGenAiEmbedContentResponse {
  /// The answer of [embedding].
  const GoogleGenAiEmbedContentResponse({this.embedding, this.usageMetadata});

  /// The vector.
  final GoogleGenAiContentEmbedding? embedding;

  /// The tokens used.
  final GoogleGenAiEmbeddingUsageMetadata? usageMetadata;
}

/// The answer of `batchEmbedContents`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GoogleGenAiBatchEmbedContentsResponse {
  /// The answer of [embeddings].
  const GoogleGenAiBatchEmbedContentsResponse({
    this.embeddings = const [],
    this.usageMetadata,
  });

  /// The vectors, in the order of the requests.
  final List<GoogleGenAiContentEmbedding> embeddings;

  /// The tokens used.
  final GoogleGenAiEmbeddingUsageMetadata? usageMetadata;
}

/// A vector.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GoogleGenAiContentEmbedding {
  /// The vector of [values].
  const GoogleGenAiContentEmbedding({this.values = const []});

  /// The numbers of the vector.
  final List<double> values;
}

/// The tokens of an embedding request.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GoogleGenAiEmbeddingUsageMetadata {
  /// The usage of [promptTokenCount].
  const GoogleGenAiEmbeddingUsageMetadata({this.promptTokenCount});

  /// The tokens of the inputs.
  final int? promptTokenCount;
}
