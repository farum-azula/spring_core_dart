import 'package:spring_boot_starter_ai/src/ollama/ollama_messages.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_models_api.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Ollama's API, an HTTP service client of the group `ollama`: the
/// generator writes its calls. The starter's `OllamaChatModel` is built on
/// it; an application may replace it with a `@Primary` bean of its own
/// that delegates to this one (`@Qualifier('ollamaApi')`) when the API
/// changes.
///
/// A streamed answer is newline-delimited JSON, not server-sent events:
/// it is read as the bytes of the body, and the model reads each line's
/// JSON itself.
///
/// Spring AI (Java): `OllamaApi`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class OllamaApi implements OllamaModelsApi {
  /// `POST /api/chat` with `stream: false`: the model's whole answer to
  /// [request], with its status and headers.
  @PostExchange('/api/chat')
  Future<ResponseEntity<OllamaChatResponse>> chat(
    @RequestBody() OllamaChatRequest request,
  );

  /// `POST /api/chat` with `stream: true`: the answer as
  /// newline-delimited JSON, one `OllamaChatResponse` a line, the last one
  /// `done`. Sent once: the bytes are never asked for again.
  @PostExchange.of(url: '/api/chat', accept: [MediaType.applicationNdjson])
  Stream<List<int>> streamChat(@RequestBody() OllamaChatRequest request);
}
