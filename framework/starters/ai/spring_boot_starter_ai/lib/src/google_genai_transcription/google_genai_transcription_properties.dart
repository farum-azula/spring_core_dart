import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/google_genai_transcription/google_genai_transcription_model.dart';

/// The `spring.ai.google.genai.transcription.*` properties: the
/// connection of the transcription model (`spring.ai.google.genai.base-url`
/// and `api-key` when not set) and its settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       audio:
///         transcription: google-genai
///     google:
///       genai:
///         api-key: ${GEMINI_API_KEY}
///         transcription:
///           model: gemini-3.5-transcribe
///           language: en-US
/// ```
///
/// Only the Gemini API with an API key: Vertex AI is not possible yet.
///
/// Spring AI (Java): `GoogleGenAiTranscriptionConnectionProperties` and
/// `GoogleGenAiTranscriptionProperties` (both
/// `spring.ai.google.genai.transcription.*`; the model is required here,
/// where Spring AI defaults to `gemini-3.5-transcribe`).
@ConfigurationProperties('spring.ai.google.genai.transcription')
class GoogleGenAiTranscriptionProperties {
  /// Where the Gemini API is, with its version: the path
  /// `/models/{model}:generateContent` is added to it. Default:
  /// `spring.ai.google.genai.base-url`, else
  /// `https://generativelanguage.googleapis.com/v1beta`.
  String? baseUrl;

  /// The API key, sent as `x-goog-api-key`. Default:
  /// `spring.ai.google.genai.api-key`, else none.
  String? apiKey;

  /// The model, such as `gemini-3.5-transcribe`. Required: no default
  /// model.
  String? model;

  /// The instruction sent with the audio. Default: none
  /// (`Transcribe the audio.`).
  String? prompt;

  /// The audio's language, such as `en-US`, said in the instruction.
  /// Default: none.
  String? language;

  /// How random the sampling is. Default: none (the model's).
  double? temperature;

  /// The cumulative probability of the tokens sampled from. Default:
  /// none (the model's).
  double? topP;

  /// How many of the likeliest tokens are sampled from. Default: none
  /// (the model's).
  double? topK;

  /// How many transcriptions; the first one is the answer. Default: none
  /// (1).
  int? candidateCount;

  /// The most tokens of the transcription. Default: none (the model's).
  int? maxOutputTokens;

  /// Texts that end the transcription. Default: none.
  List<String> stopSequences = [];

  /// The media type of the answer, such as `text/plain`. Default: none.
  String? responseMimeType;

  /// The penalty of a token already in the transcription. Default: none.
  double? presencePenalty;

  /// The penalty of a token by how often it is in the transcription.
  /// Default: none.
  double? frequencyPenalty;

  /// The seed of the sampling. Default: none.
  int? seed;

  /// The transcription model's default options of these properties.
  GoogleGenAiAudioTranscriptionOptions toOptions() =>
      GoogleGenAiAudioTranscriptionOptions(
        model: model,
        prompt: prompt,
        language: language,
        temperature: temperature,
        topP: topP,
        topK: topK,
        candidateCount: candidateCount,
        maxOutputTokens: maxOutputTokens,
        stopSequences: stopSequences.isEmpty ? null : stopSequences,
        responseMimeType: responseMimeType,
        presencePenalty: presencePenalty,
        frequencyPenalty: frequencyPenalty,
        seed: seed,
      );
}
