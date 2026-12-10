import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/audio/audio_models.dart';
import 'package:spring_boot_starter_ai/src/audio/text_to_speech_model_observation.dart';
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_mapping.dart';
import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_messages.dart';
import 'package:spring_boot_starter_ai/src/google_genai_tts/google_genai_tts_api.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The speech model on the Gemini API's `generateContent`
/// ([GoogleGenAiTextToSpeechApi]), with the Gemini-TTS models (such as
/// `gemini-3.8-flash-tts`): the text (after the options' style prompt,
/// or their speakers' turns instead) is said in the `AUDIO` modality, in
/// the speakers' voices, the replicated voice or the prebuilt voice
/// (`Kore` when none is set).
///
/// The Gemini API gives 24 kHz, 16-bit, mono PCM: the speech is those
/// bytes with the encoding `pcm`, else (`linear16`, the default) the same
/// in a WAV file. [stream] gives the whole speech as one response, as in
/// Spring AI: the API makes it in one piece.
///
/// An answer without audio (a prompt Google blocked among them) is a
/// `StateError`, as Spring AI's `IllegalStateException`; a successful
/// answer without `candidates` that is no blocked prompt (an error in
/// their place among them) is a `NonTransientAiException` that names the
/// call, the status, the content type and the size, never the body.
///
/// A call is tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`) in the registry the model is given.
///
/// Spring AI (Java): `GoogleGenAiTextToSpeechModel` (through Google's SDK;
/// here the Gemini API over HTTP, Vertex AI not possible yet).
final class GoogleGenAiTextToSpeechModel extends TextToSpeechModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  GoogleGenAiTextToSpeechModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    TextToSpeechModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = TextToSpeechModelObservations(
         AiProvider.googleGenAi.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  /// The prebuilt voice said in when the options name none.
  ///
  /// Spring AI (Java): `GoogleGenAiAudioSpeechOptions.DEFAULT_VOICE`.
  static const defaultVoice = 'Kore';

  /// The sample rate of the Gemini-TTS models' audio, in hertz.
  ///
  /// Spring AI (Java):
  /// `GoogleGenAiAudioSpeechOptions.OUTPUT_SAMPLE_RATE_HERTZ`.
  static const outputSampleRateHertz = 24000;

  /// The media type of a replicated voice's sample when none is given.
  static const replicatedVoiceMimeType = 'audio/wav';

  final GoogleGenAiTextToSpeechApi _api;

  /// The options a prompt's own options are merged over.
  final GoogleGenAiAudioSpeechOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final TextToSpeechModelObservations _observations;

  @override
  GoogleGenAiAudioSpeechOptions get options => defaultOptions;

  @override
  Future<TextToSpeechResponse> call(TextToSpeechPrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    final said = TextToSpeechPrompt(prompt.text, options: options);
    return _observations.call(said, () async {
      final body = request(said);
      final model = geminiModelPath(options.model!);
      final response = await RetryUtils.execute(
        retryTemplate,
        () async => geminiAnswer(
          await _api.generateContent(model, body),
          'The Gemini speech',
        ),
      );
      final pcm = _audio(response);
      return TextToSpeechResponse(
        options.audioEncoding == GoogleGenAiAudioEncoding.pcm ? pcm : wav(pcm),
        usage: geminiUsage(response.usageMetadata),
      );
    });
  }

  /// The whole speech of [prompt] as one response: the Gemini API makes
  /// it in one piece.
  @override
  Stream<TextToSpeechResponse> stream(TextToSpeechPrompt prompt) =>
      Stream.fromFuture(call(prompt));

  /// The request of [prompt], the default options under its own. A
  /// [StateError] without a model, an [ArgumentError] for an empty text
  /// without speakers' turns (the turns are said instead of the text).
  GeminiGenerateContentRequest request(TextToSpeechPrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No Google GenAI speech model: set spring.ai.google.genai.tts.model '
        "(such as gemini-3.8-flash-tts) or the prompt's model option",
      );
    }
    final turns = options.multiSpeakerTurns ?? const [];
    if (turns.isEmpty && prompt.text.trim().isEmpty) {
      throw ArgumentError.value(prompt.text, 'text', 'is empty');
    }
    return GeminiGenerateContentRequest(
      contents: [
        GeminiContent(
          role: 'user',
          parts: [GeminiPart.text(_input(prompt.text, options))],
        ),
      ],
      generationConfig: GeminiGenerationConfig(
        responseModalities: const ['AUDIO'],
        speechConfig: _speechConfig(options),
      ),
    );
  }

  // The style prompt, then the speakers' turns or the text.
  static String _input(String text, GoogleGenAiAudioSpeechOptions options) {
    final input = StringBuffer();
    if (options.stylePrompt case final style? when style.trim().isNotEmpty) {
      input.write('$style: ');
    }
    final turns = options.multiSpeakerTurns ?? const [];
    if (turns.isEmpty) {
      input.write(text);
    } else {
      for (final turn in turns) {
        input.write('${turn.speaker}: ${turn.text}\n');
      }
    }
    return input.toString();
  }

  static GeminiSpeechConfig _speechConfig(
    GoogleGenAiAudioSpeechOptions options,
  ) {
    final language = options.languageCode;
    final speakers = options.speakerVoiceConfigs ?? const [];
    return GeminiSpeechConfig(
      languageCode: language == null || language.trim().isEmpty
          ? null
          : language,
      multiSpeakerVoiceConfig: speakers.isEmpty
          ? null
          : GeminiMultiSpeakerVoiceConfig(
              speakerVoiceConfigs: [
                for (final speaker in speakers)
                  GeminiSpeakerVoiceConfig(
                    speaker: speaker.speaker,
                    voiceConfig: _prebuilt(speaker.voiceName),
                  ),
              ],
            ),
      voiceConfig: speakers.isNotEmpty
          ? null
          : switch (options.replicatedVoice) {
              final voice? => GeminiVoiceConfig(
                replicatedVoiceConfig: _replicated(voice),
              ),
              null => _prebuilt(switch (options.voice) {
                final name? when name.trim().isNotEmpty => name,
                _ => defaultVoice,
              }),
            },
    );
  }

  static GeminiVoiceConfig _prebuilt(String voiceName) => GeminiVoiceConfig(
    prebuiltVoiceConfig: GeminiPrebuiltVoiceConfig(voiceName: voiceName),
  );

  static GeminiReplicatedVoiceConfig _replicated(
    GoogleGenAiReplicatedVoice voice,
  ) => GeminiReplicatedVoiceConfig(
    mimeType: switch (voice.mimeType) {
      final type? when type.trim().isNotEmpty => type,
      _ => replicatedVoiceMimeType,
    },
    voiceSampleAudio: base64Encode(voice.voiceSampleAudio),
    consentAudio: switch (voice.consentAudio) {
      final audio? => base64Encode(audio),
      null => null,
    },
    voiceConsentSignature: switch (voice.consentSignature) {
      final signature? when signature.trim().isNotEmpty =>
        GeminiVoiceConsentSignature(signature: signature),
      _ => null,
    },
  );

  // The bytes of the first part with data of the first candidate.
  static Uint8List _audio(GeminiGenerateContentResponse response) {
    final parts =
        response.candidates?.firstOrNull?.content?.parts ??
        const <GeminiPart>[];
    for (final part in parts) {
      if (part.inlineData?.data case final data?) {
        return base64Decode(data);
      }
    }
    throw StateError('Gemini-TTS response contains no audio data');
  }

  /// [pcm] (24 kHz, 16-bit, mono) in a WAV file: its 44-byte RIFF header,
  /// then the samples.
  ///
  /// Spring AI (Java): `GoogleGenAiTextToSpeechModel.toWav`.
  static Uint8List wav(Uint8List pcm) {
    final header = ByteData(44)
      ..setUint32(0, 0x52494646) // RIFF
      ..setUint32(4, 36 + pcm.length, Endian.little)
      ..setUint32(8, 0x57415645) // WAVE
      ..setUint32(12, 0x666d7420) // fmt
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little)
      ..setUint16(22, 1, Endian.little)
      ..setUint32(24, outputSampleRateHertz, Endian.little)
      ..setUint32(28, outputSampleRateHertz * 2, Endian.little)
      ..setUint16(32, 2, Endian.little)
      ..setUint16(34, 16, Endian.little)
      ..setUint32(36, 0x64617461) // data
      ..setUint32(40, pcm.length, Endian.little);
    return Uint8List(44 + pcm.length)
      ..setRange(0, 44, header.buffer.asUint8List())
      ..setRange(44, 44 + pcm.length, pcm);
  }
}

