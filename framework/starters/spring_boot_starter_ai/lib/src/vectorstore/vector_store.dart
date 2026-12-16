import 'dart:math' as math;
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show FileSystemResource, ObservationRegistry, Resource, SpringLog;
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model.dart';
import 'package:spring_boot_starter_ai/src/etl/etl.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/filter.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/simple_vector_store_content.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/vector_store_file.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/vector_store_observation.dart';

/// What a similarity search asks for: the [query] text, at most [topK]
/// documents scoring at least [similarityThreshold], those whose metadata
/// passes [filterExpression].
///
/// ```dart
/// Future<List<Document>> findClassics(VectorStore books) =>
///     books.similaritySearch(
///       SearchRequest(
///         query: 'a novel about manners and marriage',
///         topK: 3,
///         similarityThreshold: 0.6,
///         filterExpression: const FilterExpressionTextParser().parse(
///           'year < 1900',
///         ),
///       ),
///     );
/// ```
///
/// A search refuses a negative [topK] and a [similarityThreshold] out of
/// 0 to 1 with an [ArgumentError].
///
/// Spring AI (Java): `SearchRequest` (`DEFAULT_TOP_K` 4, threshold 0.0).
final class SearchRequest {
  /// The search of [query].
  const SearchRequest({
    this.query = '',
    this.topK = defaultTopK,
    this.similarityThreshold = 0,
    this.filterExpression,
  });

  /// The documents returned by default.
  static const defaultTopK = 4;

  /// The text the documents are compared with.
  final String query;

  /// The most documents returned.
  final int topK;

  /// The lowest score kept, 0 to 1; 0 keeps all (but those scoring
  /// below 0).
  final double similarityThreshold;

  /// The filter of the documents' metadata, or `null` for none.
  final FilterExpression? filterExpression;

  /// This request with other values.
  SearchRequest copyWith({
    String? query,
    int? topK,
    double? similarityThreshold,
    FilterExpression? filterExpression,
  }) => SearchRequest(
    query: query ?? this.query,
    topK: topK ?? this.topK,
    similarityThreshold: similarityThreshold ?? this.similarityThreshold,
    filterExpression: filterExpression ?? this.filterExpression,
  );

  /// Throws an [ArgumentError] for a negative [topK] or a
  /// [similarityThreshold] out of 0 to 1.
  void check() {
    if (topK < 0) {
      throw ArgumentError.value(topK, 'topK', 'must not be negative');
    }
    if (!(similarityThreshold >= 0 && similarityThreshold <= 1)) {
      throw ArgumentError.value(
        similarityThreshold,
        'similarityThreshold',
        'must be from 0 to 1',
      );
    }
  }
}

/// Finds the documents closest to a query.
///
/// Spring AI (Java): `VectorStoreRetriever`.
abstract interface class VectorStoreRetriever {
  /// The documents of [request], the closest first, each with its score.
  Future<List<Document>> similaritySearch(SearchRequest request);
}

/// A store of documents searched by the meaning of their text: documents
/// are added with their vectors (from an `EmbeddingModel`) and found by
/// the closeness of their vectors to a query's.
///
/// No store of a database ships with the starter: an application writes
/// its own on [AbstractVectorStore] (and checks it with the contract
/// tests), or uses [SimpleVectorStore] in memory.
///
/// It is a [DocumentWriter]: an ETL pipeline's documents are written to
/// it with [add].
///
/// Spring AI (Java): `VectorStore` (`add`, `upsert` (2.1), `delete` by ids
/// or by a filter, `similaritySearch`, and 2.1's search by a vector; a
/// `DocumentWriter`).
abstract interface class VectorStore
    implements VectorStoreRetriever, DocumentWriter {
  /// The store's name, for logs and observations.
  String get name;

  /// Adds [documents], their vectors computed by the store's model.
  Future<void> add(List<Document> documents);

  /// Adds or replaces [documents] whose vectors are already known.
  Future<void> upsert(List<EmbeddedDocument> documents);

  /// Removes the documents of [ids].
  Future<void> delete(List<String> ids);

  /// Removes the documents whose metadata passes [filter].
  Future<void> deleteWhere(FilterExpression filter);

  /// The documents closest to [vector] (a vector computed elsewhere), as
  /// [request] limits them; its query is not used.
  Future<List<Document>> similaritySearchByVector(
    Float32List vector,
    SearchRequest request,
  );
}

/// A document with its vector: a vector computed elsewhere, so not
/// trusted; an empty one, or one with a NaN or an infinity, is an
/// [ArgumentError] (it would make every search's scores meaningless).
/// The vector is copied.
///
/// Spring AI (Java): `EmbeddedDocument` (2.1).
final class EmbeddedDocument {
  /// The [document] and its [vector].
  EmbeddedDocument(this.document, Float32List vector)
    : vector = Float32List.fromList(checkVector(vector, 'vector'));

