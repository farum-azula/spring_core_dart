import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of `POST /audio/speech`: the audio of [input].
///
/// Spring AI (Java): the OpenAI SDK's `SpeechCreateParams`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiSpeechRequest {
  /// The request of [input] for [model] in [voice].
  const OpenAiSpeechRequest({
    required this.model,
    required this.input,
    required this.voice,
    this.instructions,
    this.responseFormat,
    this.speed,
    this.streamFormat,
  });

  /// The model, such as `gpt-4o-mini-tts`.
  final String model;

  /// What to say, at most 4096 characters.
  final String input;

  /// The voice, such as `alloy` or `marin`.
  final String voice;

  /// How to say it (not for `tts-1` and `tts-1-hd`).
  final String? instructions;

  /// `mp3`, `opus`, `aac`, `flac`, `wav` or `pcm`.
  final String? responseFormat;

  /// How fast, 0.25 to 4.
  final double? speed;

  /// `audio` (the bytes as they come) or `sse`.
  final String? streamFormat;
}
