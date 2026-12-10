import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_mapping.dart';
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_messages.dart';
import 'package:spring_boot_starter_ai/src/google_genai_image/google_genai_image_api.dart';
import 'package:spring_boot_starter_ai/src/image/image_model.dart';
import 'package:spring_boot_starter_ai/src/image/image_model_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The image model on the Gemini API's `generateContent`
/// ([GoogleGenAiImageApi]), with the Gemini image models (such as
/// `gemini-3.1-flash-image`): each message of the prompt is a user
/// content of its text and its images (bytes or an address), the answer
/// asked for in `TEXT` and `IMAGE`.
///
/// Each image of each candidate comes back as its bytes in base64
/// (`Image.b64Json`), with its `mimeType` and the candidate's
/// `raiFilteredReason` (its finish message, else its finish reason) in
/// its metadata. The response's metadata has the `model` that answered
/// and the `text` the model gave with (or instead of) the images, such as
/// why it refused; no image is no error, as in Spring AI, and neither is
/// a prompt Google blocked (`promptFeedback.blockReason`, no candidates):
/// a response without images. A successful answer without `candidates`
/// for any other reason (an error in their place among them) is a
/// `NonTransientAiException` that names the call, the status, the
/// content type and the size, never the body.
///
/// A call is tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`) in the registry the model is given.
///
/// Spring AI (Java): `GoogleGenAiImageModel` (through Google's SDK; here
/// the Gemini API over HTTP, Vertex AI not possible yet).
final class GoogleGenAiImageModel implements ImageModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  GoogleGenAiImageModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    ImageModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = ImageModelObservations(
         AiProvider.googleGenAi.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  final GoogleGenAiImageApi _api;

  /// The options a prompt's own options are merged over.
  final GoogleGenAiImageOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final ImageModelObservations _observations;

  @override
  Future<ImageResponse> call(ImagePrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    return _observations.call(prompt, options, () async {
      final body = request(prompt, options);
      final model = geminiModelPath(options.model!);
      final response = await RetryUtils.execute(
        retryTemplate,
        () async => geminiAnswer(
          await _api.generateContent(model, body),
          'The Gemini image generation',
        ),
      );
      return _response(response);
    });
  }

  /// The request of [prompt] with [options], the default options under
  /// the prompt's own. A [StateError] without a model, an [ArgumentError]
  /// when no message has a text or an image.
  GeminiGenerateContentRequest request(
    ImagePrompt prompt,
    GoogleGenAiImageOptions options,
  ) {
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No Google GenAI image model: set '
        'spring.ai.google.genai.image.model (such as '
        "gemini-3.1-flash-image) or the prompt's model option",
      );
    }
    final contents = [
      for (final message in prompt.messages)
        if (_parts(message) case final parts when parts.isNotEmpty)
          GeminiContent(role: 'user', parts: parts),
    ];
    if (contents.isEmpty) {
      throw ArgumentError.value(
        prompt,
        'prompt',
        'must contain at least one non-empty message',
      );
    }
    final labels = options.labels;
    return GeminiGenerateContentRequest(
      contents: contents,
      generationConfig: GeminiGenerationConfig(
        responseModalities: const ['TEXT', 'IMAGE'],
        candidateCount: options.n,
        seed: options.seed,
        temperature: options.temperature,
        topP: options.topP,
        topK: options.topK,
        maxOutputTokens: options.maxOutputTokens,
        imageConfig: _imageConfig(options),
      ),
      safetySettings: switch (options.safetyFilterLevel) {
        null ||
        GoogleGenAiImageSafetyFilterLevel.safetyFilterLevelUnspecified => null,
        final level => [
          for (final category in _harmCategories)
            GeminiSafetySetting(category: category, threshold: level.value),
        ],
      },
      labels: labels == null || labels.isEmpty ? null : labels,
    );
  }

  static const _harmCategories = [
    'HARM_CATEGORY_HARASSMENT',
    'HARM_CATEGORY_HATE_SPEECH',
    'HARM_CATEGORY_SEXUALLY_EXPLICIT',
    'HARM_CATEGORY_DANGEROUS_CONTENT',
  ];

  static List<GeminiPart> _parts(ImageMessage message) => [
    if (message.text.isNotEmpty) GeminiPart.text(message.text),
    for (final media in message.media) geminiMediaPart(media),
  ];

  static GeminiImageConfig? _imageConfig(GoogleGenAiImageOptions options) {
    final config = GeminiImageConfig(
      aspectRatio: _text(options.aspectRatio),
      imageSize: _text(options.imageSize),
      personGeneration: switch (options.personGeneration) {
        null ||
        GoogleGenAiImagePersonGeneration.personGenerationUnspecified => null,
        final people => people.value,
      },
      outputMimeType: _text(options.outputMimeType),
      outputCompressionQuality: options.outputCompressionQuality,
    );
    return config.aspectRatio == null &&
            config.imageSize == null &&
            config.personGeneration == null &&
            config.outputMimeType == null &&
            config.outputCompressionQuality == null
        ? null
        : config;
  }

  static String? _text(String? value) =>
      value == null || value.trim().isEmpty ? null : value;

  static ImageResponse _response(GeminiGenerateContentResponse response) {
    final candidates = response.candidates ?? const <GeminiCandidate>[];
    final texts = [
      for (final candidate in candidates)
        for (final part in candidate.content?.parts ?? const <GeminiPart>[])
          if (part.inlineData == null) ?part.text,
    ];
    return ImageResponse(
      [
        for (final candidate in candidates)
          for (final part in candidate.content?.parts ?? const <GeminiPart>[])
            if (part.inlineData case final blob?)
              ImageGeneration(
                Image(b64Json: blob.data),
                metadata: {
                  'raiFilteredReason':
                      ?(candidate.finishMessage ?? candidate.finishReason),
                  'mimeType': ?blob.mimeType,
                },
              ),
      ],
      usage: geminiUsage(response.usageMetadata),
      metadata: {
        'model': ?response.modelVersion,
        if (texts.isNotEmpty) 'text': texts.join('\n'),
      },
    );
  }
}

