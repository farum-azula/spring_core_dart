import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of the Gemini API's `POST /models/{model}:generateContent`,
/// which Google GenAI's image, speech and transcription models send: the
/// [contents], the [generationConfig], the [safetySettings] and the
/// [labels].
///
/// The Gemini API's own JSON names (`generationConfig`, ...), not the
/// Interactions API's snake case.
///
/// Spring AI (Java): what Google's SDK sends for
/// `client.models.generateContent(model, contents, config)`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GeminiGenerateContentRequest {
  /// The request of [contents].
  const GeminiGenerateContentRequest({
    required this.contents,
    this.generationConfig,
    this.safetySettings,
    this.labels,
  });

  /// The conversation: one content per turn.
  final List<GeminiContent> contents;

  /// The modalities of the answer, its sampling and its image or speech
  /// settings.
  final GeminiGenerationConfig? generationConfig;

  /// What the safety filters block.
  final List<GeminiSafetySetting>? safetySettings;

  /// The labels billing reports are split by.
  final Map<String, String>? labels;
}

/// One turn of a conversation: its [role] and its [parts].
///
/// Spring AI (Java): Google's SDK `Content`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class GeminiContent {
  /// The content of [parts] said by [role].
  const GeminiContent({this.role, this.parts = const []});

  /// `user` or `model`.
  final String? role;

  /// The text and the files, in order.
  final List<GeminiPart> parts;
}

/// A part of a content: a [text], a file's bytes ([inlineData]) or a
/// file's address ([fileData]).
///
/// Spring AI (Java): Google's SDK `Part`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class GeminiPart {
  /// The part of these values; one of them is set.
  const GeminiPart({this.text, this.inlineData, this.fileData, this.thought});

  /// A text part.
  const GeminiPart.text(String this.text)
    : inlineData = null,
      fileData = null,
      thought = null;

  /// A text, said by the user or written by the model.
  final String? text;

  /// A file's bytes, in base64, with its media type.
  final GeminiBlob? inlineData;

  /// A file's address (a Files API URI or a public URL) with its media
  /// type.
  final GeminiFileData? fileData;

  /// Whether the text is one of the model's thoughts.
  final bool? thought;
}

/// A file's bytes, in base64, with its media type.
///
/// Spring AI (Java): Google's SDK `Blob`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class GeminiBlob {
  /// The file of [data] (base64) of [mimeType].
  const GeminiBlob({this.mimeType, this.data});

  /// The media type, such as `image/png`.
  final String? mimeType;

  /// The bytes, in base64.
  final String? data;
}

/// A file's address with its media type.
///
/// Spring AI (Java): Google's SDK `FileData`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class GeminiFileData {
  /// The file at [fileUri] of [mimeType].
  const GeminiFileData({this.mimeType, this.fileUri});

  /// The media type, such as `image/png`.
  final String? mimeType;

  /// The address: a Files API URI or a public URL.
  final String? fileUri;
}

/// The settings of the generation.
///
/// Spring AI (Java): Google's SDK `GenerateContentConfig` (the fields it
/// sends in `generationConfig`).
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GeminiGenerationConfig {
  /// The config of these settings; `null` leaves one to the model.
  const GeminiGenerationConfig({
    this.responseModalities,
    this.candidateCount,
    this.seed,
    this.temperature,
    this.topP,
    this.topK,
    this.maxOutputTokens,
    this.stopSequences,
    this.responseMimeType,
    this.presencePenalty,
    this.frequencyPenalty,
    this.imageConfig,
    this.speechConfig,
  });

  /// What the answer holds: `TEXT`, `IMAGE`, `AUDIO`.
  final List<String>? responseModalities;

  /// How many answers.
  final int? candidateCount;

  /// The seed of the sampling.
  final int? seed;

  /// How random the sampling is.
  final double? temperature;

  /// The cumulative probability of the tokens sampled from.
  final double? topP;

  /// How many of the likeliest tokens are sampled from.
  final double? topK;

  /// The most tokens of an answer.
  final int? maxOutputTokens;

  /// Texts that end the answer.
  final List<String>? stopSequences;

  /// The media type of the answer's text, such as `text/plain`.
  final String? responseMimeType;

  /// The penalty of a token already in the answer.
  final double? presencePenalty;

  /// The penalty of a token by how often it is in the answer.
  final double? frequencyPenalty;

  /// The settings of the images made.
  final GeminiImageConfig? imageConfig;

  /// The settings of the speech made.
  final GeminiSpeechConfig? speechConfig;
}

