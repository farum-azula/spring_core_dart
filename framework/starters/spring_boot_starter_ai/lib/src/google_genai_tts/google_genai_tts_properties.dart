import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/google_genai_tts/google_genai_tts_model.dart';

/// The `spring.ai.google.genai.tts.*` properties: the connection of the
/// speech model (`spring.ai.google.genai.base-url` and `api-key` when not
/// set) and its settings.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       audio:
///         speech: google-genai
///     google:
///       genai:
///         api-key: ${GEMINI_API_KEY}
///         tts:
///           model: gemini-3.8-flash-tts
///           voice-name: Puck
///           style-prompt: Say cheerfully
/// ```
///
/// Only the Gemini API with an API key: Vertex AI is not possible yet.
///
/// Spring AI (Java): `GoogleGenAiTextToSpeechConnectionProperties` and
/// `GoogleGenAiTextToSpeechProperties` (`spring.ai.google.genai.tts.*`;
/// the model is required here, where Spring AI defaults to
/// `gemini-2.5-flash-tts`).
@ConfigurationProperties('spring.ai.google.genai.tts')
class GoogleGenAiTextToSpeechProperties {
  /// Where the Gemini API is, with its version: the path
  /// `/models/{model}:generateContent` is added to it. Default:
  /// `spring.ai.google.genai.base-url`, else
  /// `https://generativelanguage.googleapis.com/v1beta`.
  String? baseUrl;

  /// The API key, sent as `x-goog-api-key`. Default:
  /// `spring.ai.google.genai.api-key`, else none.
  String? apiKey;

  /// The Gemini-TTS model, such as `gemini-3.8-flash-tts`. Required: no
  /// default model.
  String? model;

  /// The prebuilt voice of one speaker, such as `Kore` or `Puck`.
  /// Default: none (`Kore`, as Spring AI).
  String? voiceName;

  /// The language, such as `en-US`. Default: none (the model's).
  String? languageCode;

  /// How to say the text, said before it, such as `Say cheerfully`.
  /// Default: none.
  String? stylePrompt;

  /// The voices of the speakers (two) of a multi-speaker text, each a
  /// `speaker` and a `voice-name`; they win over `voice-name`. Default:
  /// none.
  List<GoogleGenAiSpeakerVoiceProperties> speakerVoiceConfigs = [];

  /// The speakers' turns, each a `speaker` and a `text`, said as
  /// `Speaker: text` lines instead of the prompt's text. Default: none.
  List<GoogleGenAiSpeakerTurnProperties> multiSpeakerTurns = [];

  /// `pcm` (the API's 24 kHz, 16-bit, mono PCM) or `linear16` (the same in
  /// a WAV file). Default: none (`linear16`).
  GoogleGenAiAudioEncoding? audioEncoding;

  /// The speech model's default options of these properties; a
  /// [StateError] for a speaker's voice or turn that misses a value.
  GoogleGenAiAudioSpeechOptions toOptions() => GoogleGenAiAudioSpeechOptions(
    model: model,
    voice: voiceName,
    languageCode: languageCode,
    stylePrompt: stylePrompt,
    speakerVoiceConfigs: speakerVoiceConfigs.isEmpty
        ? null
        : [
            for (final (index, speaker) in speakerVoiceConfigs.indexed)
              GoogleGenAiSpeakerVoiceConfig(
                _required(speaker.speaker, 'speaker-voice-configs', index),
                _required(speaker.voiceName, 'speaker-voice-configs', index),
              ),
          ],
    multiSpeakerTurns: multiSpeakerTurns.isEmpty
        ? null
        : [
            for (final (index, turn) in multiSpeakerTurns.indexed)
              GoogleGenAiMultiSpeakerTurn(
                _required(turn.speaker, 'multi-speaker-turns', index),
                _required(turn.text, 'multi-speaker-turns', index),
              ),
          ],
    audioEncoding: audioEncoding,
  );

  static String _required(String? value, String list, int index) =>
      value ??
      (throw StateError(
        'spring.ai.google.genai.tts.$list[$index] misses a value: each '
        'needs both of its properties',
      ));
}

/// One `spring.ai.google.genai.tts.speaker-voice-configs[*]` entry.
class GoogleGenAiSpeakerVoiceProperties {
  /// The speaker's name, as the turns give it. Required.
  String? speaker;

  /// The speaker's prebuilt voice, such as `Kore`. Required.
  String? voiceName;
}

/// One `spring.ai.google.genai.tts.multi-speaker-turns[*]` entry.
class GoogleGenAiSpeakerTurnProperties {
  /// The speaker. Required.
  String? speaker;

  /// What the speaker says. Required.
  String? text;
}
