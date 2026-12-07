import 'dart:async';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show InitializingBean, ObjectMapper, ObservationRegistry, RetryTemplate;
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model.dart';
import 'package:spring_boot_starter_ai/src/embedding/embedding_model_observation.dart';
import 'package:spring_boot_starter_ai/src/observation/ai_observation_conventions.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_model_manager.dart';
import 'package:spring_boot_starter_ai/src/ollama_embedding/ollama_embedding_api.dart';
import 'package:spring_boot_starter_ai/src/ollama_embedding/ollama_embedding_messages.dart';
import 'package:spring_boot_starter_ai/src/retry/retry_utils.dart';

/// The embedding model on Ollama's `/api/embed`
/// ([OllamaEmbeddingApi]): the texts of a request are one call, a vector
/// each, in order.
///
/// As a bean, the model pulls its model at startup as its
/// [ModelManagementOptions] say (by default it pulls nothing). A call is
/// tried again by [retryTemplate] and observed
/// (`gen_ai.client.operation`) in the registry the model is given.
///
/// Spring AI (Java): `OllamaEmbeddingModel` (which does not retry; here
/// it does, as every other model of the starter).
final class OllamaEmbeddingModel extends EmbeddingModel
    implements InitializingBean {
  /// The model on the API client, with [defaultOptions] under every
  /// request's own; the `ObjectMapper` reads the progress of a pull.
  /// [retryTemplate] is `RetryUtils.defaultRetryTemplate` unless given;
  /// the calls are observed in [observationRegistry] (none by default).
  OllamaEmbeddingModel(
    this._api,
    this.defaultOptions,
    ObjectMapper mapper, {
    ModelManagementOptions modelManagementOptions =
        const ModelManagementOptions(),
    RetryTemplate? retryTemplate,
    ObservationRegistry? observationRegistry,
    EmbeddingModelObservationConvention? observationConvention,
  }) : modelManager = OllamaModelManager(_api, mapper, modelManagementOptions),
       retryTemplate = retryTemplate ?? RetryUtils.defaultRetryTemplate,
       _observations = EmbeddingModelObservations(
         AiProvider.ollama.value,
         registry: observationRegistry,
         convention: observationConvention,
       );

  final OllamaEmbeddingApi _api;

  /// The options a request's own options are merged over.
  final OllamaEmbeddingOptions defaultOptions;

  /// What pulls the model.
  final OllamaModelManager modelManager;

  /// What tries a failed call again.
  final RetryTemplate retryTemplate;

  final EmbeddingModelObservations _observations;

  /// Pulls the default model and the additional ones, as the
  /// [ModelManagementOptions] say; nothing to wait for when they pull
  /// nothing.
  @override
  FutureOr<void> afterPropertiesSet() =>
      modelManager.initialize(defaultOptions.model);

  @override
  Future<EmbeddingResponse> call(EmbeddingRequest request) =>
      _observations.call(request, defaultOptions, () => _call(request));

  Future<EmbeddingResponse> _call(EmbeddingRequest request) async {
    final options = defaultOptions.mergedWith(request.options);
    final model = options.model;
    if (model == null || model.isEmpty) {
      throw StateError(
        'No Ollama embedding model: set spring.ai.ollama.embedding.model '
        "(such as embeddinggemma) or the request's model option",
      );
    }
    if (request.inputs.isEmpty) {
      return EmbeddingResponse(const [], model: model);
    }
    final parameters = options.toMap();
    final body = OllamaEmbedRequest(
      model: model,
      input: request.inputs,
      keepAlive: options.keepAlive,
      options: parameters.isEmpty ? null : parameters,
      truncate: options.truncate,
      dimensions: options.dimensions,
    );
    final response = await RetryUtils.execute(
      retryTemplate,
      () => _api.embed(body),
    );
    if (response.embeddings.length != request.inputs.length) {
      throw StateError(
        '${request.inputs.length} inputs, '
        '${response.embeddings.length} vectors',
      );
    }
    return EmbeddingResponse(
      [
        for (final (index, vector) in response.embeddings.indexed)
          Embedding(Float32List.fromList(vector), index: index),
      ],
      usage: response.promptEvalCount == null
          ? Usage.empty
          : Usage(
              promptTokens: response.promptEvalCount!,
              nativeUsage: response,
            ),
      model: response.model ?? model,
    );
  }

  /// The length of the vectors: the configured `dimensions`, else that of
  /// one vector asked for once.
  @override
  Future<int> dimensions() async =>
      defaultOptions.dimensions ?? await super.dimensions();
}

