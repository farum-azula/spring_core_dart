import 'dart:async';
import 'dart:typed_data';

import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show InvalidDataAccessResourceUsageException;
import 'package:spring_boot_starter_supabase/src/ai/vectorstore/postgrest_filter_expression_converter.dart';
import 'package:spring_boot_starter_supabase/src/data/postgrest_answers.dart';
import 'package:spring_boot_starter_supabase/src/http/supabase_http.dart';
import 'package:spring_boot_starter_supabase/src/supabase_credentials.dart';

/// Spring AI's vector store in a table of the Supabase project with
/// pgvector, through its REST API: each document a row of [table] (its
/// id, text, JSON metadata and `embedding vector(<dimensions>)`), searched
/// by the cosine distance on an HNSW index.
///
/// A search is one call of the database function [searchFunction]
/// (`match_<table>`, a single `select` PostgreSQL inlines): the query's
/// vector in the body, the score (1 - the cosine distance) at least the
/// threshold, the filter ([PostgrestFilterExpressionConverter], Spring
/// AI's whole grammar) on its rows and top k as the limit, the closest
/// first. A found document has its score and, in its metadata, its
/// `distance`. [add] and [upsert] write the documents in one upsert per
/// batch; [delete] removes them by id ([maxIdsPerDelete] per call),
/// [deleteWhere] by a filter. Every call is made as the service role (the
/// table and the function are closed to `anon` and `authenticated`),
/// whoever is signed in.
///
/// The vectors have [dimensions] values (1 to [maxDimensions], what an
/// HNSW index takes): unset, the embedding model's, asked at the start;
/// set, checked against the model's then. The table, its index and the
/// function come from the application's migration, which
/// `dart run spring_boot_starter_supabase:migrations` writes for
/// `spring.ai.vectorstore.supabase.dimensions`; the running application
/// creates nothing.
///
/// ```dart
/// final store = SupabaseVectorStore(
///   embeddingModel,
///   http: http,
///   credentials: credentials,
///   dimensions: 1536,
/// );
/// await store.add([Document('Spring for Dart', metadata: {'year': 2026})]);
/// final found = await store.similaritySearch(
///   const SearchRequest(query: 'a framework', topK: 3),
/// );
/// ```
///
/// Spring AI (Java): `PgVectorStore` (its `COSINE_DISTANCE` and `HNSW`
/// index), here over the REST API of the project.
final class SupabaseVectorStore extends AbstractVectorStore
    implements InitializingBean {
  /// The store of [table] over the REST API of [http], called as the
  /// service role of [credentials], on [embeddingModel]. Throws an
  /// [ArgumentError] when [table] is no lower-case SQL name or
  /// [dimensions] is out of 1 to [maxDimensions].
  SupabaseVectorStore(
    super.embeddingModel, {
    required this.http,
    required this.credentials,
    this.table = 'vector_store',
    this.schema,
    int? dimensions,
    super.batchingStrategy,
    super.observationRegistry,
    super.observationConvention,
  }) : _dimensions = dimensions {
    checkTableName(table);
    if (dimensions != null) {
      checkDimensions(dimensions);
    }
  }

  /// The most values of a vector: what an HNSW index of pgvector takes for
  /// the type `vector`.
  static const maxDimensions = 2000;

  /// The most ids one delete names (they go into the address).
  static const maxIdsPerDelete = 100;

  /// The property of the dimensions, named in the errors.
  static const dimensionsProperty = 'spring.ai.vectorstore.supabase.dimensions';

  static final _name = RegExp(r'^[a-z_][a-z0-9_]*$');

  static const _converter = PostgrestFilterExpressionConverter();

  /// Throws an [ArgumentError] when [table] is not a lower-case SQL name
  /// whose search function's name fits PostgreSQL's 63 characters.
  static void checkTableName(String table) {
    if (!_name.hasMatch(table) || table.length > 57) {
      throw ArgumentError.value(
        table,
        'table',
        'The table of the vector store is a lower-case SQL name (letters, '
            'digits and _) of at most 57 characters',
      );
    }
  }

  /// Throws an [ArgumentError] when [dimensions] is out of 1 to
  /// [maxDimensions].
  static void checkDimensions(int dimensions) {
    if (dimensions < 1 || dimensions > maxDimensions) {
      throw ArgumentError.value(
        dimensions,
        'dimensions',
        '$dimensionsProperty is from 1 to $maxDimensions, the most an HNSW '
            'index of pgvector takes',
      );
    }
  }

  /// The client of the project's REST API.
  final SupabaseHttp http;

  /// The credentials whose service role makes the calls.
  final SupabaseCredentials credentials;

  /// The table of the documents.
  final String table;

  /// The schema of the table and the function; `null` for the project's
  /// default.
  final String? schema;

  int? _dimensions;

  /// The length of the vectors: the one given, else the model's once
  /// [afterPropertiesSet] asked it.
  int? get dimensions => _dimensions;

  /// The search function: `match_<table>`.
  String get searchFunction => 'match_$table';

  /// Asks the embedding model the length of its vectors: the dimensions
  /// when none were given, else checked against them. Throws a
  /// [StateError] when they differ or are more than [maxDimensions].
  @override
  Future<void> afterPropertiesSet() async {
    final model = await embeddingModel.dimensions();
    final given = _dimensions;
    if (given != null && given != model) {
      throw StateError(
        '$dimensionsProperty is $given, and the embedding model makes vectors '
        'of $model values: set it to $model (and write the migration '
        'again), or use another model',
      );
    }
    if (model > maxDimensions) {
      throw StateError(
        'The embedding model makes vectors of $model values, more than the '
        '$maxDimensions an HNSW index of pgvector takes: ask the model for '
        'fewer dimensions',
      );
    }
    _dimensions = model;
  }

  @override
  VectorStoreObservationContext observationContext(
    VectorStoreObservationOperation operation,
  ) => VectorStoreObservationContext(
    VectorStoreProvider.pgVector.value,
    operation.value,
    collectionName: table,
    dimensions: _dimensions,
    fieldName: 'embedding',
    namespace: schema ?? 'public',
    similarityMetric: VectorStoreSimilarityMetric.cosine.value,
  );

  @override
  Future<void> doUpsert(List<EmbeddedDocument> documents) async {
    if (documents.isEmpty) {
      return;
    }
    final rows = [
      for (final embedded in documents)
        {
          'id': embedded.document.id,
          'content': embedded.document.text,
          'metadata': PostgrestAnswers.json(embedded.document.metadata),
          'embedding': _vector(embedded.vector),
        },
    ];
    await _send(
      HttpMethod.post,
      '/$table',
      query: const [MapEntry('on_conflict', 'id')],
      json: rows,
      prefer: 'resolution=merge-duplicates,return=minimal',
    );
  }

  @override
  Future<void> doDelete(List<String> ids) async {
    for (var from = 0; from < ids.length; from += maxIdsPerDelete) {
      final chunk = ids.sublist(
        from,
        from + maxIdsPerDelete < ids.length
            ? from + maxIdsPerDelete
            : ids.length,
      );
      await _send(
        HttpMethod.delete,
        '/$table',
        query: [MapEntry('id', 'in.(${chunk.map(_quoted).join(',')})')],
        prefer: 'return=minimal',
      );
    }
  }

  @override
  Future<void> doDeleteWhere(FilterExpression filter) async {
    await _send(
      HttpMethod.delete,
      '/$table',
      query: [MapEntry('and', '(${_converter.convert(filter)})')],
      prefer: 'return=minimal',
    );
  }

  @override
  Future<List<Document>> doSearch(
    Float32List vector,
    SearchRequest request,
  ) async {
    if (request.topK == 0) {
      return const [];
    }
    final filter = request.filterExpression;
    final response = await _send(
      HttpMethod.post,
      '/rpc/${Uri.encodeComponent(searchFunction)}',
      query: [
        MapEntry('score', 'gte.${request.similarityThreshold}'),
        if (filter != null) MapEntry('and', '(${_converter.convert(filter)})'),
        MapEntry('limit', '${request.topK}'),
      ],
      json: {'embedding': _vector(vector)},
    );
    final found = [
      for (final row in PostgrestAnswers.rowsOf(response, searchFunction))
        _document(row),
    ]..sort((a, b) => b.score!.compareTo(a.score!));
    return found;
  }

  Document _document(Map<String, Object?> row) {
    final score = (row['score']! as num).toDouble();
    final metadata = switch (row['metadata']) {
      final Map<String, Object?> map => map,
      _ => const <String, Object?>{},
    };
    return Document(
      '${row['content'] ?? ''}',
      id: '${row['id']}',
      score: score,
      metadata: {...metadata, DocumentMetadata.distance: 1 - score},
    );
  }

  // [vector] as pgvector's text, its length checked.
  String _vector(Float32List vector) {
    final expected = _dimensions;
    if (expected != null && vector.length != expected) {
      throw ArgumentError.value(
        vector.length,
        'vector',
        'A vector of ${vector.length} values for a store of $expected '
            '($dimensionsProperty)',
      );
    }
    return '[${vector.join(',')}]';
  }

  static String _quoted(String id) =>
      '"${id.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  Future<HttpResponse> _send(
    HttpMethod method,
    String path, {
    List<MapEntry<String, String>> query = const [],
    Object? json,
    String? prefer,
  }) async {
    try {
      return PostgrestAnswers.checked(
        await credentials.asServiceRole(
          () => PostgrestAnswers.guard(
            () => http.send(
              SupabaseService.rest,
              method,
              path,
              query: query,
              headers: {'Content-Profile': ?schema, 'Prefer': ?prefer},
              json: json,
            ),
          ),
        ),
        table,
      );
    } on InvalidDataAccessResourceUsageException catch (error) {
      throw StateError(
        'spring.ai.vectorstore.supabase.enabled keeps the documents in the '
        'table $table and searches them with the function $searchFunction '
        '($error): write the migration with `dart run '
        'spring_boot_starter_supabase:migrations --output '
        'supabase/migrations` and apply it',
      );
    }
  }

  @override
  String toString() => 'SupabaseVectorStore($table)';
}