  /// The document.
  final Document document;

  /// Its vector.
  final Float32List vector;

  /// [vector], unless it is empty or has a value that is not finite (an
  /// [ArgumentError] naming [name]).
  static Float32List checkVector(Float32List vector, String name) {
    if (vector.isEmpty) {
      throw ArgumentError.value(vector, name, 'must not be empty');
    }
    for (final value in vector) {
      if (!value.isFinite) {
        throw ArgumentError.value(
          vector,
          name,
          'must have only finite values; found ${value.isNaN ? 'NaN' : value}',
        );
      }
    }
    return vector;
  }
}

/// A store written as three methods ([doUpsert], [doDelete], [doSearch]),
/// and [doDeleteWhere] for a delete by a filter: the vectors of added
/// documents and of queries come from [embeddingModel], in the batches of
/// [batchingStrategy] (64 documents at a time when none is given; Spring
/// AI's default, `TokenCountBatchingStrategy`, counts with a tokenizer,
/// which is only in the builds that name one), each batch given to the
/// model's `embedDocuments`, so the model knows the documents' ids.
///
/// Each operation is an observation of [observationRegistry]
/// (`db.vector.client.operation`, named by [observationConvention]), set
/// from [observationContext]; with none, nothing is observed.
///
/// ```dart
/// import 'dart:typed_data';
///
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
///
/// /// The notes' vectors, kept in a map (a database in a real store).
/// final class NotesStore extends AbstractVectorStore {
///   NotesStore(super.embeddingModel);
///
///   final _notes = <String, EmbeddedDocument>{};
///
///   @override
///   Future<void> doUpsert(List<EmbeddedDocument> documents) async {
///     for (final note in documents) {
///       _notes[note.document.id] = note;
///     }
///   }
///
///   @override
///   Future<void> doDelete(List<String> ids) async =>
///       ids.forEach(_notes.remove);
///
///   @override
///   Future<List<Document>> doSearch(
///     Float32List vector,
///     SearchRequest request,
///   ) async {
///     final filter = request.filterExpression;
///     final found = [
///       for (final EmbeddedDocument(:document, vector: noteVector)
///           in _notes.values)
///         if (filter == null || filterMatches(filter, document.metadata))
///           document.copyWith(score: cosineSimilarity(vector, noteVector)),
///     ];
///     return (found
///           ..removeWhere((note) => note.score! < request.similarityThreshold)
///           ..sort((a, b) => b.score!.compareTo(a.score!)))
///         .take(request.topK)
///         .toList();
///   }
/// }
/// ```
///
/// Spring AI (Java): `AbstractObservationVectorStore` (`doAdd`,
/// `doDelete`, `doSimilaritySearch`, `createObservationContextBuilder`).
abstract class AbstractVectorStore implements VectorStore {
  /// A store on [embeddingModel], observed in [observationRegistry] (none
  /// by default).
  AbstractVectorStore(
    this.embeddingModel, {
    BatchingStrategy? batchingStrategy,
    ObservationRegistry? observationRegistry,
    VectorStoreObservationConvention? observationConvention,
  }) : batchingStrategy = batchingStrategy ?? const _DocumentBatches(64),
       observationRegistry = observationRegistry ?? ObservationRegistry.noop,
       observationConvention =
           observationConvention ??
           const DefaultVectorStoreObservationConvention();

  /// What computes the vectors.
  final EmbeddingModel embeddingModel;

  /// How the added documents are batched for [embeddingModel].
  final BatchingStrategy batchingStrategy;

  /// Where the operations are observed.
  final ObservationRegistry observationRegistry;

  /// What the observations are called and tagged with.
  final VectorStoreObservationConvention observationConvention;

  @override
  String get name => runtimeType.toString();

  /// The context of an observation of [operation]: the store's name as
  /// `db.system` unless a store says more (its `VectorStoreProvider`, its
  /// collection, its similarity metric).
  ///
  /// Spring AI (Java): `createObservationContextBuilder(operationName)`.
  VectorStoreObservationContext observationContext(
    VectorStoreObservationOperation operation,
  ) => VectorStoreObservationContext(name, operation.value);

  /// Removes the documents whose metadata passes [filter]; a store that
  /// cannot throws an `UnsupportedError`.
  Future<void> doDeleteWhere(FilterExpression filter) =>
      throw UnsupportedError('$name does not delete by a filter');

  /// Stores [documents] (replacing those of their ids).
  Future<void> doUpsert(List<EmbeddedDocument> documents);

