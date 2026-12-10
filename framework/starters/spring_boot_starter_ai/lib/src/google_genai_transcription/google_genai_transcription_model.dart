import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, Resource, RetryTemplate;
import 'package:spring_boot_starter_ai/src/audio/audio_models.dart';
import 'package:spring_boot_starter_ai/src/audio/transcription_model_observation.dart';
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_mapping.dart';
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_messages.dart';
import 'package:spring_boot_starter_ai/src/google_genai_transcription/google_genai_transcription_api.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The transcription model on the Gemini API's `generateContent`
/// ([GoogleGenAiTranscriptionApi]), with the Gemini transcription models
/// (such as `gemini-3.5-transcribe`): the audio is sent inline, of the
/// media type of its file name's extension (`audio/<extension>`, else
/// `audio/wav`), followed by the instruction (the options' prompt, else
/// `Transcribe the audio.`, and the audio's language when set); the
/// answer's text is the transcription.
///
/// The response's metadata has the `modelVersion` that answered; its
/// usage the tokens. [stream] gives the whole text as one response, as
/// in Spring AI.
///
/// A prompt Google blocked (`promptFeedback.blockReason`, no candidates)
/// is an empty text, as Spring AI reads it (Google's SDK's `text()` is
/// `null`); a successful answer without `candidates` for any other reason
/// (an error in their place among them) is a `NonTransientAiException`
/// that names the call, the status, the content type and the size, never
/// the body.
///
/// A call is tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`) in the registry the model is given.
///
/// Spring AI (Java): `GoogleGenAiTranscriptionModel` (through Google's
/// SDK; here the Gemini API over HTTP, Vertex AI not possible yet).
final class GoogleGenAiTranscriptionModel extends TranscriptionModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  GoogleGenAiTranscriptionModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    TranscriptionModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = TranscriptionModelObservations(
         AiProvider.googleGenAi.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  /// The instruction sent with the audio when the options give no
  /// prompt.
  ///
  /// Spring AI (Java):
  /// `GoogleGenAiAudioTranscriptionOptions.DEFAULT_TRANSCRIPTION_PROMPT`.
  static const defaultTranscriptionPrompt = 'Transcribe the audio.';

  /// The media type of an audio whose file name has no extension.
  static const defaultAudioMimeType = 'audio/wav';

  final GoogleGenAiTranscriptionApi _api;

  /// The options a prompt's own options are merged over.
  final GoogleGenAiAudioTranscriptionOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final TranscriptionModelObservations _observations;

  @override
  Future<AudioTranscriptionResponse> call(AudioTranscriptionPrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    return _observations.call(prompt, options, () async {
      final body = await request(prompt);
      final model = geminiModelPath(options.model!);
      final response = await RetryUtils.execute(
        retryTemplate,
        () async => geminiAnswer(
          await _api.generateContent(model, body),
          'The Gemini transcription',
        ),
      );
      return AudioTranscriptionResponse(
        geminiText(response) ?? '',
        metadata: {'modelVersion': ?response.modelVersion},
        usage: geminiUsage(response.usageMetadata),
      );
    });
  }

  /// The whole text of [prompt]'s audio as one response.
  @override
  Stream<AudioTranscriptionResponse> stream(AudioTranscriptionPrompt prompt) =>
      Stream.fromFuture(call(prompt));

  /// The request of [prompt], the default options under its own, with the
  /// audio read. A [StateError] without a model.
  Future<GeminiGenerateContentRequest> request(
    AudioTranscriptionPrompt prompt,
  ) async {
    final options = defaultOptions.mergedWith(prompt.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No Google GenAI transcription model: set '
        'spring.ai.google.genai.transcription.model (such as '
        "gemini-3.5-transcribe) or the prompt's model option",
      );
    }
    final audio = await prompt.audio.readAsBytes();
    return GeminiGenerateContentRequest(
      contents: [
        GeminiContent(
          role: 'user',
          parts: [
            GeminiPart(
              inlineData: GeminiBlob(
                mimeType: mimeTypeOf(prompt.audio),
                data: base64Encode(audio),
              ),
            ),
            GeminiPart.text(_instruction(options)),
          ],
        ),
      ],
      generationConfig: _config(options),
    );
  }

  /// The media type of [audio]: `audio/` and its file name's extension
  /// (lower case), else `audio/wav`.
  static String mimeTypeOf(Resource audio) {
    final name = audio.filename ?? '';
    final dot = name.lastIndexOf('.');
    return dot >= 0 && dot < name.length - 1
        ? 'audio/${name.substring(dot + 1).toLowerCase()}'
        : defaultAudioMimeType;
  }

  static String _instruction(GoogleGenAiAudioTranscriptionOptions options) {
    final prompt = switch (options.prompt) {
      final text? when text.trim().isNotEmpty => text,
      _ => defaultTranscriptionPrompt,
    };
    return switch (options.language) {
      final language? when language.trim().isNotEmpty =>
        '$prompt The audio language is $language.',
      _ => prompt,
    };
  }

  static GeminiGenerationConfig? _config(
    GoogleGenAiAudioTranscriptionOptions options,
  ) {
    final config = GeminiGenerationConfig(
      temperature: options.temperature,
      topP: options.topP,
      topK: options.topK,
      candidateCount: options.candidateCount,
      maxOutputTokens: options.maxOutputTokens,
      stopSequences: options.stopSequences,
      responseMimeType: options.responseMimeType,
      presencePenalty: options.presencePenalty,
      frequencyPenalty: options.frequencyPenalty,
      seed: options.seed,
    );
    return config.temperature == null &&
            config.topP == null &&
            config.topK == null &&
            config.candidateCount == null &&
            config.maxOutputTokens == null &&
            config.stopSequences == null &&
            config.responseMimeType == null &&
            config.presencePenalty == null &&
            config.frequencyPenalty == null &&
            config.seed == null
        ? null
        : config;
  }
}

