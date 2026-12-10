import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/image/image_model.dart';
import 'package:spring_boot_starter_ai/src/image/image_model_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/openai_image/openai_image_api.dart';
import 'package:spring_boot_starter_ai/src/openai_image/openai_image_messages.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The image model on OpenAI's `/images/generations` ([OpenAiImageApi]),
/// and on every server compatible with it. The prompt is the text of the
/// prompt's first message (OpenAI takes one). Each image comes back as
/// its bytes in base64 (`Image.b64Json`, what the GPT image models give)
/// or where it is (`Image.url`, the retired models'), with the revised
/// prompt as `revisedPrompt` of its metadata.
///
/// A call is tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`) in the registry the model is given.
///
/// Spring AI (Java): `OpenAiImageModel` (whose SDK client retries by
/// itself; here the starter's `retryTemplate`, as the other providers').
final class OpenAiImageModel implements ImageModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  OpenAiImageModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ImageModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = ImageModelObservations(
         AiProvider.openai.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  final OpenAiImageApi _api;

  /// The options a prompt's own options are merged over.
  final OpenAiImageOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final ImageModelObservations _observations;

  @override
  Future<ImageResponse> call(ImagePrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    return _observations.call(prompt, options, () async {
      final response = await RetryUtils.execute(
        retryTemplate,
        () => _api.generations(request(prompt, options)),
      );
      return _response(response);
    });
  }

  /// The request of [prompt] with [options], the default options under
  /// the prompt's own.
  OpenAiImageRequest request(ImagePrompt prompt, OpenAiImageOptions options) {
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No OpenAI image model: set spring.ai.openai.image.model (such as '
        "gpt-image-2.6-sunburst) or the prompt's model option",
      );
    }
    if (prompt.messages.isEmpty) {
      throw ArgumentError.value(prompt, 'prompt', 'has no instructions');
    }
    return OpenAiImageRequest(
      model: model,
      prompt: prompt.messages.first.text,
      n: options.n,
      quality: options.quality?.toLowerCase(),
      responseFormat: options.responseFormat?.toLowerCase(),
      size: options.effectiveSize,
      style: options.style?.toLowerCase(),
      user: options.user,
      background: options.background,
      moderation: options.moderation,
      outputFormat: options.outputFormat,
      outputCompression: options.outputCompression,
      safetyIdentifier: options.safetyIdentifier,
      complexity: options.complexity,
      frameCount: options.frameCount,
      frameDurationMs: options.frameDurationMs,
    );
  }

  static ImageResponse _response(OpenAiImagesResponse response) {
    if (response.data.isEmpty) {
      throw StateError('Image generation failed: no image returned');
    }
    return ImageResponse(
      [
        for (final image in response.data)
          ImageGeneration(
            switch (image) {
              OpenAiImage(:final url?) => Image(url: url),
              OpenAiImage(:final b64Json?) => Image(b64Json: b64Json),
              _ => throw StateError(
                'Image generation failed: image entry missing url and '
                'b64_json',
              ),
            },
            metadata: {'revisedPrompt': ?image.revisedPrompt},
          ),
      ],
      created: switch (response.created) {
        final seconds? => DateTime.fromMillisecondsSinceEpoch(
          seconds * 1000,
          isUtc: true,
        ),
        null => null,
      },
      usage: switch (response.usage) {
        final usage? => Usage(
          promptTokens: usage.inputTokens ?? 0,
          completionTokens: usage.outputTokens ?? 0,
          totalTokens: usage.totalTokens,
          nativeUsage: usage,
        ),
        null => Usage.empty,
      },
    );
  }
}

/// The options of OpenAI's image model: Spring AI's (how many images,
/// the model, the size as width and height or as `size`, the quality, the
/// format and style of the retired models, the end user) and those of
/// OpenAI's current API (background, moderation, output format and
/// compression, safety identifier, complexity, GIF frames).
///
/// Spring AI (Java): `OpenAiImageOptions` (its connection settings are
/// `spring.ai.openai.image.*` here, not options).
class OpenAiImageOptions extends ImageOptions {
  /// Options with these values; `null` leaves a value to the model.
  const OpenAiImageOptions({
    super.n,
    super.model,
    super.width,
    super.height,
    super.responseFormat,
    super.style,
    this.quality,
    this.size,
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

  /// `auto`, `low`, `medium`, `high`, `xhigh`, `max` (by model), or
  /// `standard` and `hd` of the retired models.
  final String? quality;

  /// `WIDTHxHEIGHT` (such as `1536x1024`) or `auto`; without it, the
  /// width and height.
  final String? size;

  /// The end user (deprecated by OpenAI for [safetyIdentifier]).
  final String? user;

  /// `transparent`, `opaque` or `auto`.
  final String? background;

  /// How strict the filtering is: `low` or `auto`.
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

  /// The size sent: [size], else `WIDTHxHEIGHT` of the width and height.
  String? get effectiveSize => size ?? _dimensions;

  String? get _dimensions => switch ((width, height)) {
    (final w?, final h?) => '${w}x$h',
    _ => null,
  };

  @override
  OpenAiImageOptions mergedWith(ImageOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is OpenAiImageOptions ? over : null;
    return OpenAiImageOptions(
      n: over.n ?? n,
      model: over.model ?? model,
      width: over.width ?? width,
      height: over.height ?? height,
      responseFormat: over.responseFormat ?? responseFormat,
      style: over.style ?? style,
      quality: own?.quality ?? quality,
      size:
          own?.size ??
          (over.width != null && over.height != null ? null : size),
      user: own?.user ?? user,
      background: own?.background ?? background,
      moderation: own?.moderation ?? moderation,
      outputFormat: own?.outputFormat ?? outputFormat,
      outputCompression: own?.outputCompression ?? outputCompression,
      safetyIdentifier: own?.safetyIdentifier ?? safetyIdentifier,
      complexity: own?.complexity ?? complexity,
      frameCount: own?.frameCount ?? frameCount,
      frameDurationMs: own?.frameDurationMs ?? frameDurationMs,
    );
  }
}
