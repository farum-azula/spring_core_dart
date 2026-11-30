import 'package:spring_boot_starter_ai/src/ollama/ollama_models_api.dart';
import 'package:spring_boot_starter_ai/src/ollama_embedding/ollama_embedding_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Ollama's embeddings, an HTTP service client of the group
/// `ollama-embedding` (with the calls that manage the models): the
/// generator writes its calls. The starter's `OllamaEmbeddingModel` is
/// built on it; an application may replace it with a `@Primary` bean of
/// its own that delegates to this one (`@Qualifier('ollamaEmbeddingApi')`).
///
/// Spring AI (Java): `OllamaApi.embed` (one `OllamaApi` there serves the
/// chat and the embedding model).
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class OllamaEmbeddingApi implements OllamaModelsApi {
  /// `POST /api/embed`: the vectors of the texts, in order.
  @PostExchange('/api/embed')
  Future<OllamaEmbedResponse> embed(@RequestBody() OllamaEmbedRequest request);
}
