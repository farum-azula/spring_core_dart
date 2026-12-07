import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/google_genai_image/google_genai_image_model.dart';

/// The `spring.ai.google.genai.image.*` properties: the connection of the
/// image model (`spring.ai.google.genai.base-url` and `api-key` when not
/// set) and its settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       image: google-genai
///     google:
///       genai:
///         api-key: ${GEMINI_API_KEY}
///         image:
///           model: gemini-3.1-flash-image
///           aspect-ratio: '16:9'
/// ```
///
/// Only the Gemini API with an API key: Vertex AI is not possible yet.
///
/// Spring AI (Java): `GoogleGenAiImageConnectionProperties` and
/// `GoogleGenAiImageProperties` (`spring.ai.google.genai.image.*`; the
/// model is required here, where Spring AI defaults to
/// `gemini-2.5-flash-image`).
@ConfigurationProperties('spring.ai.google.genai.image')
class GoogleGenAiImageProperties {
  /// Where the Gemini API is, with its version: the path
  /// `/models/{model}:generateContent` is added to it. Default:
  /// `spring.ai.google.genai.base-url`, else
  /// `https://generativelanguage.googleapis.com/v1beta`.
  String? baseUrl;

  /// The API key, sent as `x-goog-api-key`. Default:
  /// `spring.ai.google.genai.api-key`, else none.
  String? apiKey;

  /// The model, such as `gemini-3.1-flash-image`. Required: no default
  /// model.
  String? model;

  /// How many images, sent as the candidate count. Default: none (the
  /// model's, 1).
  int? n;

  /// The aspect ratio, such as `1:1`, `3:4`, `4:3`, `9:16` or `16:9`.
  /// Default: none (the model's).
  String? aspectRatio;

  /// The seed of the sampling. Default: none.
  int? seed;

  /// What the safety filter blocks, for the four harm categories:
  /// `block-low-and-above`, `block-medium-and-above`, `block-only-high`
  /// or `block-none`. Default: none (Google's filters).
  GoogleGenAiImageSafetyFilterLevel? safetyFilterLevel;

  /// Whether people may be drawn: `dont-allow`, `allow-adult` or
  /// `allow-all`. Default: none (the model's).
  GoogleGenAiImagePersonGeneration? personGeneration;

  /// The media type of the images, such as `image/jpeg`. Default: none
  /// (the model's).
  String? outputMimeType;

  /// The compression of a JPEG image, 0 to 100. Default: none.
  int? outputCompressionQuality;

  /// The labels billing reports are split by. Default: none.
  Map<String, String> labels = {};

  /// The size of the largest side, such as `1K` or `2K`. Default: none
  /// (the model's).
  String? imageSize;

  /// How random the sampling is. Default: none (the model's).
  double? temperature;

  /// The cumulative probability of the tokens sampled from. Default:
  /// none (the model's).
  double? topP;

  /// How many of the likeliest tokens are sampled from. Default: none
  /// (the model's).
  double? topK;

  /// The most tokens of an answer. Default: none (the model's).
  int? maxOutputTokens;

  /// The image model's default options of these properties.
  GoogleGenAiImageOptions toOptions() => GoogleGenAiImageOptions(
    model: model,
    n: n,
    aspectRatio: aspectRatio,
    seed: seed,
    safetyFilterLevel: safetyFilterLevel,
    personGeneration: personGeneration,
    outputMimeType: outputMimeType,
    outputCompressionQuality: outputCompressionQuality,
    labels: labels.isEmpty ? null : labels,
    imageSize: imageSize,
    temperature: temperature,
    topP: topP,
    topK: topK,
    maxOutputTokens: maxOutputTokens,
  );
}
