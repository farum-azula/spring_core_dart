import 'package:spring_boot_starter_ai/src/google_genai_generate_content/generate_content_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// The Gemini API's `generateContent` for transcriptions, an HTTP service
/// client of the group `google-genai-transcription`: the generator writes
/// its calls. The path follows the base URL, which holds the version
/// (`https://generativelanguage.googleapis.com/v1beta`). The starter's
/// `GoogleGenAiTranscriptionModel` is built on it; an application may
/// replace it with a `@Primary` bean of its own that delegates to this
/// one (`@Qualifier('googleGenAiTranscriptionApi')`).
///
/// Spring AI (Java): Google's SDK
/// `client.models.generateContent(model, contents, config)`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class GoogleGenAiTranscriptionApi {
  /// `POST /models/{model}:generateContent`: the text the [model] writes
  /// of [request]'s audio, with the answer's status and headers.
  @PostExchange('/models/{model}:generateContent')
  Future<ResponseEntity<GeminiGenerateContentResponse>> generateContent(
    @PathVariable() String model,
    @RequestBody() GeminiGenerateContentRequest request,
  );
}
