import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of `POST /embeddings`: the vectors of [input].
///
/// Spring AI (Java): the OpenAI SDK's `EmbeddingCreateParams`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiEmbeddingRequest {
  /// The request of [input] for [model].
  const OpenAiEmbeddingRequest({
    required this.model,
    required this.input,
    this.encodingFormat,
    this.dimensions,
    this.user,
    this.extra = const {},
  });

  /// The model, such as `text-embedding-3-small`.
  final String model;

  /// The texts, in order.
  final List<String> input;

  /// `float` (the vectors as numbers) or `base64` (as the bytes of
  /// 32-bit floats).
  final String? encodingFormat;

  /// The length of the vectors, for `text-embedding-3` and later.
  final int? dimensions;

  /// A stable id of the end user, for OpenAI's abuse checks.
  final String? user;

  /// Other properties, written into the request as they are (a
  /// compatible server's own).
  @JsonAnyGetter()
  final Map<String, Object?> extra;
}

/// The answer of `POST /embeddings`: a vector per text.
///
/// Spring AI (Java): the OpenAI SDK's `CreateEmbeddingResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiEmbeddingList {
  /// The answer of [data].
  const OpenAiEmbeddingList({this.data = const [], this.model, this.usage});

  /// The vectors, each with the index of its text.
  final List<OpenAiEmbedding> data;

  /// The model that answered.
  final String? model;

  /// The tokens used.
  final OpenAiEmbeddingUsage? usage;
}

/// A vector of the text at [index]: a list of numbers, or a base64 text
/// with `encoding_format: base64`.
///
/// Spring AI (Java): the OpenAI SDK's `Embedding`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiEmbedding {
  /// The vector [embedding] of the text at [index].
  const OpenAiEmbedding({this.index, this.embedding});

  /// The position of the text; some compatible servers leave it out.
  final int? index;

  /// The numbers of the vector, or their bytes in base64.
  final Object? embedding;
}

/// The tokens of an embedding request.
///
/// Spring AI (Java): the OpenAI SDK's `CreateEmbeddingResponse.Usage`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiEmbeddingUsage {
  /// The usage of [promptTokens].
  const OpenAiEmbeddingUsage({this.promptTokens, this.totalTokens});

  /// The texts' tokens.
  final int? promptTokens;

  /// All tokens.
  final int? totalTokens;
}
