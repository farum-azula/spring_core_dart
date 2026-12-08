import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model.dart';

/// What a document embedding model is asked: the [inputs] documents (a
/// text, an image, a video: each one vector) and the [options].
///
/// Spring AI (Java): `DocumentEmbeddingRequest` (`getInstructions()`,
/// `getOptions()`).
final class DocumentEmbeddingRequest {
  /// The request of [inputs] with [options].
  DocumentEmbeddingRequest(List<Document> inputs, {this.options})
    : inputs = List.unmodifiable(inputs);

  /// The documents, in order.
  final List<Document> inputs;

  /// The options, or `null` for the model's defaults.
  final EmbeddingOptions? options;
}

/// Turns documents, of text or of media, into vectors: a multimodal
/// embedding model, which embeds a document's file where an
/// `EmbeddingModel` embeds texts.
///
/// No provider of this starter has one; an application's own model (a
/// multimodal engine) implements it.
///
/// Spring AI (Java): `DocumentEmbeddingModel` (`call`, `dimensions()`;
/// Vertex AI's multimodal embedding model is Spring AI's only one).
abstract interface class DocumentEmbeddingModel {
  /// The vectors of [request]'s documents, in order.
  Future<EmbeddingResponse> call(DocumentEmbeddingRequest request);

  /// The length of this model's vectors.
  Future<int> dimensions();
}
