import 'dart:math' as math;
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, SpringLog;
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/supabase_embedding/supabase_ai_session.dart';
import 'package:spring_boot_starter_ai/src/tokenizer/token_encoding.dart';

/// The embedding model of the Supabase Edge Runtime: gte-small, run by
/// `Supabase.ai` in the function itself (no key, no request outside it),
/// a vector of 384 numbers a text.
///
/// The model opens its session (`new Supabase.ai.Session('gte-small')`)
/// once, when it is made, and runs the texts on it one at a time, in
/// order (`session.run(text, {mean_pool, normalize})`). Where there is no
/// `Supabase.ai` (the Dart VM, Node.js, a browser), making the model
/// throws a `StateError` that says how to run it.
///
/// gte-small reads 512 tokens of a text, [maxTextTokens] of them its own
/// (with `[CLS]` and `[SEP]`), and cuts the rest off without a word. The
/// model counts each text's tokens with [TokenEncoding.bertBaseUncased],
/// gte-small's own encoding, and when a call has texts over the limit it
/// logs one warning (`spring.ai.supabase.embedding`) that says how many,
/// which (the index of a text, the id of a document) and how many tokens
/// each has, never their text; their vectors are still returned. A
/// `TokenTextSplitter` on that encoding with a `chunkSize` of
/// [maxTextTokens] makes pieces it reads whole.
///
/// ```dart
/// import 'dart:typed_data';
///
/// import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
///
/// // In a Supabase Edge Function.
/// Future<Float32List> vectorOf(String question) =>
///     SupabaseEmbeddingModel().embed(question);
/// ```
///
/// Calls are observed (`gen_ai.client.operation`, `gen_ai.system`
/// `supabase`) in the registry the model is given; the usage is the
/// tokens gte-small read.
///
/// Spring AI (Java): no counterpart (Supabase's Edge Runtime is
/// JavaScript).
final class SupabaseEmbeddingModel extends BatchingEmbeddingModel {
  /// The model with [defaultOptions] under every request's own, on
  /// [session] (the Edge Runtime's of the options' model unless given);
  /// the calls are observed in [observationRegistry] (none by default).
  SupabaseEmbeddingModel({
    this.defaultOptions = const SupabaseEmbeddingOptions(
      model: gteSmall,
      meanPool: true,
      normalize: true,
    ),
    SupabaseAiSession? session,
    ObservationRegistry? observationRegistry,
    EmbeddingModelObservationConvention? observationConvention,
  }) : session = session ?? SupabaseAiSession(defaultOptions.model ?? gteSmall),
       _observations = EmbeddingModelObservations(
         AiProvider.supabase.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  /// The Edge Runtime's embedding model.
  static const gteSmall = 'gte-small';

  /// The length of gte-small's vectors.
  static const gteSmallDimensions = 384;

  /// The tokens of a text gte-small reads: 512 with `[CLS]` and `[SEP]`.
  static const maxTextTokens = 510;

  static const _log = SpringLog('spring.ai.supabase.embedding');

  /// The options a request's own options are merged over.
  final SupabaseEmbeddingOptions defaultOptions;

  /// What runs the texts.
  final SupabaseAiSession session;

  final EmbeddingModelObservations _observations;

  String get _model => defaultOptions.model ?? gteSmall;

  @override
  Future<List<Float32List>> embedBatch(List<String> texts) async {
    final response = await call(EmbeddingRequest(texts));
    return [for (final result in response.results) result.output];
  }

  @override
  Future<EmbeddingResponse> call(EmbeddingRequest request) async {
    final options = _optionsOf(request.options);
    final counts = _counts(request.inputs);
    _warnOfCutTexts(counts, (index) => 'text $index');
    final response = await _observations.call(
      request,
      defaultOptions,
      () => _run(request.inputs, options, counts),
    );
    return response;
  }

  @override
  Future<Float32List> embedDocument(Document document) async {
    final vectors = await _embedDocuments([
      [document],
    ], null);
    return vectors.single;
  }

  /// The vectors of [documents], in order, asked for in the batches of
  /// [batchingStrategy]; one warning for the documents over the limit of
  /// all the batches, each named by its id.
  @override
  Future<List<Float32List>> embedDocuments(
    List<Document> documents, {
    required BatchingStrategy batchingStrategy,
    EmbeddingOptions? options,
  }) => _embedDocuments(batchingStrategy.batch(documents), options);

  Future<List<Float32List>> _embedDocuments(
    List<List<Document>> batches,
    EmbeddingOptions? over,
  ) async {
    final options = _optionsOf(over);
    final documents = [for (final batch in batches) ...batch];
    final counts = _counts([
      for (final document in documents) embeddingContent(document),
    ]);
    _warnOfCutTexts(counts, (index) => 'document ${documents[index].id}');
    final vectors = <Float32List>[];
    for (final batch in batches) {
      final start = vectors.length;
      final request = EmbeddingRequest([
        for (final document in batch) embeddingContent(document),
      ], options: over);
      final response = await _observations.call(
        request,
        defaultOptions,
        () => _run(
          request.inputs,
          options,
          counts?.sublist(start, start + batch.length),
        ),
      );
      vectors.addAll([for (final result in response.results) result.output]);
    }
    return vectors;
  }

  /// gte-small's 384, without a call; with `meanPool` off, the length of
  /// one vector asked for once.
  @override
  Future<int> dimensions() {
    if (_model == gteSmall && (defaultOptions.meanPool ?? true)) {
      return Future.syncValue(gteSmallDimensions);
    }
    return super.dimensions();
  }

  SupabaseEmbeddingOptions _optionsOf(EmbeddingOptions? over) {
    final options = defaultOptions.mergedWith(over);
    if (options.model != _model) {
      throw ArgumentError(
        'The Supabase embedding model runs $_model (its session is of '
        "that model); a request's model ${options.model} cannot be run: set "
        'spring.ai.supabase.embedding.model instead',
      );
    }
    return options;
  }

  Future<EmbeddingResponse> _run(
    List<String> texts,
    SupabaseEmbeddingOptions options,
    List<int>? counts,
  ) async {
    final results = <Embedding>[];
    for (final (index, text) in texts.indexed) {
      final vector = await session.run(
        text,
        meanPool: options.meanPool ?? true,
        normalize: options.normalize ?? true,
      );
      results.add(
        Embedding(
          vector is Float32List ? vector : Float32List.fromList(vector),
          index: index,
        ),
      );
    }
    return EmbeddingResponse(
      results,
      usage: switch (counts) {
        null => Usage.empty,
        final counts => Usage(
          promptTokens: counts.fold<int>(
            0,
            (sum, count) => sum + math.min<int>(count, maxTextTokens) + 2,
          ),
        ),
      },
      model: _model,
    );
  }

  // The tokens of each text, when the model is gte-small, whose encoding
  // is known.
  List<int>? _counts(List<String> texts) {
    if (_model != gteSmall) {
      return null;
    }
    final encoding = TokenEncoding.bertBaseUncased;
    return [for (final text in texts) encoding.encode(text).length];
  }

  // One warning for the texts over the limit, each named by [name] (its
  // index or its document's id) and its tokens; never its text.
  void _warnOfCutTexts(List<int>? counts, String Function(int index) name) {
    if (counts == null) {
      return;
    }
    final cut = [
      for (final (index, count) in counts.indexed)
        if (count > maxTextTokens) '${name(index)} ($count tokens)',
    ];
    if (cut.isEmpty) {
      return;
    }
    _log.warning(
      '${cut.length} of ${counts.length} texts '
      '${cut.length == 1 ? 'is' : 'are'} over the $maxTextTokens tokens '
      '$_model reads, which cuts the rest off: ${cut.join(', ')}. Split '
      'them with TokenTextSplitter(tokenizer: TokenEncoding.bertBaseUncased, '
      'chunkSize: $maxTextTokens), so all of each is in its vector.',
    );
  }
}

/// The options of the Supabase Edge Runtime's embedding model: the model
/// (its session's, `gte-small`), whether a text's vector is the mean of
/// its tokens' and whether it is scaled to a length of 1.
///
/// Spring AI (Java): no counterpart.
class SupabaseEmbeddingOptions extends EmbeddingOptions {
  /// Options with these values; `null` leaves a value to the model
  /// (`true` for both).
  const SupabaseEmbeddingOptions({super.model, this.meanPool, this.normalize});

  /// Whether a text's vector is the mean of its tokens' vectors
  /// (`mean_pool`); otherwise it is every token's vector, one after
  /// another.
  final bool? meanPool;

  /// Whether the vector is scaled to a length of 1 (`normalize`).
  final bool? normalize;

  @override
  SupabaseEmbeddingOptions mergedWith(EmbeddingOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is SupabaseEmbeddingOptions ? over : null;
    return SupabaseEmbeddingOptions(
      model: over.model ?? model,
      meanPool: own?.meanPool ?? meanPool,
      normalize: own?.normalize ?? normalize,
    );
  }
}