  /// Removes the documents of [ids].
  Future<void> doDelete(List<String> ids);

  /// The documents closest to [vector], as [request] limits them, with
  /// their scores (1 the closest, 0 unrelated).
  Future<List<Document>> doSearch(Float32List vector, SearchRequest request);

  @override
  Future<void> add(List<Document> documents) =>
      _observed(VectorStoreObservationOperation.add, null, () async {
        for (final batch in batchingStrategy.batch(documents)) {
          final vectors = await embeddingModel.embedDocuments(
            batch,
            batchingStrategy: const _OneBatch(),
          );
          await doUpsert([
            for (final (i, document) in batch.indexed)
              EmbeddedDocument(document, vectors[i]),
          ]);
        }
      });

  /// [add]s [documents].
  @override
  Future<void> write(List<Document> documents) => add(documents);

  /// Stores [documents]; none is no operation (and no observation).
  @override
  Future<void> upsert(List<EmbeddedDocument> documents) async {
    if (documents.isEmpty) {
      return;
    }
    await _observed(
      VectorStoreObservationOperation.upsert,
      null,
      () => doUpsert(documents),
    );
  }

  @override
  Future<void> delete(List<String> ids) => _observed(
    VectorStoreObservationOperation.delete,
    null,
    () => doDelete(ids),
  );

  @override
  Future<void> deleteWhere(FilterExpression filter) => _observed(
    VectorStoreObservationOperation.delete,
    null,
    () => doDeleteWhere(filter),
  );

  @override
  Future<List<Document>> similaritySearch(SearchRequest request) {
    request.check();
    return _observed(
      VectorStoreObservationOperation.query,
      request,
      () async =>
          await doSearch(await embeddingModel.embed(request.query), request),
    );
  }

  /// The documents closest to [vector], as [request] limits them; the
  /// observation's request has no query text, the search having none. A
  /// vector that is empty, or has a NaN or an infinity, is an
  /// [ArgumentError], as an [EmbeddedDocument]'s.
  @override
  Future<List<Document>> similaritySearchByVector(
    Float32List vector,
    SearchRequest request,
  ) {
    EmbeddedDocument.checkVector(vector, 'vector');
    request.check();
    return _observed(
      VectorStoreObservationOperation.query,
      request.copyWith(query: ''),
      () => doSearch(vector, request),
    );
  }

  Future<T> _observed<T>(
    VectorStoreObservationOperation operation,
    SearchRequest? request,
    Future<T> Function() work,
  ) {
    final observation = observationRegistry.observation(
      observationConvention.name,
    );
    if (observation.isNoop) {
      return work();
    }
    final context = observationContext(operation)..queryRequest = request;
    return AiObservations.run(
      observation,
      observationConvention,
      context,
      () async {
        final result = await work();
        if (result is List<Document>) {
          context.queryResponse = result;
        }
        return result;
      },
    );
  }
}

/// A store in memory: every search compares the query with every
/// document. For tests and small sets (a few thousand documents); its
/// documents go with the process unless they are saved ([save],
/// [contentAsJson]) and loaded again ([load], [loadJson]).
///
/// A found document has its score and, in its metadata, its `distance`
/// (1 - the score). Its filters are [filterMatches]'s.
///
/// The saved JSON is Spring AI's: an object of the documents by id, each
/// with its `id`, `text`, `metadata` and `embedding`, so a file saved by
/// a Java application loads here and the other way round. A document's
/// media and content formatter are not saved, as in Spring AI.
///
/// ```dart
/// Future<void> saveAndLoad(SimpleVectorStore store) async {
///   await store.save(FileSystemResource('vector-store.json'));
///   await store.load(FileSystemResource('vector-store.json'));
/// }
///
/// // Where there are no files (the web), the JSON itself, kept where the
/// // application keeps text.
/// void keepAndRestore(SimpleVectorStore store, Map<String, String> storage) {
///   storage['notes'] = store.contentAsJson();
///   store.loadJson(storage['notes']!);
/// }
/// ```
///
/// Spring AI (Java): `SimpleVectorStore` ("for testing only" there too;
/// `save(File)`, `load(File)`, `load(Resource)`).
final class SimpleVectorStore extends AbstractVectorStore {
  /// A store on [embeddingModel], observed in [observationRegistry] (none
  /// by default).
  SimpleVectorStore(
    super.embeddingModel, {
    super.batchingStrategy,
    super.observationRegistry,
    super.observationConvention,
  });

  final Map<String, EmbeddedDocument> _documents = {};

  static const _log = SpringLog('spring.ai.vectorstore');

