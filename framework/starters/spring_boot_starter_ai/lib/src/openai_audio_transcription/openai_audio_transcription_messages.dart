import 'package:spring_boot_dart/spring_boot_dart.dart';

/// The JSON answer of `POST /audio/transcriptions`, in the formats
/// `json` (the text, its usage and log probabilities), `verbose_json`
/// (with the duration, the language, segments and words) and
/// `diarized_json` (with the speakers' segments).
///
/// Spring AI (Java): the OpenAI SDK's `Transcription`,
/// `TranscriptionVerbose` and `TranscriptionDiarized`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiTranscription {
  /// The transcription of [text].
  const OpenAiTranscription({
    this.text,
    this.language,
    this.duration,
    this.segments,
    this.words,
    this.logprobs,
    this.usage,
  });

  /// What was said; `null` when the answer has no `text`, which the
  /// transcription model refuses.
  final String? text;

  /// The language heard (`verbose_json`).
  final String? language;

  /// The audio's length, in seconds.
  final double? duration;

  /// The segments, with their times (and speakers in `diarized_json`).
  final List<OpenAiTranscriptionSegment>? segments;

  /// The words, with their times (`verbose_json` with word timestamps).
  final List<OpenAiTranscriptionWord>? words;

  /// The log probabilities of the tokens (`include[]=logprobs`).
  final List<OpenAiTranscriptionLogprob>? logprobs;

  /// What the request used: tokens, or seconds of audio.
  final OpenAiTranscriptionUsage? usage;
}

/// A segment of a transcript: its text and times, the speaker of a
/// diarized one, the statistics of a verbose one.
///
/// Spring AI (Java): the OpenAI SDK's `TranscriptionSegment` and
/// `TranscriptionDiarizedSegment`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiTranscriptionSegment {
  /// The segment of [text].
  const OpenAiTranscriptionSegment({
    this.id,
    this.text = '',
    this.start,
    this.end,
    this.speaker,
    this.avgLogprob,
    this.compressionRatio,
    this.noSpeechProb,
  });

  /// Its id: a number (verbose) or a text (diarized).
  final Object? id;

  /// What was said.
  final String text;

  /// When it starts, in seconds.
  final double? start;

  /// When it ends, in seconds.
  final double? end;

  /// Who said it (diarized).
  final String? speaker;

  /// The average log probability (verbose).
  final double? avgLogprob;

  /// The compression ratio (verbose).
  final double? compressionRatio;

  /// How probable it is that nothing was said (verbose).
  final double? noSpeechProb;
}

/// A word of a transcript and its times.
///
/// Spring AI (Java): the OpenAI SDK's `TranscriptionWord`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiTranscriptionWord {
  /// The [word] from [start] to [end].
  const OpenAiTranscriptionWord({this.word = '', this.start, this.end});

  /// The word.
  final String word;

  /// When it starts, in seconds.
  final double? start;

  /// When it ends, in seconds.
  final double? end;
}

/// The log probability of a token of a transcript.
///
/// Spring AI (Java): the OpenAI SDK's `Transcription.Logprob`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiTranscriptionLogprob {
  /// The [logprob] of [token].
  const OpenAiTranscriptionLogprob({this.token, this.logprob, this.bytes});

  /// The token.
  final String? token;

  /// Its log probability.
  final double? logprob;

  /// Its bytes.
  final List<int>? bytes;
}

/// What a transcription used: tokens (`type: tokens`) or seconds of audio
/// (`type: duration`).
///
/// Spring AI (Java): the OpenAI SDK's `Transcription.Usage`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiTranscriptionUsage {
  /// The usage of [type].
  const OpenAiTranscriptionUsage({
    this.type,
    this.inputTokens,
    this.outputTokens,
    this.totalTokens,
    this.seconds,
  });

  /// `tokens` or `duration`.
  final String? type;

  /// The tokens of the audio (and prompt).
  final int? inputTokens;

  /// The tokens of the text.
  final int? outputTokens;

  /// All tokens.
  final int? totalTokens;

  /// The seconds of audio billed.
  final double? seconds;
}

/// An event of a streamed transcription: a piece of the text
/// (`transcript.text.delta`), a speaker's segment
/// (`transcript.text.segment`), or the whole text and its usage
/// (`transcript.text.done`).
///
/// Spring AI (Java): the OpenAI SDK's `TranscriptionStreamEvent`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiTranscriptionStreamEvent {
  /// The event of [type].
  const OpenAiTranscriptionStreamEvent({
    this.type = '',
    this.delta,
    this.text,
    this.id,
    this.start,
    this.end,
    this.speaker,
    this.usage,
  });

  /// The kind of event.
  final String type;

  /// The piece of text of a delta.
  final String? delta;

  /// The text of a segment, or the whole text at the end.
  final String? text;

  /// A segment's id.
  final Object? id;

  /// When a segment starts, in seconds.
  final double? start;

  /// When a segment ends, in seconds.
  final double? end;

  /// Who said a segment.
  final String? speaker;

  /// What the request used, at the end.
  final OpenAiTranscriptionUsage? usage;
}