/// The options of Google GenAI's transcription model: the model, the
/// instruction sent with the audio, the audio's language (said in the
/// instruction), and the sampling of the answer.
///
/// ```dart
/// Future<String> transcribeNote(
///   TranscriptionModel transcriptions,
///   Resource voiceNote,
/// ) => transcriptions.transcribe(
///   voiceNote,
///   const GoogleGenAiAudioTranscriptionOptions(language: 'en-US'),
/// );
/// ```
///
/// Spring AI (Java): `GoogleGenAiAudioTranscriptionOptions` (no default
/// model here: Spring AI's is `gemini-3.5-transcribe`).
class GoogleGenAiAudioTranscriptionOptions extends AudioTranscriptionOptions {
  /// Options with these values; `null` leaves a value to the model.
  const GoogleGenAiAudioTranscriptionOptions({
    super.model,
    this.prompt,
    this.language,
    this.temperature,
    this.topP,
    this.topK,
    this.candidateCount,
    this.maxOutputTokens,
    this.stopSequences,
    this.responseMimeType,
    this.presencePenalty,
    this.frequencyPenalty,
    this.seed,
  });

  /// The instruction sent with the audio (its format, its vocabulary),
  /// instead of `Transcribe the audio.`.
  final String? prompt;

  /// The audio's language, such as `en-US`, said in the instruction.
  final String? language;

  /// How random the sampling is.
  final double? temperature;

  /// The cumulative probability of the tokens sampled from.
  final double? topP;

  /// How many of the likeliest tokens are sampled from.
  final double? topK;

  /// How many transcriptions; the first one is the answer.
  final int? candidateCount;

  /// The most tokens of the transcription.
  final int? maxOutputTokens;

  /// Texts that end the transcription.
  final List<String>? stopSequences;

  /// The media type of the answer, such as `text/plain`.
  final String? responseMimeType;

  /// The penalty of a token already in the transcription.
  final double? presencePenalty;

  /// The penalty of a token by how often it is in the transcription.
  final double? frequencyPenalty;

  /// The seed of the sampling.
  final int? seed;

  @override
  GoogleGenAiAudioTranscriptionOptions mergedWith(
    AudioTranscriptionOptions? over,
  ) {
    if (over == null) {
      return this;
    }
    final own = over is GoogleGenAiAudioTranscriptionOptions ? over : null;
    return GoogleGenAiAudioTranscriptionOptions(
      model: over.model ?? model,
      prompt: own?.prompt ?? prompt,
      language: own?.language ?? language,
      temperature: own?.temperature ?? temperature,
      topP: own?.topP ?? topP,
      topK: own?.topK ?? topK,
      candidateCount: own?.candidateCount ?? candidateCount,
      maxOutputTokens: own?.maxOutputTokens ?? maxOutputTokens,
      stopSequences: own?.stopSequences ?? stopSequences,
      responseMimeType: own?.responseMimeType ?? responseMimeType,
      presencePenalty: own?.presencePenalty ?? presencePenalty,
      frequencyPenalty: own?.frequencyPenalty ?? frequencyPenalty,
      seed: own?.seed ?? seed,
    );
  }
}
