import 'package:spring_boot_starter_ai/src/google_genai/google_genai_interactions.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Google's Interactions API (the Gemini API's, not Vertex AI's), an HTTP
/// service client of the group `google-genai`: the generator writes its
/// calls. The path follows the base URL, which holds the version
/// (`https://generativelanguage.googleapis.com/v1`). The starter's
/// `GoogleGenAiChatModel` is built on it; an application may replace it
/// with a `@Primary` bean of its own that delegates to this one
/// (`@Qualifier('googleGenAiApi')`) when the API changes.
///
/// The stream is read as the text of each event: it ends with the event
/// `[DONE]`, which is no JSON, so the model reads each event's JSON itself
/// and stops at it.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class GoogleGenAiApi {
  /// `POST /interactions`: the model's whole answer to [request], with
  /// its status and headers.
  @PostExchange('/interactions')
  Future<ResponseEntity<GoogleGenAiInteraction>> createInteraction(
    @RequestBody() GoogleGenAiInteractionRequest request,
  );

  /// `POST /interactions` with `stream: true`: the answer as server-sent
  /// events, each an event's JSON and the last one `[DONE]`. Sent once: a
  /// `POST` stream never reconnects by itself.
  @PostExchange.of(url: '/interactions', accept: [MediaType.textEventStream])
  EventStream<String> streamInteraction(
    @RequestBody() GoogleGenAiInteractionRequest request,
  );
}
