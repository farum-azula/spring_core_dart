import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObjectMapper, ObservationRegistry, Resource, RetryTemplate;
import 'package:spring_boot_starter_ai/src/audio/audio_models.dart';
import 'package:spring_boot_starter_ai/src/audio/transcription_model_observation.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_transcription/openai_audio_transcription_api.dart';
import 'package:spring_boot_starter_ai/src/openai_audio_transcription/openai_audio_transcription_messages.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show InMemoryMultipartFile, MediaType, MultipartFile;

/// The transcription model on OpenAI's `/audio/transcriptions`
/// ([OpenAiAudioTranscriptionApi]), and on every server compatible with
/// it: the audio is uploaded as the file part, under the resource's file
/// name (`audio` without one), whose extension tells OpenAI the format.
///
/// The answer of `json` (OpenAI's default), `verbose_json` and
/// `diarized_json` is read: the text, its usage (tokens, or the seconds
/// of audio as the `nativeUsage`), and in the metadata the `duration`,
/// `language`, `segments`, `words` and `logprobs` it has. That of `text`,
/// `srt` and `vtt` is the transcript as it came.
///
/// [stream] sends `stream=true` and gives each event as it comes: a
/// piece of the text (`transcript.text.delta`), a speaker's segment
/// (`transcript.text.segment`, a diarized stream also has the pieces), and
/// at the end `transcript.text.done`, its text empty (the whole text in
/// its metadata `text`) and the usage; each response's metadata says its
/// `type`.
///
/// A successful answer that is an HTML page, a JSON one without `text`
/// (an error in its place among them), or a JSON body where a transcript
/// was asked for, is a `NonTransientAiException` that names the call, the
/// status, the content type and the size, never the body. An empty
/// transcript (audio without speech) is an empty text.
///
/// A call is tried again by [retryTemplate]; a stream is not. Each call
/// and each listen of a stream is an observation
/// (`gen_ai.client.operation`) of the registry the model is given.
///
/// Spring AI (Java): `OpenAiAudioTranscriptionModel` (whose SDK client
/// retries by itself, and refuses a JSON answer without `text`; here the
/// starter's `retryTemplate`).
final class OpenAiAudioTranscriptionModel extends TranscriptionModel {
  /// The model on the API client, with [defaultOptions] under every
  /// prompt's own; the `ObjectMapper` reads the JSON answers.
  /// [retryTemplate] is `RetryUtils.defaultRetryTemplate` unless given;
  /// the calls are observed in [observationRegistry] (none by default).
  OpenAiAudioTranscriptionModel(
    this._api,
    this.defaultOptions,
    this._mapper, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    TranscriptionModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = TranscriptionModelObservations(
         AiProvider.openai.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  final OpenAiAudioTranscriptionApi _api;
  final ObjectMapper _mapper;

  /// The options a prompt's own options are merged over.
  final OpenAiAudioTranscriptionOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final TranscriptionModelObservations _observations;

  @override
  Future<AudioTranscriptionResponse> call(AudioTranscriptionPrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    return _observations.call(prompt, options, () async {
      final model = _model(options);
      final file = await _file(prompt.audio);
      final json = options.responseFormat?.isJson ?? true;
      return await RetryUtils.execute(
        retryTemplate,
        () async => _read(
          SuccessfulAnswer(
            'The OpenAI transcription',
            await _api.transcriptions(
              file,
              model,
              responseFormat: options.responseFormat?.value,
              language: options.language,
              prompt: options.prompt,
              temperature: options.temperature,
              timestampGranularities: options.timestampGranularities?.names,
              include: options.include,
              chunkingStrategy: options.chunkingStrategy,
              knownSpeakerNames: options.knownSpeakerNames,
              knownSpeakerReferences: options.knownSpeakerReferences,
            ),
          ),
          json: json,
        ),
      );
    });
  }

  // The response of [answer]: the text of a [json] one, which it must
  // have; else the transcript (empty for audio without speech). An HTML
  // page stands in for neither, nor a JSON body for a transcript.
  AudioTranscriptionResponse _read(
    SuccessfulAnswer<String> answer, {
    required bool json,
  }) {
    if (answer.mediaType == MediaType.textHtml || (!json && answer.isJson)) {
      throw answer.lacking(json ? 'a JSON transcription' : 'a transcript');
    }
    if (!json) {
      return AudioTranscriptionResponse(answer.entity.body ?? '');
    }
    final transcription = _mapper.readValue<OpenAiTranscription>(answer.body);
    if (transcription.text == null) {
      throw answer.lacking('text');
    }
    return _response(transcription);
  }

  @override
  Stream<AudioTranscriptionResponse> stream(AudioTranscriptionPrompt prompt) {
    final options = defaultOptions.mergedWith(prompt.options);
    return _observations.stream(
      prompt,
      options,
      () => Stream.fromFuture(_file(prompt.audio)).asyncExpand(
        (file) => _api
            .streamTranscriptions(
              file,
              _model(options),
              true,
              responseFormat: options.responseFormat?.value,
              language: options.language,
              prompt: options.prompt,
              temperature: options.temperature,
              timestampGranularities: options.timestampGranularities?.names,
              include: options.include,
              chunkingStrategy: options.chunkingStrategy,
              knownSpeakerNames: options.knownSpeakerNames,
              knownSpeakerReferences: options.knownSpeakerReferences,
            )
            .where((data) => data.trim().isNotEmpty)
            .map(
              (data) => _event(
                _mapper.readValue<OpenAiTranscriptionStreamEvent>(data),
              ),
            ),
      ),
      whole: _whole,
    );
  }

  static String _model(OpenAiAudioTranscriptionOptions options) =>
      switch (options.model) {
        final model? when model.isNotEmpty => model,
        _ => throw StateError(
          'No OpenAI transcription model: set '
          'spring.ai.openai.audio.transcription.model (such as '
          "gpt-transcribe) or the prompt's model option",
        ),
      };

  static Future<MultipartFile> _file(Resource audio) async =>
      InMemoryMultipartFile(
        'file',
        await audio.readAsBytes(),
        originalFilename: audio.filename ?? 'audio',
      );

  static AudioTranscriptionResponse _response(OpenAiTranscription answer) =>
      AudioTranscriptionResponse(
        answer.text ?? '',
        metadata: {
          'duration': ?answer.duration,
          'language': ?answer.language,
          'segments': ?answer.segments,
          'words': ?answer.words,
          'logprobs': ?answer.logprobs,
        },
        usage: _usage(answer.usage),
      );

  static AudioTranscriptionResponse _event(
    OpenAiTranscriptionStreamEvent event,
  ) => switch (event.type) {
    _delta => AudioTranscriptionResponse(
      event.delta ?? '',
      metadata: const {'type': _delta},
    ),
    _segment => AudioTranscriptionResponse(
      event.text ?? '',
      metadata: {
        'type': _segment,
        'id': ?event.id,
        'start': ?event.start,
        'end': ?event.end,
        'speaker': ?event.speaker,
      },
    ),
    final type => AudioTranscriptionResponse(
      '',
      metadata: {'type': type, 'text': ?event.text},
      usage: _usage(event.usage),
    ),
  };

  // The whole text of a stream: its pieces, else (a stream of segments
  // only) its segments; a diarized stream has both, of the same text.
  static AudioTranscriptionResponse _whole(
    List<AudioTranscriptionResponse> responses,
  ) {
    String joined(String type) => [
      for (final response in responses)
        if (response.metadata['type'] == type) response.text,
    ].join();
    final deltas = joined(_delta);
    return AudioTranscriptionResponse(
      deltas.isEmpty ? joined(_segment) : deltas,
      usage: TranscriptionModelObservations.lastUsage(responses),
    );
  }

  static Usage _usage(OpenAiTranscriptionUsage? usage) => switch (usage) {
    OpenAiTranscriptionUsage(
      type: 'tokens',
      :final inputTokens,
      :final outputTokens,
      :final totalTokens,
    ) =>
      Usage(
        promptTokens: inputTokens ?? 0,
        completionTokens: outputTokens ?? 0,
        totalTokens: totalTokens,
        nativeUsage: usage,
      ),
    final usage? => Usage(nativeUsage: usage),
    null => Usage.empty,
  };

  static const _delta = 'transcript.text.delta';
  static const _segment = 'transcript.text.segment';
}

/// The formats of a transcription.
///
/// Spring AI (Java): the OpenAI SDK's `AudioResponseFormat`.
enum OpenAiAudioTranscriptionResponseFormat {
  /// JSON with the text (OpenAI's default; the only format of
  /// `gpt-4o-transcribe` and `gpt-4o-mini-transcribe`).
  json('json'),

  /// The text alone.
  text('text'),

  /// SubRip subtitles.
  srt('srt'),

  /// JSON with the duration, the language, segments and words.
  verboseJson('verbose_json'),

  /// WebVTT subtitles.
  vtt('vtt'),

  /// JSON with the speakers' segments (`gpt-4o-transcribe-diarize`).
  diarizedJson('diarized_json');

  OpenAiAudioTranscriptionResponseFormat(this.value);

  /// The format's name on the wire.
  final String value;

  /// Whether the answer is JSON.
  bool get isJson =>
      this == json || this == verboseJson || this == diarizedJson;
}

/// The times a verbose transcription gives.
///
/// Spring AI (Java): the OpenAI SDK's `TimestampGranularity`.
enum OpenAiAudioTranscriptionTimestampGranularity {
  /// The words' times.
  word,

  /// The segments' times (OpenAI's default).
  segment,
}

extension on List<OpenAiAudioTranscriptionTimestampGranularity> {
  List<String> get names => [for (final granularity in this) granularity.name];
}

/// The options of OpenAI's transcription model: the model, the format of
/// the answer, the language, a prompt, the temperature, the timestamps of
/// a verbose answer, what more to include (`logprobs`), the chunking and
/// the known speakers of a diarized one.
///
/// Spring AI (Java): `OpenAiAudioTranscriptionOptions` (its connection
/// settings are `spring.ai.openai.audio.transcription.*` here, not
/// options; there is no `diarizedJsonWorkaroundEnabled`: the answer is
/// read as JSON, not by the SDK's union of types).
class OpenAiAudioTranscriptionOptions extends AudioTranscriptionOptions {
  /// Options with these values; `null` leaves a value to the model.
  const OpenAiAudioTranscriptionOptions({
    super.model,
    this.responseFormat,
    this.language,
    this.prompt,
    this.temperature,
    this.timestampGranularities,
    this.include,
    this.chunkingStrategy,
    this.knownSpeakerNames,
    this.knownSpeakerReferences,
  });

  /// The format of the answer.
  final OpenAiAudioTranscriptionResponseFormat? responseFormat;

  /// The language of the audio, in ISO-639-1 (`en`).
  final String? language;

  /// A text that guides the style, or the end of a previous segment.
  final String? prompt;

  /// The sampling temperature, 0 to 1.
  final double? temperature;

  /// The times of a `verbose_json` answer.
  final List<OpenAiAudioTranscriptionTimestampGranularity>?
  timestampGranularities;

  /// What more the answer includes: `logprobs` (with `json`).
  final List<String>? include;

  /// How the audio is cut into chunks: `auto`.
  final String? chunkingStrategy;

  /// The names of the known speakers of a diarized answer, at most 4.
  final List<String>? knownSpeakerNames;

  /// The samples of the known speakers' voices, as `data:` URLs, in the
  /// order of [knownSpeakerNames].
  final List<String>? knownSpeakerReferences;

  @override
  OpenAiAudioTranscriptionOptions mergedWith(
    AudioTranscriptionOptions? over,
  ) {
    if (over == null) {
      return this;
    }
    final own = over is OpenAiAudioTranscriptionOptions ? over : null;
    return OpenAiAudioTranscriptionOptions(
      model: over.model ?? model,
      responseFormat: own?.responseFormat ?? responseFormat,
      language: own?.language ?? language,
      prompt: own?.prompt ?? prompt,
      temperature: own?.temperature ?? temperature,
      timestampGranularities:
          own?.timestampGranularities ?? timestampGranularities,
      include: own?.include ?? include,
      chunkingStrategy: own?.chunkingStrategy ?? chunkingStrategy,
      knownSpeakerNames: own?.knownSpeakerNames ?? knownSpeakerNames,
      knownSpeakerReferences:
          own?.knownSpeakerReferences ?? knownSpeakerReferences,
    );
  }
}
