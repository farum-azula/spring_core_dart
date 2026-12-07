import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationContext, ObservationHandler, SpringLog;
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/vectorstore/vector_store.dart';

/// The operations of a vector store's observations (`db.operation.name`).
///
/// Spring AI (Java): `VectorStoreObservationContext.Operation`.
enum VectorStoreObservationOperation {
  /// Documents added, their vectors computed by the store's model.
  add('add'),

  /// Documents added or replaced with their vectors.
  upsert('upsert'),

  /// Documents removed, by ids or by a filter.
  delete('delete'),

  /// A similarity search.
  query('query');

  VectorStoreObservationOperation(this.value);

  /// The operation's name.
  final String value;
}

/// The context of a vector store operation's observation: the store
/// ([databaseSystem], [collectionName], ...), the operation, and for a
/// search its request and the documents found.
///
/// Spring AI (Java): `VectorStoreObservationContext`.
final class VectorStoreObservationContext extends AiObservationContext {
  /// The context of [operationName] on the store [databaseSystem] (a
  /// `VectorStoreProvider` value).
  VectorStoreObservationContext(
    this.databaseSystem,
    this.operationName, {
    this.collectionName,
    this.dimensions,
    this.fieldName,
    this.namespace,
    this.similarityMetric,
    this.queryRequest,
  });

  /// The store, such as `simple`.
  final String databaseSystem;

  /// The operation, a [VectorStoreObservationOperation] value.
  final String operationName;

  /// The collection (or table, or index) of the store.
  String? collectionName;

  /// The length of the vectors.
  int? dimensions;

  /// The field the vectors are in.
  String? fieldName;

  /// The namespace (the database, the schema) of the store.
  String? namespace;

  /// How closeness is measured, a `VectorStoreSimilarityMetric` value.
  String? similarityMetric;

  /// What a search asks for.
  SearchRequest? queryRequest;

  /// What a search found.
  List<Document>? queryResponse;

  /// The vector store context of the observation of [context]; `null`
  /// for another observation.
  static VectorStoreObservationContext? of(ObservationContext context) =>
      switch (AiObservationContext.of(context)) {
        final VectorStoreObservationContext store => store,
        _ => null,
      };
}

/// The low-cardinality keys of a vector store operation's observation.
///
/// Spring AI (Java): `VectorStoreObservationDocumentation.
/// LowCardinalityKeyNames`.
enum VectorStoreLowCardinalityKeyNames {
  /// The kind of Spring AI's work, `vector_store`.
  springAiKind('spring.ai.kind'),

  /// The operation.
  dbOperationName('db.operation.name'),

  /// The store.
  dbSystem('db.system');

  VectorStoreLowCardinalityKeyNames(this.value);

  /// The key.
  final String value;
}

/// The high-cardinality keys of a vector store operation's observation.
///
/// Spring AI (Java): `VectorStoreObservationDocumentation.
/// HighCardinalityKeyNames`.
enum VectorStoreHighCardinalityKeyNames {
  /// The collection.
  dbCollectionName('db.collection.name'),

  /// The namespace.
  dbNamespace('db.namespace'),

  /// How closeness is measured.
  dbSearchSimilarityMetric('db.search.similarity_metric'),

  /// The length of the vectors.
  dbVectorDimensionCount('db.vector.dimension_count'),

  /// The field the vectors are in.
  dbVectorFieldName('db.vector.field_name'),

  /// The text of a search, with `includeQueryContent` only.
  dbVectorQueryContent('db.vector.query.content'),

  /// The metadata filter of a search.
  dbVectorQueryFilter('db.vector.query.filter'),

  /// The lowest score a search keeps.
  dbVectorQuerySimilarityThreshold('db.vector.query.similarity_threshold'),

  /// The most documents a search returns.
  dbVectorQueryTopK('db.vector.query.top_k');

  VectorStoreHighCardinalityKeyNames(this.value);

  /// The key.
  final String value;
}

/// What a vector store operation's observation is called and tagged with.
///
/// Spring AI (Java): `VectorStoreObservationConvention`.
abstract interface class VectorStoreObservationConvention
    implements AiObservationConvention<VectorStoreObservationContext> {}

