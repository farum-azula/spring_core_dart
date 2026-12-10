import 'dart:typed_data';

import 'package:spring_boot_starter_ai/src/openai_audio_speech/openai_audio_speech_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's speech (and every compatible server's), an HTTP service
/// client of the group `openai-audio-speech`: the generator writes its
/// calls. The answer is the audio's bytes, asked for as
/// `application/octet-stream` (as OpenAI's SDKs do). The path follows
/// the base URL, which holds the version. The starter's
/// `OpenAiAudioSpeechModel` is built on it; an application may replace it
/// with a `@Primary` bean of its own that delegates to this one
/// (`@Qualifier('openAiAudioSpeechApi')`).
///
/// Spring AI (Java): the OpenAI SDK's `audio().speech().create`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationOctetStream],
)
abstract interface class OpenAiAudioSpeechApi {
  /// `POST /audio/speech`: the whole audio of the text, with the answer's
  /// status and headers (its body `null` when it is empty).
  @PostExchange('/audio/speech')
  Future<ResponseEntity<Uint8List>> speech(
    @RequestBody() OpenAiSpeechRequest request,
  );

  /// `POST /audio/speech` with `stream_format: audio`: the audio's bytes
  /// as they are made. Sent once.
  @PostExchange('/audio/speech')
  Stream<List<int>> streamSpeech(@RequestBody() OpenAiSpeechRequest request);
}
