import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/document/content_formatter.dart';
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/openai_embedding/openai_embedding_api.dart';
import 'package:spring_boot_starter_ai/src/openai_embedding/openai_embedding_messages.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The embedding model on OpenAI's `/embeddings` ([OpenAiEmbeddingApi]),
/// and on every server compatible with it: the texts of a request are
/// one call, a vector each, put back in the order of the texts (a vector
/// without an index is at its position). A vector in base64 (the
/// `base64` encoding format) is read as the bytes of little-endian 32-bit
/// floats. A document is embedded as its text with the metadata of
/// [metadataMode]. A call is tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`) in the registry the model is given.
///
/// Spring AI (Java): `OpenAiEmbeddingModel` (whose SDK client retries by
/// itself, `spring.ai.openai.max-retries`; here the starter's
/// `retryTemplate`, as the other providers').
final class OpenAiEmbeddingModel extends EmbeddingModel {
  /// The model on the API client, with [defaultOptions] under every
  /// request's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  OpenAiEmbeddingModel(
    this._api,
    this.defaultOptions, {
    this.metadataMode = MetadataMode.embed,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    EmbeddingModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = EmbeddingModelObservations(
         AiProvider.openai.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  /// The lengths of the vectors of OpenAI's models, unless `dimensions`
  /// shortens them (OpenAI's embedding guide).
  static const knownDimensions = {
    'text-embedding-ada-002': 1536,
    'text-embedding-3-small': 1536,
    'text-embedding-3-large': 3072,
  };

  final OpenAiEmbeddingApi _api;

  /// The options a request's own options are merged over.
  final OpenAiEmbeddingOptions defaultOptions;

  /// The metadata a document is embedded with.
  final MetadataMode metadataMode;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final EmbeddingModelObservations _observations;

  @override
  Future<EmbeddingResponse> call(EmbeddingRequest request) =>
      _observations.call(request, defaultOptions, () => _call(request));

  Future<EmbeddingResponse> _call(EmbeddingRequest request) async {
    final options = defaultOptions.mergedWith(request.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No OpenAI embedding model: set spring.ai.openai.embedding.model '
        "(such as text-embedding-3-small) or the request's model option",
      );
    }
    if (request.inputs.isEmpty) {
      return EmbeddingResponse(const [], model: model);
    }
    final body = OpenAiEmbeddingRequest(
      model: model,
      input: request.inputs,
      encodingFormat: options.encodingFormat?.name,
      dimensions: options.dimensions,
      user: options.user,
      extra: options.extraBody,
    );
    final response = await RetryUtils.execute(
      retryTemplate,
      () => _api.embeddings(body),
    );
    if (response.data.length != request.inputs.length) {
      throw StateError(
        '${request.inputs.length} inputs, ${response.data.length} vectors',
      );
    }
    final ordered = [
      for (final (position, vector) in response.data.indexed)
        (vector.index ?? position, vector),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return EmbeddingResponse(
      [
        for (final (index, (_, vector)) in ordered.indexed)
          Embedding(_vector(vector.embedding), index: index),
      ],
      usage: switch (response.usage) {
        final usage? => Usage(
          promptTokens: usage.promptTokens ?? 0,
          totalTokens: usage.totalTokens,
          nativeUsage: usage,
        ),
        null => Usage.empty,
      },
      model: response.model ?? model,
    );
  }

  @override
  String embeddingContent(Document document) =>
      document.formattedContent(metadataMode);

  /// The length of the vectors: the configured `dimensions`, else that of
  /// a model of [knownDimensions], else that of one vector asked for once.
  @override
  Future<int> dimensions() async =>
      defaultOptions.dimensions ??
      knownDimensions[defaultOptions.model] ??
      await super.dimensions();

  static Float32List _vector(Object? embedding) => switch (embedding) {
    final List<Object?> numbers => Float32List.fromList([
      for (final number in numbers) (number! as num).toDouble(),
    ]),
    final String encoded => _decoded(base64Decode(encoded)),
    _ => throw StateError('An embedding of neither numbers nor base64'),
  };

  static Float32List _decoded(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    return Float32List.fromList([
      for (var offset = 0; offset + 4 <= bytes.length; offset += 4)
        data.getFloat32(offset, Endian.little),
    ]);
  }
}

/// How OpenAI writes the vectors.
///
/// Spring AI (Java): `OpenAiEmbeddingOptions.EncodingFormat`.
enum OpenAiEmbeddingEncodingFormat {
  /// As numbers (OpenAI's default).
  float,

  /// As the bytes of 32-bit floats in base64: a smaller answer.
  base64,
}

/// The options of OpenAI's embedding model: the model, the length of the
/// vectors (`text-embedding-3` and later), how they are written, the end
/// user, and properties of a compatible server's own.
///
/// Spring AI (Java): `OpenAiEmbeddingOptions` (its connection settings
/// are `spring.ai.openai.embedding.*` here, not options).
class OpenAiEmbeddingOptions extends EmbeddingOptions {
  /// Options with these values; `null` leaves a value to the model.
  const OpenAiEmbeddingOptions({
    super.model,
    super.dimensions,
    this.encodingFormat,
    this.user,
    this.extraBody = const {},
  });

  /// How the vectors are written.
  final OpenAiEmbeddingEncodingFormat? encodingFormat;

  /// A stable id of the end user, for OpenAI's abuse checks.
  final String? user;

  /// Properties written into the request as they are, such as a
  /// compatible server's own; merged with a request's, its own winning.
  final Map<String, Object?> extraBody;

  @override
  OpenAiEmbeddingOptions mergedWith(EmbeddingOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is OpenAiEmbeddingOptions ? over : null;
    return OpenAiEmbeddingOptions(
      model: over.model ?? model,
      dimensions: over.dimensions ?? dimensions,
      encodingFormat: own?.encodingFormat ?? encodingFormat,
      user: own?.user ?? user,
      extraBody: {...extraBody, ...?own?.extraBody},
    );
  }
}