/// The settings of the images a model makes.
///
/// Spring AI (Java): Google's SDK `ImageConfig`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GeminiImageConfig {
  /// The config of these settings; `null` leaves one to the model.
  const GeminiImageConfig({
    this.aspectRatio,
    this.imageSize,
    this.personGeneration,
    this.outputMimeType,
    this.outputCompressionQuality,
  });

  /// The aspect ratio, such as `16:9`.
  final String? aspectRatio;

  /// The size of the largest side: `1K`, `2K`, `4K`.
  final String? imageSize;

  /// Whether people may be drawn: `DONT_ALLOW`, `ALLOW_ADULT`,
  /// `ALLOW_ALL`.
  final String? personGeneration;

  /// The media type of the images, such as `image/jpeg`.
  final String? outputMimeType;

  /// The compression of a JPEG image, 0 to 100.
  final int? outputCompressionQuality;
}

/// The settings of the speech a model makes: one voice ([voiceConfig]) or
/// a voice per speaker ([multiSpeakerVoiceConfig]), and the language.
///
/// Spring AI (Java): Google's SDK `SpeechConfig`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GeminiSpeechConfig {
  /// The config of these settings.
  const GeminiSpeechConfig({
    this.voiceConfig,
    this.multiSpeakerVoiceConfig,
    this.languageCode,
  });

  /// The voice of one speaker.
  final GeminiVoiceConfig? voiceConfig;

  /// The voices of several speakers.
  final GeminiMultiSpeakerVoiceConfig? multiSpeakerVoiceConfig;

  /// The language, such as `en-US`.
  final String? languageCode;
}

/// A voice: a prebuilt one or one replicated from a sample.
///
/// Spring AI (Java): Google's SDK `VoiceConfig`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GeminiVoiceConfig {
  /// The voice of one of these.
  const GeminiVoiceConfig({
    this.prebuiltVoiceConfig,
    this.replicatedVoiceConfig,
  });

  /// A prebuilt voice.
  final GeminiPrebuiltVoiceConfig? prebuiltVoiceConfig;

  /// A voice replicated from a sample.
  final GeminiReplicatedVoiceConfig? replicatedVoiceConfig;
}

/// A prebuilt voice, by [voiceName].
///
/// Spring AI (Java): Google's SDK `PrebuiltVoiceConfig`.
@Introspected()
class GeminiPrebuiltVoiceConfig {
  /// The voice [voiceName].
  const GeminiPrebuiltVoiceConfig({required this.voiceName});

  /// The voice's name, such as `Kore`.
  final String voiceName;
}

/// A voice replicated from a sample of it, with the speaker's consent.
///
/// Spring AI (Java): Google's SDK `ReplicatedVoiceConfig`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GeminiReplicatedVoiceConfig {
  /// The voice of [voiceSampleAudio] (base64) of [mimeType].
  const GeminiReplicatedVoiceConfig({
    required this.mimeType,
    required this.voiceSampleAudio,
    this.consentAudio,
    this.voiceConsentSignature,
  });

  /// The media type of the sample: `audio/wav`.
  final String mimeType;

  /// The sample, in base64: 16-bit little-endian WAV at 24 kHz.
  final String voiceSampleAudio;

  /// The speaker's recorded consent, in base64, of the sample's format.
  final String? consentAudio;

  /// The signature of a consent checked before, sent instead of the
  /// recorded consent.
  final GeminiVoiceConsentSignature? voiceConsentSignature;
}

/// The signature of a voice consent checked before.
///
/// Spring AI (Java): Google's SDK `VoiceConsentSignature`.
@Introspected()
class GeminiVoiceConsentSignature {
  /// The consent of [signature].
  const GeminiVoiceConsentSignature({required this.signature});

  /// The signature.
  final String signature;
}

/// The voices of several speakers.
///
/// Spring AI (Java): Google's SDK `MultiSpeakerVoiceConfig`.
@Introspected()
class GeminiMultiSpeakerVoiceConfig {
  /// The config of [speakerVoiceConfigs].
  const GeminiMultiSpeakerVoiceConfig({required this.speakerVoiceConfigs});

