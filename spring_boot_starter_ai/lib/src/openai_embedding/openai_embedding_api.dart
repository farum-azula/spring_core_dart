import 'package:spring_boot_starter_ai/src/openai_embedding/openai_embedding_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// OpenAI's embeddings (and every compatible server's), an HTTP service
/// client of the group `openai-embedding`: the generator writes its
/// calls. The path follows the base URL, which holds the version. The
/// starter's `OpenAiEmbeddingModel` is built on it; an application may
/// replace it with a `@Primary` bean of its own that delegates to this
/// one (`@Qualifier('openAiEmbeddingApi')`).
///
/// Spring AI (Java): the OpenAI SDK's `embeddings().create(...)`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class OpenAiEmbeddingApi {
  /// `POST /embeddings`: the vectors of the texts.
  @PostExchange('/embeddings')
  Future<OpenAiEmbeddingList> embeddings(
    @RequestBody() OpenAiEmbeddingRequest request,
  );
}
