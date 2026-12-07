import 'package:spring_boot_starter_ai/src/mistral_ai_embedding/mistral_ai_embedding_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// Mistral AI's embeddings, an HTTP service client of the group
/// `mistral-ai-embedding`: the generator writes its calls. The starter's
/// `MistralAiEmbeddingModel` is built on it; an application may replace it
/// with a `@Primary` bean of its own that delegates to this one
/// (`@Qualifier('mistralAiEmbeddingApi')`).
///
/// Spring AI (Java): `MistralAiApi.embeddings`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class MistralAiEmbeddingApi {
  /// `POST /v1/embeddings`: the vectors of the texts.
  @PostExchange('/v1/embeddings')
  Future<MistralAiEmbeddingList> embeddings(
    @RequestBody() MistralAiEmbeddingRequest request,
  );
}