  /// A voice per speaker.
  final List<GeminiSpeakerVoiceConfig> speakerVoiceConfigs;
}

/// The voice of one [speaker] of the text.
///
/// Spring AI (Java): Google's SDK `SpeakerVoiceConfig`.
@Introspected()
class GeminiSpeakerVoiceConfig {
  /// The voice [voiceConfig] of [speaker].
  const GeminiSpeakerVoiceConfig({
    required this.speaker,
    required this.voiceConfig,
  });

  /// The speaker's name, as the text names it.
  final String speaker;

  /// The speaker's voice.
  final GeminiVoiceConfig voiceConfig;
}

/// What a safety filter blocks: the content of [category] at [threshold]
/// and above.
///
/// Spring AI (Java): Google's SDK `SafetySetting`.
@Introspected()
class GeminiSafetySetting {
  /// The setting of [category] at [threshold].
  const GeminiSafetySetting({required this.category, required this.threshold});

  /// Such as `HARM_CATEGORY_HARASSMENT`.
  final String category;

  /// Such as `BLOCK_ONLY_HIGH`.
  final String threshold;
}

/// The answer of `generateContent`: the [candidates], the tokens used and
/// the model that answered.
///
/// Spring AI (Java): Google's SDK `GenerateContentResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GeminiGenerateContentResponse {
  /// The answer of [candidates].
  const GeminiGenerateContentResponse({
    this.candidates,
    this.promptFeedback,
    this.usageMetadata,
    this.modelVersion,
    this.responseId,
  });

  /// The answers, one per candidate asked for; `null` when the answer has
  /// no `candidates`, which the models refuse unless Google blocked the
  /// prompt ([promptFeedback]).
  final List<GeminiCandidate>? candidates;

  /// What Google made of the prompt: why it blocked it, when it did.
  final GeminiPromptFeedback? promptFeedback;

  /// The tokens used.
  final GeminiUsageMetadata? usageMetadata;

  /// The model that answered, such as `gemini-3.1-flash-image`.
  final String? modelVersion;

  /// The answer's id.
  final String? responseId;
}

/// Why Google blocked a prompt, when it did: it answered no candidates.
///
/// Spring AI (Java): Google's SDK `GenerateContentResponsePromptFeedback`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GeminiPromptFeedback {
  /// The feedback of [blockReason].
  const GeminiPromptFeedback({this.blockReason, this.blockReasonMessage});

  /// Such as `SAFETY`, `BLOCKLIST` or `PROHIBITED_CONTENT`; `null` when
  /// the prompt was not blocked.
  final String? blockReason;

  /// What the reason means, when Google says it.
  final String? blockReasonMessage;
}

/// One answer: its [content] and why it ended.
///
/// Spring AI (Java): Google's SDK `Candidate`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GeminiCandidate {
  /// The answer of [content].
  const GeminiCandidate({
    this.content,
    this.finishReason,
    this.finishMessage,
    this.index,
  });

  /// The parts of the answer.
  final GeminiContent? content;

  /// Why it ended, such as `STOP` or `SAFETY`.
  final String? finishReason;

  /// What the reason means, when Google says it.
  final String? finishMessage;

  /// Its place among the candidates.
  final int? index;
}

/// The tokens of a `generateContent` call.
///
/// Spring AI (Java): Google's SDK `GenerateContentResponseUsageMetadata`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GeminiUsageMetadata {
  /// The usage of these counts.
  const GeminiUsageMetadata({
    this.promptTokenCount,
    this.cachedContentTokenCount,
    this.candidatesTokenCount,
    this.thoughtsTokenCount,
    this.toolUsePromptTokenCount,
    this.totalTokenCount,
  });

  /// The tokens of the prompt.
  final int? promptTokenCount;

  /// The tokens of the prompt read from a cache.
  final int? cachedContentTokenCount;

  /// The tokens of the answers.
  final int? candidatesTokenCount;

  /// The tokens of the model's thoughts.
  final int? thoughtsTokenCount;

  /// The tokens of the tools' prompts.
  final int? toolUsePromptTokenCount;

  /// All tokens.
  final int? totalTokenCount;
}