/// The options of Ollama's embedding model: the model, the length of the
/// vectors, how long the model stays loaded, the truncation of long texts
/// and the model's parameters.
///
/// Only what is set is sent. Some of Spring AI 2.1's parameters are older
/// llama.cpp ones that recent Ollama versions skip, with a warning in the
/// server's log (`numa`, `low_vram`, `f16_kv`, `logits_all`,
/// `vocab_only`, `use_mlock`): they are here for a server that still
/// reads them.
///
/// Spring AI (Java): `OllamaEmbeddingOptions`.
class OllamaEmbeddingOptions extends EmbeddingOptions {
  /// Options with these values; `null` leaves a value to the model.
  const OllamaEmbeddingOptions({
    super.model,
    super.dimensions,
    this.keepAlive,
    this.truncate,
    this.useNuma,
    this.numCtx,
    this.numBatch,
    this.numGpu,
    this.mainGpu,
    this.lowVram,
    this.f16Kv,
    this.logitsAll,
    this.vocabOnly,
    this.useMmap,
    this.useMlock,
    this.numThread,
  });

  /// How long the model stays loaded after a request, such as `5m`.
  final String? keepAlive;

  /// Whether a text over the context window is cut (Ollama's default) or
  /// refused.
  final bool? truncate;

  /// Whether the model is spread over the NUMA nodes (`numa`).
  ///
  /// Spring AI (Java): `getUseNUMA()`.
  final bool? useNuma;

  /// The size of the context window, in tokens (`num_ctx`).
  final int? numCtx;

  /// The tokens read at once (`num_batch`).
  final int? numBatch;

  /// The layers put on the GPU (`num_gpu`).
  final int? numGpu;

  /// The GPU of a small model, among several (`main_gpu`).
  final int? mainGpu;

  /// Whether the GPU memory is spared at the cost of speed (`low_vram`).
  ///
  /// Spring AI (Java): `getLowVRAM()`.
  final bool? lowVram;

  /// Whether the key and value cache is in 16-bit floats (`f16_kv`).
  ///
  /// Spring AI (Java): `getF16KV()`.
  final bool? f16Kv;

  /// Whether the logits of every token come back (`logits_all`).
  ///
  /// Spring AI (Java): `getLogitsAll()`.
  final bool? logitsAll;

  /// Whether only the vocabulary is loaded, not the weights
  /// (`vocab_only`).
  ///
  /// Spring AI (Java): `getVocabOnly()`.
  final bool? vocabOnly;

  /// Whether the model is mapped into memory (`use_mmap`).
  final bool? useMmap;

  /// Whether the model is locked in memory, never swapped out
  /// (`use_mlock`).
  ///
  /// Spring AI (Java): `getUseMLock()`.
  final bool? useMlock;

  /// The CPU threads (`num_thread`).
  final int? numThread;

  /// The model's parameters these options set, as Ollama names them in a
  /// request's `options`.
  Map<String, Object?> toMap() => {
    'numa': ?useNuma,
    'num_ctx': ?numCtx,
    'num_batch': ?numBatch,
    'num_gpu': ?numGpu,
    'main_gpu': ?mainGpu,
    'low_vram': ?lowVram,
    'f16_kv': ?f16Kv,
    'logits_all': ?logitsAll,
    'vocab_only': ?vocabOnly,
    'use_mmap': ?useMmap,
    'use_mlock': ?useMlock,
    'num_thread': ?numThread,
  };

  @override
  OllamaEmbeddingOptions mergedWith(EmbeddingOptions? over) {
    if (over == null) {
      return this;
    }
    final own = over is OllamaEmbeddingOptions ? over : null;
    return OllamaEmbeddingOptions(
      model: over.model ?? model,
      dimensions: over.dimensions ?? dimensions,
      keepAlive: own?.keepAlive ?? keepAlive,
      truncate: own?.truncate ?? truncate,
      useNuma: own?.useNuma ?? useNuma,
      numCtx: own?.numCtx ?? numCtx,
      numBatch: own?.numBatch ?? numBatch,
      numGpu: own?.numGpu ?? numGpu,
      mainGpu: own?.mainGpu ?? mainGpu,
      lowVram: own?.lowVram ?? lowVram,
      f16Kv: own?.f16Kv ?? f16Kv,
      logitsAll: own?.logitsAll ?? logitsAll,
      vocabOnly: own?.vocabOnly ?? vocabOnly,
      useMmap: own?.useMmap ?? useMmap,
      useMlock: own?.useMlock ?? useMlock,
      numThread: own?.numThread ?? numThread,
    );
  }
}