/// The options of Google GenAI's image model: how many images (sent as
/// the candidate count), the model, the aspect ratio and size, the seed,
/// the safety filter, whether people may be drawn, the format and
/// compression of the images, the billing labels, and the sampling.
///
/// The width and height are not sent (as in Spring AI): the aspect ratio
/// and the image size say the size. The Gemini API documents only the
/// aspect ratio and the size in `imageConfig`: Google's SDK sends
/// [personGeneration], [outputMimeType], [outputCompressionQuality] and
/// [labels] for Vertex AI, and the Gemini API may refuse them; each is
/// sent only when set.
///
/// ```dart
/// Future<ImageResponse> drawCover(ImageModel images) => images.call(
///   ImagePrompt.text(
///     'A book cover: a lighthouse at dawn',
///     options: const GoogleGenAiImageOptions(aspectRatio: '3:4'),
///   ),
/// );
/// ```
///
/// Spring AI (Java): `GoogleGenAiImageOptions` (a prompt's options of
/// another kind leave the Google GenAI defaults, where Spring AI drops
/// them).
class GoogleGenAiImageOptions extends ImageOptions {
  /// Options with these values; `null` leaves a value to the model.
  const GoogleGenAiImageOptions({
    super.n,
    super.model,
    this.aspectRatio,
    this.seed,
    this.safetyFilterLevel,
    this.personGeneration,
    this.outputMimeType,
    this.outputCompressionQuality,
    this.labels,
    this.imageSize,
    this.temperature,
    this.topP,
    this.topK,
    this.maxOutputTokens,
  });

  /// The aspect ratio, such as `1:1`, `3:4`, `4:3`, `9:16` or `16:9`.
  final String? aspectRatio;

  /// The seed of the sampling.
  final int? seed;

  /// What the safety filter blocks, sent for the four harm categories.
  final GoogleGenAiImageSafetyFilterLevel? safetyFilterLevel;

  /// Whether people may be drawn.
  final GoogleGenAiImagePersonGeneration? personGeneration;

  /// The media type of the images, such as `image/png` or `image/jpeg`.
  final String? outputMimeType;

  /// The compression of a JPEG image, 0 to 100.
  final int? outputCompressionQuality;

  /// The labels billing reports are split by.
  final Map<String, String>? labels;

  /// The size of the largest side, such as `1K` or `2K`.
  final String? imageSize;

  /// How random the sampling is.
  final double? temperature;

  /// The cumulative probability of the tokens sampled from.
  final double? topP;

  /// How many of the likeliest tokens are sampled from.
  final double? topK;

  /// The most tokens of an answer.
  final int? maxOutputTokens;

  /// The media type of the images ([outputMimeType]), as Spring AI says
  /// it.
  @override
  String? get responseFormat => outputMimeType;

  @override
  GoogleGenAiImageOptions mergedWith(ImageOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is GoogleGenAiImageOptions ? over : null;
    return GoogleGenAiImageOptions(
      n: over.n ?? n,
      model: over.model ?? model,
      aspectRatio: own?.aspectRatio ?? aspectRatio,
      seed: own?.seed ?? seed,
      safetyFilterLevel: own?.safetyFilterLevel ?? safetyFilterLevel,
      personGeneration: own?.personGeneration ?? personGeneration,
      outputMimeType: own?.outputMimeType ?? outputMimeType,
      outputCompressionQuality:
          own?.outputCompressionQuality ?? outputCompressionQuality,
      labels: own?.labels ?? labels,
      imageSize: own?.imageSize ?? imageSize,
      temperature: own?.temperature ?? temperature,
      topP: own?.topP ?? topP,
      topK: own?.topK ?? topK,
      maxOutputTokens: own?.maxOutputTokens ?? maxOutputTokens,
    );
  }
}

/// What the safety filter of the image model blocks.
///
/// Spring AI (Java): `GoogleGenAiImageOptions.SafetyFilterLevel`.
enum GoogleGenAiImageSafetyFilterLevel {
  /// Content of a low probability of harm and above.
  blockLowAndAbove('BLOCK_LOW_AND_ABOVE'),

  /// Content of a medium probability of harm and above.
  blockMediumAndAbove('BLOCK_MEDIUM_AND_ABOVE'),

  /// Content of a high probability of harm only.
  blockOnlyHigh('BLOCK_ONLY_HIGH'),

  /// No content.
  blockNone('BLOCK_NONE'),

  /// No level: no safety settings are sent.
  safetyFilterLevelUnspecified('SAFETY_FILTER_LEVEL_UNSPECIFIED');

  GoogleGenAiImageSafetyFilterLevel(this.value);

  /// The API's name of the level.
  final String value;
}

/// Whether the image model may draw people.
///
/// Spring AI (Java): `GoogleGenAiImageOptions.PersonGeneration`.
enum GoogleGenAiImagePersonGeneration {
  /// No people.
  dontAllow('DONT_ALLOW'),

  /// Adults only.
  allowAdult('ALLOW_ADULT'),

  /// Adults and children.
  allowAll('ALLOW_ALL'),

  /// No choice: nothing is sent.
  personGenerationUnspecified('PERSON_GENERATION_UNSPECIFIED');

  GoogleGenAiImagePersonGeneration(this.value);

  /// The API's name of the choice.
  final String value;
}