/// The options of Google GenAI's speech model (Gemini-TTS): the model, the
/// prebuilt voice ([voice], Spring AI's `voiceName`), a replicated voice,
/// the language, a style prompt said before the text, the speakers'
/// voices and turns, and whether the audio is raw PCM or WAV.
///
/// A voice per speaker wins over the replicated voice, which wins over
/// the prebuilt one. The speed is not sent: Gemini-TTS has none (the
/// style prompt sets the pace).
///
/// ```dart
/// import 'dart:typed_data';
///
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
///
/// Future<Uint8List> readAloud(TextToSpeechModel speech, String note) =>
///     speech.speak(
///       note,
///       const GoogleGenAiAudioSpeechOptions(
///         voice: 'Puck',
///         stylePrompt: 'Say cheerfully',
///       ),
///     );
/// ```
///
/// Spring AI (Java): `GoogleGenAiAudioSpeechOptions` (a prompt's options
/// of another kind leave the Google GenAI defaults, where Spring AI drops
/// them).
class GoogleGenAiAudioSpeechOptions extends TextToSpeechOptions {
  /// Options with these values; `null` leaves a value to the model.
  const GoogleGenAiAudioSpeechOptions({
    super.model,
    super.voice,
    this.replicatedVoice,
    this.languageCode,
    this.stylePrompt,
    this.speakerVoiceConfigs,
    this.multiSpeakerTurns,
    this.audioEncoding,
  });

