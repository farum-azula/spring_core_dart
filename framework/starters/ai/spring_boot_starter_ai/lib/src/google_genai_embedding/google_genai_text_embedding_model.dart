import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/google_genai_embedding/google_genai_embedding_api.dart';
import 'package:spring_boot_starter_ai/src/google_genai_embedding/google_genai_embedding_messages.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The embedding model on the Gemini API ([GoogleGenAiEmbeddingApi]): one
/// text is `embedContent`, several are one `batchEmbedContents` (a vector
/// each, in order). Vertex AI is not possible yet. A call is tried again
/// by [retryTemplate] and observed (`gen_ai.client.operation`) in the
/// registry the model is given.
///
/// Spring AI (Java): `GoogleGenAiTextEmbeddingModel`.
final class GoogleGenAiTextEmbeddingModel extends EmbeddingModel {
  /// The model on the API client, with [defaultOptions] under every
  /// request's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  GoogleGenAiTextEmbeddingModel(
    this._api,
    this.defaultOptions, {
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    EmbeddingModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = EmbeddingModelObservations(
         AiProvider.googleGenAi.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  final GoogleGenAiEmbeddingApi _api;

  /// The options a request's own options are merged over.
  final GoogleGenAiTextEmbeddingOptions defaultOptions;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final EmbeddingModelObservations _observations;

  @override
  Future<EmbeddingResponse> call(EmbeddingRequest request) =>
      _observations.call(request, defaultOptions, () => _call(request));

  Future<EmbeddingResponse> _call(EmbeddingRequest request) async {
    final options = defaultOptions.mergedWith(request.options);
    final name = options.model;
    if (name == null || name.isEmpty) {
      throw StateError(
        'No Google GenAI embedding model: set '
        'spring.ai.google.genai.embedding.text.model (such as '
        "gemini-embedding-001) or the request's model option",
      );
    }
    if (request.inputs.isEmpty) {
      return EmbeddingResponse(const [], model: name);
    }
    final model = name.startsWith('models/')
        ? name.substring('models/'.length)
        : name;
    // A title is for a document's text: it brings RETRIEVAL_DOCUMENT
    // when no task is set, and is refused with another (Spring AI's
    // check).
    final task =
        options.taskType ??
        (options.title == null ? null : GoogleGenAiTaskType.retrievalDocument);
    if (options.title != null &&
        task != GoogleGenAiTaskType.retrievalDocument) {
      throw ArgumentError.value(
        options.title,
        'title',
        'is only valid with the task RETRIEVAL_DOCUMENT',
      );
    }
    final config =
        options.dimensions == null &&
            task == null &&
            options.autoTruncate == null
        ? null
        : GoogleGenAiEmbedContentConfig(
            taskType: task?.value,
            title: options.title,
            outputDimensionality: options.dimensions,
            autoTruncate: options.autoTruncate,
          );
    final requests = [
      for (final input in request.inputs)
        GoogleGenAiEmbedContentRequest(
          model: 'models/$model',
          content: GoogleGenAiEmbeddingContent(
            parts: [GoogleGenAiEmbeddingPart(text: input)],
          ),
          embedContentConfig: config,
        ),
    ];
    final (vectors, usage) = await RetryUtils.execute(
      retryTemplate,
      () => requests.length == 1
          ? _one(model, requests.single)
          : _batch(model, requests),
    );
    if (vectors.length != requests.length) {
      throw StateError('${requests.length} inputs, ${vectors.length} vectors');
    }
    return EmbeddingResponse(
      [
        for (final (index, vector) in vectors.indexed)
          Embedding(Float32List.fromList(vector.values), index: index),
      ],
      usage: usage == null
          ? Usage.empty
          : Usage(
              promptTokens: usage.promptTokenCount ?? 0,
              nativeUsage: usage,
            ),
      model: model,
    );
  }

  Future<
    (List<GoogleGenAiContentEmbedding>, GoogleGenAiEmbeddingUsageMetadata?)
  >
  _one(String model, GoogleGenAiEmbedContentRequest request) async {
    final response = await _api.embedContent(model, request);
    return ([?response.embedding], response.usageMetadata);
  }

  Future<
    (List<GoogleGenAiContentEmbedding>, GoogleGenAiEmbeddingUsageMetadata?)
  >
  _batch(String model, List<GoogleGenAiEmbedContentRequest> requests) async {
    final response = await _api.batchEmbedContents(
      model,
      GoogleGenAiBatchEmbedContentsRequest(requests: requests),
    );
    return (response.embeddings, response.usageMetadata);
  }

  /// The length of the vectors: the configured `dimensions`, else that of
  /// one vector asked for once.
  @override
  Future<int> dimensions() async =>
      defaultOptions.dimensions ?? await super.dimensions();
}

/// The options of Google GenAI's embedding model: the model, the length
/// of the vectors, the task they are for, a document's title and the
/// truncation of long texts.
///
/// ```dart
/// Future<EmbeddingResponse> embedQuery(EmbeddingModel embeddings) =>
///     embeddings.call(
///       EmbeddingRequest(
///         ['Which books are about deserts?'],
///         options: const GoogleGenAiTextEmbeddingOptions(
///           taskType: GoogleGenAiTaskType.retrievalQuery,
///         ),
///       ),
///     );
/// ```
///
/// Spring AI (Java): `GoogleGenAiTextEmbeddingOptions`.
class GoogleGenAiTextEmbeddingOptions extends EmbeddingOptions {
  /// Options with these values; `null` leaves a value to the model.
  const GoogleGenAiTextEmbeddingOptions({
    super.model,
    super.dimensions,
    this.taskType,
    this.title,
    this.autoTruncate,
  });

  /// What the vectors are for (`gemini-embedding-001`; Google advises a
  /// task prefix in the text for `gemini-embedding-2`).
  final GoogleGenAiTaskType? taskType;

  /// The title of the texts, with [GoogleGenAiTaskType.retrievalDocument]
  /// (which it brings when no task is set); an [ArgumentError] with
  /// another task.
  final String? title;

  /// Whether a text over the model's limit is cut instead of refused.
  final bool? autoTruncate;

  @override
  GoogleGenAiTextEmbeddingOptions mergedWith(EmbeddingOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is GoogleGenAiTextEmbeddingOptions ? over : null;
    return GoogleGenAiTextEmbeddingOptions(
      model: over.model ?? model,
      dimensions: over.dimensions ?? dimensions,
      taskType: own?.taskType ?? taskType,
      title: own?.title ?? title,
      autoTruncate: own?.autoTruncate ?? autoTruncate,
    );
  }
}

/// What an embedding is for, so that the model makes it fit.
///
/// Spring AI (Java): `GoogleGenAiTextEmbeddingOptions.TaskType`.
enum GoogleGenAiTaskType {
  /// A query of a search.
  retrievalQuery('RETRIEVAL_QUERY'),

  /// A document a search finds.
  retrievalDocument('RETRIEVAL_DOCUMENT'),

  /// Texts compared for how alike they are.
  semanticSimilarity('SEMANTIC_SIMILARITY'),

  /// Texts to classify.
  classification('CLASSIFICATION'),

  /// Texts to cluster.
  clustering('CLUSTERING'),

  /// A question to answer.
  questionAnswering('QUESTION_ANSWERING'),

  /// A statement to check.
  factVerification('FACT_VERIFICATION'),

  /// A query of a code search.
  codeRetrievalQuery('CODE_RETRIEVAL_QUERY');

  GoogleGenAiTaskType(this.value);

  /// The API's name of the task.
  final String value;
}
