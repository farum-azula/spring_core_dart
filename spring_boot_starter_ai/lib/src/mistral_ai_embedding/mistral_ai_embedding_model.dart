import 'dart:convert';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/document/content_formatter.dart';
import 'package:spring_boot_starter_ai/src/document/document.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_embedding/mistral_ai_embedding_api.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai_embedding/mistral_ai_embedding_messages.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The embedding model on Mistral AI's `/v1/embeddings`
/// ([MistralAiEmbeddingApi]): the texts of a request are one call, a
/// vector each, put back in the order of the texts. A vector in base64
/// (the `base64` encoding format) is read as the bytes of little-endian
/// 32-bit floats. A document is embedded as its text with the metadata
/// of [metadataMode]. A call is
/// tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`) in the registry the model is given.
///
/// Spring AI (Java): `MistralAiEmbeddingModel`.
final class MistralAiEmbeddingModel extends EmbeddingModel {
  /// The model on the API client, with [defaultOptions] under every
  /// request's own; [retryTemplate] is `RetryUtils.defaultRetryTemplate`
  /// unless given; the calls are observed in [observationRegistry] (none
  /// by default).
  MistralAiEmbeddingModel(
    this._api,
    this.defaultOptions, {
    this.metadataMode = MetadataMode.embed,
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    EmbeddingModelObservationConvention? observationConvention,
  }) : retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = EmbeddingModelObservations(
         AiProvider.mistralAi.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  /// The lengths of the vectors of Mistral's models (Spring AI's).
  static const knownDimensions = {
    'mistral-embed': 1024,
    'codestral-embed': 1536,
  };

  final MistralAiEmbeddingApi _api;

  /// The options a request's own options are merged over.
  final MistralAiEmbeddingOptions defaultOptions;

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
        'No Mistral AI embedding model: set '
        'spring.ai.mistralai.embedding.model (such as mistral-embed) or '
        "the request's model option",
      );
    }
    if (request.inputs.isEmpty) {
      return EmbeddingResponse(const [], model: model);
    }
    final body = MistralAiEmbeddingRequest(
      model: model,
      input: request.inputs,
      outputDimension: options.dimensions,
      encodingFormat: options.encodingFormat?.name,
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
    final ordered = [...response.data]
      ..sort((a, b) => (a.index ?? 0).compareTo(b.index ?? 0));
    return EmbeddingResponse(
      [
        for (final (index, vector) in ordered.indexed)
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

/// How Mistral AI writes the vectors.
///
/// Spring AI (Java): `MistralAiEmbeddingOptions.encodingFormat` (a text,
/// `float` or `base64`).
enum MistralAiEmbeddingEncodingFormat {
  /// As numbers (Mistral AI's default).
  float,

  /// As the bytes of 32-bit floats in base64: a smaller answer.
  base64,
}

/// The options of Mistral AI's embedding model: the model, the length of
/// the vectors (`output_dimension`, for a model that can shorten them)
/// and how they are written.
///
/// Spring AI (Java): `MistralAiEmbeddingOptions` (which always sends
/// `encoding_format`, `float` by default; here only when set).
class MistralAiEmbeddingOptions extends EmbeddingOptions {
  /// Options with these values; `null` leaves a value to the model.
  const MistralAiEmbeddingOptions({
    super.model,
    super.dimensions,
    this.encodingFormat,
  });

  /// How the vectors are written (`encoding_format`).
  ///
  /// Spring AI (Java): `getEncodingFormat()`.
  final MistralAiEmbeddingEncodingFormat? encodingFormat;

  @override
  MistralAiEmbeddingOptions mergedWith(EmbeddingOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is MistralAiEmbeddingOptions ? over : null;
    return MistralAiEmbeddingOptions(
      model: over.model ?? model,
      dimensions: over.dimensions ?? dimensions,
      encodingFormat: own?.encodingFormat ?? encodingFormat,
    );
  }
}