  /// A voice replicated from a sample, for one speaker.
  final GoogleGenAiReplicatedVoice? replicatedVoice;

  /// The language, such as `en-US`.
  final String? languageCode;

  /// How to say the text, said before it, such as `Say cheerfully`.
  final String? stylePrompt;

  /// The voices of the speakers (two), by the names their turns give.
  final List<GoogleGenAiSpeakerVoiceConfig>? speakerVoiceConfigs;

  /// The speakers' turns, said as `Speaker: text` lines instead of the
  /// prompt's text.
  final List<GoogleGenAiMultiSpeakerTurn>? multiSpeakerTurns;

  /// Whether the audio is raw PCM or WAV (the default).
  final GoogleGenAiAudioEncoding? audioEncoding;

  /// The prebuilt voice's name ([voice]).
  ///
  /// Spring AI (Java): `GoogleGenAiAudioSpeechOptions.getVoiceName()`.
  String? get voiceName => voice;

  /// The encoding's name (`PCM` or `LINEAR16`), as Spring AI says it.
  @override
  String? get format => audioEncoding?.value;

  @override
  GoogleGenAiAudioSpeechOptions mergedWith(TextToSpeechOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is GoogleGenAiAudioSpeechOptions ? over : null;
    return GoogleGenAiAudioSpeechOptions(
      model: over.model ?? model,
      voice: over.voice ?? voice,
      replicatedVoice: own?.replicatedVoice ?? replicatedVoice,
      languageCode: own?.languageCode ?? languageCode,
      stylePrompt: own?.stylePrompt ?? stylePrompt,
      speakerVoiceConfigs: own?.speakerVoiceConfigs ?? speakerVoiceConfigs,
      multiSpeakerTurns: own?.multiSpeakerTurns ?? multiSpeakerTurns,
      audioEncoding: own?.audioEncoding ?? audioEncoding,
    );
  }
}

/// The prebuilt voice of one speaker of a multi-speaker text.
///
/// Spring AI (Java): `GoogleGenAiAudioSpeechOptions.SpeakerVoiceConfig`.
final class GoogleGenAiSpeakerVoiceConfig {
  /// The voice [voiceName] of [speaker].
  const GoogleGenAiSpeakerVoiceConfig(this.speaker, this.voiceName);

  /// The speaker's name, as the turns give it, such as `Joe`.
  final String speaker;

  /// The prebuilt voice, such as `Kore`.
  final String voiceName;
}

/// One turn of a multi-speaker text.
///
/// Spring AI (Java): `GoogleGenAiAudioSpeechOptions.MultiSpeakerTurn`.
final class GoogleGenAiMultiSpeakerTurn {
  /// What [speaker] says: [text].
  const GoogleGenAiMultiSpeakerTurn(this.speaker, this.text);

  /// The speaker, such as `Joe`.
  final String speaker;

  /// What the speaker says.
  final String text;
}

/// A voice replicated from a sample of it.
///
/// Spring AI (Java): `GoogleGenAiAudioSpeechOptions.ReplicatedVoice`.
final class GoogleGenAiReplicatedVoice {
  /// The voice of [voiceSampleAudio].
  const GoogleGenAiReplicatedVoice(
    this.voiceSampleAudio, {
    this.consentAudio,
    this.mimeType,
    this.consentSignature,
  });

  /// The sample: 16-bit little-endian WAV at 24 kHz.
  final List<int> voiceSampleAudio;

  /// The speaker's recorded consent, in the sample's format.
  final List<int>? consentAudio;

  /// The sample's media type; `audio/wav` when `null`.
  final String? mimeType;

  /// The signature of a consent checked before
  /// (`voiceConsentSignature`), so that the recorded consent need not be
  /// sent again; sent when set, as the recorded consent is.
  final String? consentSignature;
}

/// The format of the speech's bytes: the Gemini-TTS models make 24 kHz,
/// 16-bit, mono PCM, given as it is or in a WAV file.
///
/// Spring AI (Java): `GoogleGenAiAudioSpeechOptions.AudioEncoding`.
enum GoogleGenAiAudioEncoding {
  /// The PCM as the API gives it.
  pcm('PCM'),

  /// The PCM in a WAV file.
  linear16('LINEAR16');

  GoogleGenAiAudioEncoding(this.value);

  /// Spring AI's name of the encoding.
  final String value;
}
