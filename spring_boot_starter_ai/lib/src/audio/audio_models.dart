import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart' show Resource;
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';

/// The options of a transcription call; a provider's add their own.
///
/// Spring AI (Java): `AudioTranscriptionOptions` (`getModel()`).
class AudioTranscriptionOptions {
  /// Options with [model].
  const AudioTranscriptionOptions({this.model});

  /// The model, or `null` for the provider's default.
  final String? model;

  /// These options with every value [over] sets.
  AudioTranscriptionOptions mergedWith(AudioTranscriptionOptions? over) =>
      over == null
      ? this
      : AudioTranscriptionOptions(model: over.model ?? model);
}

/// What a transcription model is asked: an audio [audio].
///
/// Spring AI (Java): `AudioTranscriptionPrompt`.
final class AudioTranscriptionPrompt {
  /// The prompt of [audio].
  const AudioTranscriptionPrompt(this.audio, {this.options});

  /// The audio.
  final Resource audio;

  /// The options, or `null`.
  final AudioTranscriptionOptions? options;
}

/// A transcription model's answer.
///
/// Spring AI (Java): `AudioTranscriptionResponse` (`AudioTranscription`).
final class AudioTranscriptionResponse {
  /// The response of [text].
  const AudioTranscriptionResponse(
    this.text, {
    this.metadata = const {},
    this.usage = Usage.empty,
  });

  /// What was said.
  final String text;

  /// The provider's values.
  final Map<String, Object?> metadata;

  /// The tokens used.
  final Usage usage;
}

/// Writes down what an audio says.
///
/// Spring AI (Java): `TranscriptionModel` and
/// `StreamingTranscriptionModel` (`transcribe`, `stream`, which fails
/// unless the provider streams).
abstract class TranscriptionModel {
  /// A model.
  const TranscriptionModel();

  /// The text of [prompt]'s audio.
  Future<AudioTranscriptionResponse> call(AudioTranscriptionPrompt prompt);

  /// The text of [audio].
  Future<String> transcribe(
    Resource audio, [
    AudioTranscriptionOptions? options,
  ]) async =>
      (await call(AudioTranscriptionPrompt(audio, options: options))).text;

  /// The text of [prompt]'s audio as it comes; an [UnsupportedError]
  /// unless the provider streams.
  Stream<AudioTranscriptionResponse> stream(AudioTranscriptionPrompt prompt) =>
      Stream.error(
        UnsupportedError('Streaming transcription is not supported'),
      );

  /// The text of [audio] as it comes.
  Stream<String> streamTranscribe(
    Resource audio, [
    AudioTranscriptionOptions? options,
  ]) => stream(
    AudioTranscriptionPrompt(audio, options: options),
  ).map((response) => response.text);
}

/// The options of a speech call; a provider's add their own.
///
/// Spring AI (Java): `TextToSpeechOptions` (`model`, `voice`, `format`,
/// `speed`).
class TextToSpeechOptions {
  /// The options; `null` leaves a value to the model.
  const TextToSpeechOptions({this.model, this.voice, this.format, this.speed});

  /// The model.
  final String? model;

  /// The voice.
  final String? voice;

  /// The audio format, such as `mp3`.
  final String? format;

  /// How fast, 1 the normal speed.
  final double? speed;

  /// These options with every value [over] sets.
  TextToSpeechOptions mergedWith(TextToSpeechOptions? over) => over == null
      ? this
      : TextToSpeechOptions(
          model: over.model ?? model,
          voice: over.voice ?? voice,
          format: over.format ?? format,
          speed: over.speed ?? speed,
        );
}

/// What a speech model is asked: a [text] to say.
///
/// Spring AI (Java): `TextToSpeechPrompt` (`TextToSpeechMessage`).
final class TextToSpeechPrompt {
  /// The prompt of [text].
  const TextToSpeechPrompt(this.text, {this.options});

  /// What to say.
  final String text;

  /// The options, or `null`.
  final TextToSpeechOptions? options;
}

/// A speech model's answer: the audio's bytes.
///
/// Spring AI (Java): `TextToSpeechResponse` (`Speech`).
final class TextToSpeechResponse {
  /// The response of [speech].
  const TextToSpeechResponse(this.speech, {this.usage = Usage.empty});

  /// The audio.
  final Uint8List speech;

  /// The tokens used.
  final Usage usage;
}

/// Says a text aloud.
///
/// Spring AI (Java): `TextToSpeechModel` and `StreamingTextToSpeechModel`
/// (`call(String)`, `stream`).
abstract class TextToSpeechModel {
  /// A model.
  const TextToSpeechModel();

  /// The audio of [prompt].
  Future<TextToSpeechResponse> call(TextToSpeechPrompt prompt);

  /// The audio of [text].
  Future<Uint8List> speak(String text, [TextToSpeechOptions? options]) async =>
      (await call(TextToSpeechPrompt(text, options: options))).speech;

  /// The audio of [prompt] as it comes; an [UnsupportedError] unless the
  /// provider streams.
  Stream<TextToSpeechResponse> stream(TextToSpeechPrompt prompt) =>
      Stream.error(UnsupportedError('Streaming speech is not supported'));

  /// The model's default options.
  TextToSpeechOptions get options => const TextToSpeechOptions();
}
