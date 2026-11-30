import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of `POST /v1/embeddings`: the vectors of [input].
///
/// Spring AI (Java): `MistralAiApi.EmbeddingRequest`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class MistralAiEmbeddingRequest {
  /// The request of [input] for [model].
  const MistralAiEmbeddingRequest({
    required this.model,
    required this.input,
    this.outputDimension,
    this.encodingFormat,
  });

  /// The model, such as `mistral-embed`.
  final String model;

  /// The texts, in order.
  final List<String> input;

  /// The length of the vectors, for a model that can shorten them.
  final int? outputDimension;

  /// `float` (the vectors as numbers) or `base64` (as the bytes of
  /// little-endian 32-bit floats).
  final String? encodingFormat;
}

/// The answer of `POST /v1/embeddings`: a vector per text.
///
/// Spring AI (Java): `MistralAiApi.EmbeddingList`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class MistralAiEmbeddingList {
  /// The answer of [data].
  const MistralAiEmbeddingList({this.data = const [], this.model, this.usage});

  /// The vectors, each with the index of its text.
  final List<MistralAiEmbedding> data;

  /// The model that answered.
  final String? model;

  /// The tokens used.
  final MistralAiEmbeddingUsage? usage;
}

/// A vector of the text at [index]: a list of numbers, or a base64 text
/// with `encoding_format: base64`.
///
/// Spring AI (Java): `MistralAiApi.Embedding`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class MistralAiEmbedding {
  /// The vector [embedding] of the text at [index].
  const MistralAiEmbedding({this.index, this.embedding});

  /// The position of the text.
  final int? index;

  /// The numbers of the vector, or their bytes in base64.
  final Object? embedding;
}

/// The tokens of an embedding request.
///
/// Spring AI (Java): `MistralAiApi.Usage`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class MistralAiEmbeddingUsage {
  /// The usage of [promptTokens].
  const MistralAiEmbeddingUsage({this.promptTokens, this.totalTokens});

  /// The texts' tokens.
  final int? promptTokens;

  /// All tokens.
  final int? totalTokens;
}
