import 'dart:typed_data';

import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/document/content_formatter.dart';
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/tokenizer.dart';

/// The options of an embedding call.
///
/// Spring AI (Java): `EmbeddingOptions` (`getModel()`, `getDimensions()`).
class EmbeddingOptions {
  /// Options with these values; `null` leaves a value to the model.
  const EmbeddingOptions({this.model, this.dimensions});

  /// The model, such as `text-embedding-3-small`.
  final String? model;

  /// The length of the vectors, for models that can shorten them.
  final int? dimensions;

  /// These options with every value [over] sets.
  EmbeddingOptions mergedWith(EmbeddingOptions? over) => over == null
      ? this
      : EmbeddingOptions(
          model: over.model ?? model,
          dimensions: over.dimensions ?? dimensions,
        );
}

/// What an embedding model is asked: [inputs] and the [options].
///
/// Spring AI (Java): `EmbeddingRequest`.
final class EmbeddingRequest {
  /// The request of [inputs] with [options].
  EmbeddingRequest(List<String> inputs, {this.options})
    : inputs = List.unmodifiable(inputs);

  /// The texts, in order.
  final List<String> inputs;

  /// The options, or `null` for the model's defaults.
  final EmbeddingOptions? options;
}

/// One vector of a response, for the input at [index].
///
/// Spring AI (Java): `Embedding` (`getOutput()`, `getIndex()`).
final class Embedding {
  /// The vector [output] of the input at [index].
  const Embedding(this.output, {required this.index});

  /// The vector.
  final Float32List output;

  /// The input it is of.
  final int index;
}

/// An embedding model's answer: a vector per input, and the usage.
///
/// Spring AI (Java): `EmbeddingResponse`.
final class EmbeddingResponse {
  /// The response of [results] with [usage] and [model].
  EmbeddingResponse(
    List<Embedding> results, {
    this.usage = Usage.empty,
    this.model,
  }) : results = List.unmodifiable(results);

  /// The vectors, in the order of the inputs.
  final List<Embedding> results;

  /// The tokens used.
  final Usage usage;

  /// The model that answered.
  final String? model;
}

/// Turns texts into vectors whose closeness says how close their meanings
/// are: what a vector store searches by.
///
/// A model is [call]; the rest is made of it, as Spring AI's default
/// methods are, and a model may make any of them better.
///
/// Each provider that has one gives a bean (`openAiEmbeddingModel`,
/// `ollamaEmbeddingModel`, ...); a local engine is an application's own
/// bean of this type (`BatchingEmbeddingModel` makes it short).
///
/// Spring AI (Java): `EmbeddingModel` (`call`, `embed(String)`,
/// `embed(List<String>)`, `embed(Document)`, `getEmbeddingContent`,
/// `embed(List<Document>, EmbeddingOptions, BatchingStrategy)`,
/// `embedForResponse`, `dimensions()`).
abstract class EmbeddingModel {
  /// A model.
  EmbeddingModel();

  int? _dimensions;

  /// The vectors of [request]'s inputs.
  Future<EmbeddingResponse> call(EmbeddingRequest request);

  /// The vector of [text].
  Future<Float32List> embed(String text) async =>
      (await embedAll([text])).single;

  /// The vectors of [texts], in order.
  Future<List<Float32List>> embedAll(List<String> texts) async => [
    for (final embedding in (await embedForResponse(texts)).results)
      embedding.output,
  ];

  /// The vector of [document], of its [embeddingContent].
  Future<Float32List> embedDocument(Document document) =>
      embed(embeddingContent(document));

  /// What of [document] its vector is made of: its text, unless a model
  /// says otherwise (its formatted content with some metadata, for one).
  String embeddingContent(Document document) => document.text;

  /// The vectors of [documents], in order, asked for in the batches of
  /// [batchingStrategy].
  Future<List<Float32List>> embedDocuments(
    List<Document> documents, {
    required BatchingStrategy batchingStrategy,
    EmbeddingOptions? options,
  }) async {
    final vectors = <Float32List>[];
    for (final batch in batchingStrategy.batch(documents)) {
      final response = await call(
        EmbeddingRequest([
          for (final document in batch) embeddingContent(document),
        ], options: options),
      );
      if (response.results.length != batch.length) {
        throw StateError(
          '${batch.length} documents, ${response.results.length} vectors',
        );
      }
      vectors.addAll([for (final result in response.results) result.output]);
    }
    return vectors;
  }

  /// The whole response of [texts], usage included.
  Future<EmbeddingResponse> embedForResponse(List<String> texts) =>
      call(EmbeddingRequest(texts));

  /// The length of this model's vectors (of one vector asked for once,
  /// unless the model knows it).
  Future<int> dimensions() async =>
      _dimensions ??= (await embed('Test String')).length;
}