  /// How many documents it holds.
  int get length => _documents.length;

  /// Its documents as JSON, Spring AI's format (indented as Jackson
  /// indents, each embedding on one line).
  ///
  /// Spring AI (Java): `getVectorDbAsJson()` (private there).
  String contentAsJson() => SimpleVectorStoreContent.encode(_documents.values);

  /// Replaces its documents with those of [json] ([contentAsJson]'s
  /// format, or a file Spring AI saved). JSON of another shape is a
  /// [FormatException], and the documents are left as they were.
  void loadJson(String json) {
    final documents = SimpleVectorStoreContent.decode(json);
    _documents
      ..clear()
      ..addAll({
        for (final embedded in documents) embedded.document.id: embedded,
      });
  }

  /// Writes its documents to [file] as JSON ([contentAsJson]), creating
  /// the file or replacing it. Only where there are files (not on the
  /// web: an [UnsupportedError] there).
  ///
  /// Spring AI (Java): `save(File)`.
  Future<void> save(FileSystemResource file) async {
    final existed = await writeVectorStoreFile(file.path, contentAsJson());
    _log.info(
      existed
          ? 'Overwriting existing vector store file: ${file.path}'
          : 'Creating new vector store file: ${file.path}',
    );
  }

  /// Replaces its documents with those of the JSON of [resource] (a file,
  /// an asset, an embedded resource, a URL), as [loadJson].
  ///
  /// Spring AI (Java): `load(File)`, `load(Resource)`.
  Future<void> load(Resource resource) async =>
      loadJson(await resource.readAsString());

  @override
  Future<void> doUpsert(List<EmbeddedDocument> documents) async {
    for (final document in documents) {
      _documents[document.document.id] = document;
    }
  }

  @override
  Future<void> doDelete(List<String> ids) async =>
      ids.forEach(_documents.remove);

  @override
  Future<void> doDeleteWhere(FilterExpression filter) async => _documents
      .removeWhere((_, d) => filterMatches(filter, d.document.metadata));

  /// The context of an observation of [operation]: `simple`, the
  /// collection `in-memory-map`, cosine similarity. The dimensions are
  /// not asked of the model for it.
  @override
  VectorStoreObservationContext observationContext(
    VectorStoreObservationOperation operation,
  ) => VectorStoreObservationContext(
    VectorStoreProvider.simple.value,
    operation.value,
    collectionName: 'in-memory-map',
    similarityMetric: VectorStoreSimilarityMetric.cosine.value,
  );

  @override
  Future<List<Document>> doSearch(
    Float32List vector,
    SearchRequest request,
  ) async {
    final filter = request.filterExpression;
    final scored = <Document>[];
    for (final entry in _documents.values) {
      if (filter != null && !filterMatches(filter, entry.document.metadata)) {
        continue;
      }
      final score = cosineSimilarity(vector, entry.vector);
      if (score >= request.similarityThreshold) {
        scored.add(
          entry.document.copyWith(
            score: score,
            metadata: {
              ...entry.document.metadata,
              DocumentMetadata.distance: 1 - score,
            },
          ),
        );
      }
    }
    scored.sort((a, b) => b.score!.compareTo(a.score!));
    return scored.take(request.topK).toList();
  }
}

/// The cosine of the angle between [a] and [b]: 1 the same direction, 0
/// unrelated, -1 opposite. Vectors of different lengths, and a vector of
/// zeros (it has no direction), are an [ArgumentError].
///
/// Spring AI (Java): `SimpleVectorStore.EmbeddingMath.cosineSimilarity`.
double cosineSimilarity(Float32List a, Float32List b) {
  if (a.length != b.length) {
    throw ArgumentError('Vectors of ${a.length} and ${b.length} dimensions');
  }
  var dot = 0.0;
  var normA = 0.0;
  var normB = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
    normA += a[i] * a[i];
    normB += b[i] * b[i];
  }
  if (normA == 0 || normB == 0) {
    throw ArgumentError('A vector of zeros has no direction');
  }
  return dot / (math.sqrt(normA) * math.sqrt(normB));
}

/// The documents as one batch: a batch of the store's strategy, given to
/// the model as documents, so it knows their ids.
final class _OneBatch implements BatchingStrategy {
  const _OneBatch();

  @override
  List<List<Document>> batch(List<Document> documents) => [documents];
}

/// Batches of [size] documents.
final class _DocumentBatches implements BatchingStrategy {
  const _DocumentBatches(this.size);

  final int size;

  @override
  List<List<Document>> batch(List<Document> documents) => [
    for (var start = 0; start < documents.length; start += size)
      documents.sublist(start, math.min(start + size, documents.length)),
  ];
}
