import 'package:spring_boot_starter_ai/src/ollama/ollama_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// The calls of Ollama's API that manage its models: which it has, a pull
/// and a deletion. `OllamaApi` and `OllamaEmbeddingApi` have them, so
/// that each model's `OllamaModelManager` works on its own client.
///
/// Spring AI (Java): the model calls of `OllamaApi` (`listModels`,
/// `pullModel`, `deleteModel`).
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class OllamaModelsApi {
  /// `GET /api/tags`: the models Ollama has, with the answer's status and
  /// headers.
  @GetExchange('/api/tags')
  Future<ResponseEntity<OllamaListModelResponse>> listModels();

  /// `POST /api/pull`: the download of a model, its progress as
  /// newline-delimited JSON (one `OllamaProgressResponse` a line), read
  /// by `OllamaModelManager`.
  @PostExchange.of(url: '/api/pull', accept: [MediaType.applicationNdjson])
  Stream<List<int>> pullModel(@RequestBody() OllamaPullModelRequest request);

  /// `DELETE /api/delete`: the deletion of a model (`404` when Ollama has
  /// none of that name).
  @DeleteExchange('/api/delete')
  Future<void> deleteModel(@RequestBody() OllamaDeleteModelRequest request);
}
