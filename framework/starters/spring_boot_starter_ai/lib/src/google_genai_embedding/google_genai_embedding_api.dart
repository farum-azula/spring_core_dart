import 'package:spring_boot_starter_ai/src/google_genai_embedding/google_genai_embedding_messages.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart';

/// The Gemini API's embeddings, an HTTP service client of the group
/// `google-genai-embedding`: the generator writes its calls. The paths
/// follow the base URL, which holds the version
/// (`https://generativelanguage.googleapis.com/v1beta`). The starter's
/// `GoogleGenAiTextEmbeddingModel` is built on it; an application may
/// replace it with a `@Primary` bean of its own that delegates to this one
/// (`@Qualifier('googleGenAiEmbeddingApi')`).
///
/// Spring AI (Java): Google's SDK
/// `client.models.embedContent(model, texts, config)`.
@HttpExchange.of(
  contentType: MediaType.applicationJson,
  accept: [MediaType.applicationJson],
)
abstract interface class GoogleGenAiEmbeddingApi {
  /// `POST /models/{model}:embedContent`: the vector of one content.
  @PostExchange('/models/{model}:embedContent')
  Future<GoogleGenAiEmbedContentResponse> embedContent(
    @PathVariable() String model,
    @RequestBody() GoogleGenAiEmbedContentRequest request,
  );

  /// `POST /models/{model}:batchEmbedContents`: the vectors of several
  /// contents, in order.
  @PostExchange('/models/{model}:batchEmbedContents')
  Future<GoogleGenAiBatchEmbedContentsResponse> batchEmbedContents(
    @PathVariable() String model,
    @RequestBody() GoogleGenAiBatchEmbedContentsRequest request,
  );
}