/// Spring AI's names and tags of a vector store operation's observation:
/// `db.vector.client.operation`, contextual name `<store> <operation>`.
///
/// - Low cardinality: `spring.ai.kind` (`vector_store`), `db.system`,
///   `db.operation.name`.
/// - High cardinality: the collection, the dimensions, the field, the
///   filter, the namespace, the similarity metric, the threshold, the top
///   K; the text of a search only with [includeQueryContent].
///
/// Spring AI (Java): `DefaultVectorStoreObservationConvention` (which
/// always has the text of a search; here it is left out unless asked for,
/// as a prompt is: it is what a user wrote).
class DefaultVectorStoreObservationConvention
    implements VectorStoreObservationConvention {
  /// The convention of observations named [name]; [includeQueryContent]
  /// puts the text of a search in its keys.
  const DefaultVectorStoreObservationConvention({
    this.name = defaultName,
    this.includeQueryContent = false,
  });

  /// The observation's name by default.
  static const defaultName = 'db.vector.client.operation';

  @override
  final String name;

  /// Whether the text of a search is in its keys. Default: `false`.
  final bool includeQueryContent;

  @override
  String? contextualName(VectorStoreObservationContext context) =>
      '${context.databaseSystem} ${context.operationName}';

  @override
  Map<String, String> lowCardinalityKeyValues(
    VectorStoreObservationContext context,
  ) => {
    VectorStoreLowCardinalityKeyNames.springAiKind.value:
        SpringAiKind.vectorStore.value,
    VectorStoreLowCardinalityKeyNames.dbSystem.value: context.databaseSystem,
    VectorStoreLowCardinalityKeyNames.dbOperationName.value:
        context.operationName,
  };

  @override
  Map<String, String> highCardinalityKeyValues(
    VectorStoreObservationContext context,
  ) {
    final request = context.queryRequest;
    final query = request?.query ?? '';
    return {
      if (context.collectionName case final collection?
          when collection.isNotEmpty)
        VectorStoreHighCardinalityKeyNames.dbCollectionName.value: collection,
      if (context.dimensions case final dimensions? when dimensions > 0)
        VectorStoreHighCardinalityKeyNames.dbVectorDimensionCount.value:
            '$dimensions',
      if (context.fieldName case final field? when field.isNotEmpty)
        VectorStoreHighCardinalityKeyNames.dbVectorFieldName.value: field,
      if (request?.filterExpression case final filter?)
        VectorStoreHighCardinalityKeyNames.dbVectorQueryFilter.value: '$filter',
      if (context.namespace case final namespace? when namespace.isNotEmpty)
        VectorStoreHighCardinalityKeyNames.dbNamespace.value: namespace,
      if (includeQueryContent && query.isNotEmpty)
        VectorStoreHighCardinalityKeyNames.dbVectorQueryContent.value: query,
      if (context.similarityMetric case final metric? when metric.isNotEmpty)
        VectorStoreHighCardinalityKeyNames.dbSearchSimilarityMetric.value:
            metric,
      if (request != null && request.similarityThreshold >= 0)
        VectorStoreHighCardinalityKeyNames
                .dbVectorQuerySimilarityThreshold
                .value:
            '${request.similarityThreshold}',
      if (request != null && request.topK > 0)
        VectorStoreHighCardinalityKeyNames.dbVectorQueryTopK.value:
            '${request.topK}',
    };
  }
}

/// Logs the text of the documents every search found, at the info level:
/// on with `spring.ai.vectorstore.observations.log-query-response: true`,
/// never in production (the documents may be private).
///
/// Spring AI (Java): `VectorStoreQueryResponseObservationHandler`.
final class VectorStoreQueryResponseObservationHandler
    extends ObservationHandler {
  /// The handler, logging to [log].
  const VectorStoreQueryResponseObservationHandler({
    this.log = const SpringLog('spring.ai.vectorstore.observation'),
  });

  /// Where the documents are logged.
  final SpringLog log;

  @override
  void onStop(ObservationContext context) {
    if (VectorStoreObservationContext.of(context) case final store?) {
      final texts = [
        for (final document in store.queryResponse ?? const <Document>[])
          document.text,
      ];
      log.info(
        'Vector Store Query Response:\n'
        '${ObservabilityHelper.concatenateStrings(texts)}',
      );
    }
  }
}
