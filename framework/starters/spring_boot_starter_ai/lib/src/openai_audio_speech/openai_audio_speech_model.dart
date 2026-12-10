import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/audio/audio_models.dart';
import 'package:spring_boot_starter_ai/src/audio/text_to_speech_model_observation.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_speech/openai_audio_speech_api.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_speech/openai_audio_speech_messages.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The speech model on OpenAI's `/audio/speech` ([OpenAiAudioSpeechApi]),
/// and on every server compatible with it: the text is said in the
/// voice and format of the options (OpenAI's `mp3` when none), its audio
/// the response's bytes. The options' `input`, when set, is said instead
/// of the prompt's text.
///
/// [stream] sends `stream_format: audio` and gives the audio's bytes as
/// they come, a response per chunk: playing can start before the whole
/// audio is made.
///
/// A successful answer of a call without audio (an empty body, or a JSON
/// or text body: an error, or a page that answered in the server's
/// place) is a `NonTransientAiException` that names the call, the status,
/// the content type and the size, never the body.
///
/// A call is tried again by [retryTemplate]; a stream is not. Each call
/// and each listen of a stream is an observation
/// (`gen_ai.client.operation`) of the registry the model is given.
///
/// Spring AI (Java): `OpenAiAudioSpeechModel` (whose SDK client retries by
/// itself, and which reads an empty body as empty audio; here the
/// starter's `retryTemplate`).
final class OpenAiAudioSpeechModel extends TextToSpeechModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  OpenAiAudioSpeechModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    TextToSpeechModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = TextToSpeechModelObservations(
         AiProvider.openai.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  final OpenAiAudioSpeechApi _api;

  /// The options a prompt's own options are merged over.
  final OpenAiAudioSpeechOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final TextToSpeechModelObservations _observations;

  @override
  OpenAiAudioSpeechOptions get options => defaultOptions;

  @override
  Future<TextToSpeechResponse> call(TextToSpeechPrompt prompt) {
    final said = _said(prompt);
    return _observations.call(said, () async {
      final body = request(said);
      final audio = await RetryUtils.execute(retryTemplate, () async {
        final answer = SuccessfulAnswer(
          'The OpenAI speech',
          await _api.speech(body),
        );
        return switch (answer.entity.body) {
          final audio?
              when audio.isNotEmpty && !answer.isJson && !answer.isText =>
            audio,
          _ => throw answer.lacking('audio'),
        };
      });
      return TextToSpeechResponse(audio);
    });
  }

  @override
  Stream<TextToSpeechResponse> stream(TextToSpeechPrompt prompt) {
    final said = _said(prompt);
    return _observations.stream(
      said,
      () => _api
          .streamSpeech(request(said, streamFormat: 'audio'))
          .map(
            (chunk) => TextToSpeechResponse(
              chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
            ),
          ),
    );
  }

  /// The request of [prompt], whose options are those the call runs
  /// with.
  OpenAiSpeechRequest request(
    TextToSpeechPrompt prompt, {
    String? streamFormat,
  }) {
    final options = defaultOptions.mergedWith(prompt.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No OpenAI speech model: set spring.ai.openai.audio.speech.model '
        "(such as gpt-4o-mini-tts) or the prompt's model option",
      );
    }
    final voice = options.voice;
    if (voice == null || voice.isEmpty) {
      throw StateError(
        'No OpenAI voice: set spring.ai.openai.audio.speech.voice (such '
        "as alloy) or the prompt's voice option",
      );
    }
    if (prompt.text.trim().isEmpty) {
      throw ArgumentError.value(prompt.text, 'text', 'is empty');
    }
    return OpenAiSpeechRequest(
      model: model,
      input: prompt.text,
      voice: voice,
      instructions: switch (options.instructions) {
        final instructions? when instructions.trim().isNotEmpty => instructions,
        _ => null,
      },
      responseFormat: options.format?.toLowerCase(),
      speed: options.speed,
      streamFormat: streamFormat,
    );
  }

  // The prompt the model says: the options' input, else the prompt's
  // text, with the options merged.
  TextToSpeechPrompt _said(TextToSpeechPrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    return TextToSpeechPrompt(
      switch (options.input) {
        final input? when input.trim().isNotEmpty => input,
        _ => prompt.text,
      },
      options: options,
    );
  }
}

/// The options of OpenAI's speech model: the model, the voice, the
/// format (`mp3`, `opus`, `aac`, `flac`, `wav`, `pcm`), the speed, how to
/// say the text (`instructions`), and a text said instead of the
/// prompt's (`input`).
///
/// Spring AI (Java): `OpenAiAudioSpeechOptions` (its connection settings
/// are `spring.ai.openai.audio.speech.*` here, not options; the format
/// and speed have no defaults of their own: OpenAI's apply).
class OpenAiAudioSpeechOptions extends TextToSpeechOptions {
  /// Options with these values; `null` leaves a value to the model.
  const OpenAiAudioSpeechOptions({
    super.model,
    super.voice,
    super.format,
    super.speed,
    this.instructions,
    this.input,
  });

  /// How to say the text (not for `tts-1` and `tts-1-hd`).
  final String? instructions;

  /// A text said instead of the prompt's.
  final String? input;

  @override
  OpenAiAudioSpeechOptions mergedWith(TextToSpeechOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is OpenAiAudioSpeechOptions ? over : null;
    return OpenAiAudioSpeechOptions(
      model: over.model ?? model,
      voice: over.voice ?? voice,
      format: over.format ?? format,
      speed: over.speed ?? speed,
      instructions: own?.instructions ?? instructions,
      input: own?.input ?? input,
    );
  }
}
