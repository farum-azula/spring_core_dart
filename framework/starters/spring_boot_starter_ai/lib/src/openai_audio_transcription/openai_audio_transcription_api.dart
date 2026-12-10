import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's transcriptions (and every compatible server's), an HTTP
/// service client of the group `openai-audio-transcription`: the
/// generator writes its calls, each a `multipart/form-data` upload of the
/// audio `file` and the settings as form fields (a list as one field
/// `name[]` per item, a `null` one left out). The path follows the base
/// URL, which holds the version. The starter's
/// `OpenAiAudioTranscriptionModel` is built on it; an application may
/// replace it with a `@Primary` bean of its own that delegates to this
/// one (`@Qualifier('openAiAudioTranscriptionApi')`).
///
/// The answer is read as text: JSON for `json`, `verbose_json` and
/// `diarized_json` (the model reads it), the transcript itself for
/// `text`, `srt` and `vtt`.
///
/// Spring AI (Java): the OpenAI SDK's `audio().transcriptions()`.
@HttpExchange.of(accept: [MediaType.applicationJson, MediaType.textPlain])
abstract interface class OpenAiAudioTranscriptionApi {
  /// `POST /audio/transcriptions`: the text of the audio [file], with
  /// the answer's status and headers (its body `null` when it is empty).
  @PostExchange.of(
    url: '/audio/transcriptions',
    contentType: MediaType.multipartFormData,
  )
  Future<ResponseEntity<String>> transcriptions(
    @RequestPart('file') MultipartFile file,
    @RequestPart('model') String model, {
    @RequestPart('response_format') String? responseFormat,
    @RequestPart('language') String? language,
    @RequestPart('prompt') String? prompt,
    @RequestPart('temperature') double? temperature,
    @RequestPart('timestamp_granularities[]')
    List<String>? timestampGranularities,
    @RequestPart('include[]') List<String>? include,
    @RequestPart('chunking_strategy') String? chunkingStrategy,
    @RequestPart('known_speaker_names[]') List<String>? knownSpeakerNames,
    @RequestPart('known_speaker_references[]')
    List<String>? knownSpeakerReferences,
  });

  /// `POST /audio/transcriptions` with `stream=true`: the text as
  /// server-sent events, each an event's JSON. Sent once: a `POST` stream
  /// never reconnects by itself.
  @PostExchange.of(
    url: '/audio/transcriptions',
    contentType: MediaType.multipartFormData,
    accept: [MediaType.textEventStream],
  )
  EventStream<String> streamTranscriptions(
    @RequestPart('file') MultipartFile file,
    @RequestPart('model') String model,
    @RequestPart('stream') bool stream, {
    @RequestPart('response_format') String? responseFormat,
    @RequestPart('language') String? language,
    @RequestPart('prompt') String? prompt,
    @RequestPart('temperature') double? temperature,
    @RequestPart('timestamp_granularities[]')
    List<String>? timestampGranularities,
    @RequestPart('include[]') List<String>? include,
    @RequestPart('chunking_strategy') String? chunkingStrategy,
    @RequestPart('known_speaker_names[]') List<String>? knownSpeakerNames,
    @RequestPart('known_speaker_references[]')
    List<String>? knownSpeakerReferences,
  });
}
