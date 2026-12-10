import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of `POST /images/generations`: the images of [prompt].
///
/// Spring AI (Java): the OpenAI SDK's `ImageGenerateParams`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiImageRequest {
  /// The request of [prompt] for [model].
  const OpenAiImageRequest({
    required this.model,
    required this.prompt,
    this.n,
    this.quality,
    this.responseFormat,
    this.size,
    this.style,
    this.user,
    this.background,
    this.moderation,
    this.outputFormat,
    this.outputCompression,
    this.safetyIdentifier,
    this.complexity,
    this.frameCount,
    this.frameDurationMs,
  });

  /// The model, such as `gpt-image-2.6-sunburst`.
  final String model;

  /// What to draw.
  final String prompt;

  /// How many images, 1 to 10.
  final int? n;

  /// `auto`, `low`, `medium`, `high` (and more, by model).
  final String? quality;

  /// `url` or `b64_json`, for the retired models only.
  final String? responseFormat;

  /// `WIDTHxHEIGHT`, or `auto`.
  final String? size;

  /// `vivid` or `natural`, for the retired models only.
  final String? style;

  /// The end user (deprecated by OpenAI for [safetyIdentifier]).
  final String? user;

  /// `transparent`, `opaque` or `auto`.
  final String? background;

  /// `low` or `auto`.
  final String? moderation;

  /// `png`, `webp`, `jpeg`, `gif` or `svg`.
  final String? outputFormat;

  /// The compression of a `webp` or `jpeg` image, 0 to 100.
  final int? outputCompression;

  /// A stable, hashed id of the end user, for OpenAI's abuse checks.
  final String? safetyIdentifier;

  /// How much the model plans the image: `low`, `medium` or `high`.
  final String? complexity;

  /// The frames of a `gif` image, 2 to 16.
  final int? frameCount;

  /// The time of each frame of a `gif` image, in milliseconds.
  final int? frameDurationMs;
}

/// The answer of `POST /images/generations`.
///
/// Spring AI (Java): the OpenAI SDK's `ImagesResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiImagesResponse {
  /// The answer of [data].
  const OpenAiImagesResponse({
    this.created,
    this.data = const [],
    this.usage,
    this.outputFormat,
    this.size,
  });

  /// When the images were made, in seconds since 1970.
  final int? created;

  /// The images.
  final List<OpenAiImage> data;

  /// The tokens used, by the GPT image models.
  final OpenAiImageUsage? usage;

  /// The format of the images.
  final String? outputFormat;

  /// The size of the images.
  final String? size;
}

/// One image: its bytes in base64 or (for the retired models) where it
/// is.
///
/// Spring AI (Java): the OpenAI SDK's `Image`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiImage {
  /// The image.
  const OpenAiImage({this.b64Json, this.url, this.revisedPrompt});

  /// Its bytes in base64.
  final String? b64Json;

  /// Where it is.
  final String? url;

  /// The prompt the model drew, for the models that revise it.
  final String? revisedPrompt;
}

/// The tokens of an image request.
///
/// Spring AI (Java): the OpenAI SDK's `ImagesResponse.Usage`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiImageUsage {
  /// The usage of [inputTokens] and [outputTokens].
  const OpenAiImageUsage({
    this.inputTokens,
    this.outputTokens,
    this.totalTokens,
  });

  /// The prompt's tokens, text and images.
  final int? inputTokens;

  /// The images' tokens.
  final int? outputTokens;

  /// All tokens.
  final int? totalTokens;
}