/// An [EmbeddingModel] written as one method, [embedBatch].
///
/// ```dart
/// import 'dart:typed_data';
///
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
///
/// // How often each letter appears: a stand-in for an engine on the device.
/// @Component()
/// class LetterEmbeddings extends BatchingEmbeddingModel {
///   @override
///   Future<List<Float32List>> embedBatch(List<String> texts) async => [
///     for (final text in texts) _letters(text.toLowerCase()),
///   ];
///
///   static Float32List _letters(String text) {
///     final counts = Float32List(26);
///     for (final unit in text.codeUnits) {
///       if (unit >= 0x61 && unit <= 0x7a) {
///         counts[unit - 0x61]++;
///       }
///     }
///     return counts;
///   }
/// }
/// ```
abstract class BatchingEmbeddingModel extends EmbeddingModel {
  /// A model.
  BatchingEmbeddingModel();

  /// The vectors of [texts], in order.
  Future<List<Float32List>> embedBatch(List<String> texts);

  @override
  Future<EmbeddingResponse> call(EmbeddingRequest request) async {
    final vectors = await embedBatch(request.inputs);
    return EmbeddingResponse([
      for (final (index, vector) in vectors.indexed)
        Embedding(vector, index: index),
    ]);
  }

  @override
  Future<List<Float32List>> embedAll(List<String> texts) => embedBatch(texts);
}

/// Cuts documents into the batches an embedding model is asked for at
/// once.
///
/// Spring AI (Java): `BatchingStrategy`.
abstract interface class BatchingStrategy {
  /// [documents] in batches, in order.
  List<List<Document>> batch(List<Document> documents);
}

/// Batches of at most `maxInputTokenCount` tokens less a reserve
/// (`reservePercentage` of them; what is left is [maxInputTokenCount]),
/// each document counted by
/// [tokenCountEstimator] as [contentFormatter] writes it with the metadata
/// of [metadataMode]. A document over the limit alone is refused.
///
/// ```dart
/// import 'dart:typed_data';
///
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
///
/// Future<List<Float32List>> embedChapters(
///   EmbeddingModel model,
///   List<Document> chapters,
/// ) => model.embedDocuments(
///   chapters,
///   batchingStrategy: TokenCountBatchingStrategy(
///     TokenizerTokenCountEstimator(TokenEncoding.cl100kBase),
///   ),
/// );
/// ```
///
/// Spring AI (Java): `TokenCountBatchingStrategy` (8191 tokens, a 10 %
/// reserve, `MetadataMode.NONE`, the `CL100K_BASE` encoding: here the
/// estimator is given, so an encoding's data is only in the builds that
/// name it).
final class TokenCountBatchingStrategy implements BatchingStrategy {
  /// The strategy counting with [tokenCountEstimator].
  TokenCountBatchingStrategy(
    this.tokenCountEstimator, {
    int maxInputTokenCount = 8191,
    double reservePercentage = 0.1,
    this.contentFormatter = Document.defaultContentFormatter,
    this.metadataMode = MetadataMode.none,
  }) : maxInputTokenCount = (maxInputTokenCount * (1 - reservePercentage))
           .round() {
    if (maxInputTokenCount <= 0) {
      throw ArgumentError.value(
        maxInputTokenCount,
        'maxInputTokenCount',
        'must be above 0',
      );
    }
    if (reservePercentage < 0 || reservePercentage >= 1) {
      throw ArgumentError.value(
        reservePercentage,
        'reservePercentage',
        'must be from 0 to below 1',
      );
    }
  }

  /// What counts a document's tokens.
  final TokenCountEstimator tokenCountEstimator;

  /// The tokens of a batch at most, the reserve taken off.
  final int maxInputTokenCount;

  /// How a document is written to be counted.
  final ContentFormatter contentFormatter;

  /// The metadata counted with it.
  final MetadataMode metadataMode;

  @override
  List<List<Document>> batch(List<Document> documents) {
    final batches = <List<Document>>[];
    var batch = <Document>[];
    var tokens = 0;
    for (final document in documents) {
      final count = tokenCountEstimator.estimate(
        document.formattedContentWith(contentFormatter, metadataMode),
      );
      if (count > maxInputTokenCount) {
        throw ArgumentError(
          'The document ${document.id} is $count tokens, over the '
          '$maxInputTokenCount of a batch',
        );
      }
      tokens += count;
      if (tokens > maxInputTokenCount) {
        batches.add(batch);
        batch = <Document>[];
        tokens = count;
      }
      batch.add(document);
    }
    if (batch.isNotEmpty) {
      batches.add(batch);
    }
    return batches;
  }
}
