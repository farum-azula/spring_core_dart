import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// The Gemini API's `generateContent` for speech (Gemini-TTS), an HTTP
/// service client of the group `google-genai-tts`: the generator writes
/// its calls. The path follows the base URL, which holds the version
/// (`https://generativelanguage.googleapis.com/v1beta`). The starter's
/// `GoogleGenAiTextToSpeechModel` is built on it; an application may
/// replace it with a `@Primary` bean of its own that delegates to this
/// one (`@Qualifier('googleGenAiTextToSpeechApi')`).
///
/// Spring AI (Java): Google's SDK
/// `client.models.generateContent(model, contents, config)`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class GoogleGenAiTextToSpeechApi {
  /// `POST /models/{model}:generateContent`: the audio the [model] says
  /// [request]'s text in, with the answer's status and headers.
  @PostExchange('/models/{model}:generateContent')
  Future<ResponseEntity<GeminiGenerateContentResponse>> generateContent(
    @PathVariable() String model,
    @RequestBody() GeminiGenerateContentRequest request,
  );
}
