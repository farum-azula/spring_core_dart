import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_chat_options.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_model_manager.dart';

/// The `spring.ai.ollama.*` properties: where Ollama is, the key of its
/// cloud, the chat model's settings and what is pulled at startup.
///
/// ```yaml
/// spring:
///   ai:
///     model:
///       chat: ollama
///     ollama:
///       chat:
///         model: qwen3:8b
///         num-ctx: 8192
///         think: low
///       init:
///         pull-model-strategy: when-missing # default: never
/// ```
///
/// Spring AI (Java): `OllamaConnectionProperties`, `OllamaChatProperties`
/// (`spring.ai.ollama.chat.*`, without the `.options` segment of 1.x)
/// and `OllamaInitializationProperties` (`spring.ai.ollama.init.*`).
@ConfigurationProperties('spring.ai.ollama')
class OllamaProperties {
  /// Where Ollama is: the paths `/api/chat`, `/api/tags`, ... are added to
  /// it. Default: `http://localhost:11434`; Ollama's cloud is
  /// `https://ollama.com`.
  String baseUrl = 'http://localhost:11434';

  /// The key of Ollama's cloud, sent as `Authorization: Bearer`. Default:
  /// none (a local server takes no key). Not in Spring AI 2.1.
  String? apiKey;

  /// The chat model's settings.
  OllamaChatProperties chat = OllamaChatProperties();

  /// What is pulled at startup.
  OllamaInitializationProperties init = OllamaInitializationProperties();
}

/// The `spring.ai.ollama.chat.*` properties.
class OllamaChatProperties {
  /// The model, such as `qwen3:8b`. Required: no default model.
  String? model;

  /// The format of the answers: `json`, or a JSON Schema as JSON text
  /// (`{"type":"object",...}`). Default: none (text); a prompt's schema
  /// (`entity<T>()`) wins over it.
  String? format;

  /// How long the model stays loaded after a request, such as `5m`, or
  /// `0` to unload it at once. Default: none (Ollama's, `5m`).
  String? keepAlive;

  /// Whether a conversation over the context window is cut at its start
  /// instead of refused. Default: none (Ollama's).
  bool? truncate;

  /// Whether a thinking model thinks: `true`, `false` or a level (`low`,
  /// `medium`, `high`, `max`, or one the model names). Default: none (the
  /// model's).
  String? think;

  /// Whether the model is spread over the NUMA nodes. Default: none.
  bool? useNuma;

  /// The size of the context window, in tokens. Default: none (the
  /// model's).
  int? numCtx;

  /// The prompt's tokens read at once. Default: none.
  int? numBatch;

  /// The layers put on the GPU. Default: none (as many as fit).
  int? numGpu;

  /// The GPU of a small model, among several. Default: none.
  int? mainGpu;

  /// Whether the GPU memory is spared at the cost of speed. Default: none.
  bool? lowVram;

  /// Whether the key and value cache is in 16-bit floats. Default: none.
  bool? f16Kv;

  /// Whether the logits of every token come back. Default: none.
  bool? logitsAll;

  /// Whether only the vocabulary is loaded. Default: none.
  bool? vocabOnly;

  /// Whether the model is mapped into memory. Default: none.
  bool? useMmap;

  /// Whether the model is locked in memory. Default: none.
  bool? useMlock;

  /// The CPU threads. Default: none (Ollama's choice).
  int? numThread;

  /// The tokens of the prompt's start kept when the context is full.
  /// Default: none.
  int? numKeep;

  /// The random seed. Default: none.
  int? seed;

  /// The most tokens of an answer. Default: none (no limit).
  int? numPredict;

  /// Only the most likely tokens. Default: none (the model's).
  int? topK;

  /// Nucleus sampling. Default: none (the model's).
  double? topP;

  /// The least probability of a token, relative to the most likely one.
  /// Default: none.
  double? minP;

  /// Tail free sampling (`1` off). Default: none.
  double? tfsZ;

  /// Locally typical sampling (`1` off). Default: none.
  double? typicalP;

  /// How far back repetitions are looked for. Default: none.
  int? repeatLastN;

  /// How random the answer is. Default: none (the model's).
  double? temperature;

  /// How strongly repetitions are penalized. Default: none.
  double? repeatPenalty;

  /// How much a token that appeared at all is penalized. Default: none.
  double? presencePenalty;

  /// How much a token repeated often is penalized. Default: none.
  double? frequencyPenalty;

  /// Mirostat sampling: `0` off, `1` Mirostat, `2` Mirostat 2.0. Default:
  /// none.
  int? mirostat;

  /// How coherent (lower) or diverse (higher) Mirostat keeps the answer.
  /// Default: none.
  double? mirostatTau;

  /// How fast Mirostat follows the text written. Default: none.
  double? mirostatEta;

  /// Whether the newline is penalized as a repetition. Default: none.
  bool? penalizeNewline;

  /// Texts that end the answer. Default: none.
  List<String>? stop;

  /// The chat model's default options of these properties.
  OllamaChatOptions toOptions() => OllamaChatOptions(
    model: model,
    maxTokens: numPredict,
    temperature: temperature,
    topP: topP,
    topK: topK,
    stopSequences: stop,
    frequencyPenalty: frequencyPenalty,
    presencePenalty: presencePenalty,
    format: _format(format),
    keepAlive: keepAlive,
    truncate: truncate,
    think: OllamaThinkOption.parse(think),
    useNuma: useNuma,
    numCtx: numCtx,
    numBatch: numBatch,
    numGpu: numGpu,
    mainGpu: mainGpu,
    lowVram: lowVram,
    f16Kv: f16Kv,
    logitsAll: logitsAll,
    vocabOnly: vocabOnly,
    useMmap: useMmap,
    useMlock: useMlock,
    numThread: numThread,
    numKeep: numKeep,
    seed: seed,
    minP: minP,
    tfsZ: tfsZ,
    typicalP: typicalP,
    repeatLastN: repeatLastN,
    repeatPenalty: repeatPenalty,
    mirostat: mirostat,
    mirostatTau: mirostatTau,
    mirostatEta: mirostatEta,
    penalizeNewline: penalizeNewline,
  );

  // `json` as it is; a JSON Schema's text as its map.
  static Object? _format(String? text) => switch (text?.trim()) {
    final schema? when schema.startsWith('{') =>
      (jsonDecode(schema) as Map).cast<String, Object?>(),
    final format => format,
  };
}

/// The `spring.ai.ollama.init.*` properties: what is pulled at startup.
///
/// Spring AI (Java): `OllamaInitializationProperties`.
class OllamaInitializationProperties {
  /// When the models are pulled: `always`, `when-missing` or `never`.
  /// Default: `never`: nothing is downloaded unless asked.
  PullModelStrategy pullModelStrategy = PullModelStrategy.never;

  /// How long a pull may wait for its next line of progress. Default: 5
  /// minutes.
  Duration timeout = const Duration(minutes: 5);

  /// How many times a failed pull is tried again. Default: 0.
  int maxRetries = 0;

  /// The chat model's pull.
  OllamaModelTypeInit chat = OllamaModelTypeInit();

  /// The embedding model's pull (`spring.ai.ollama.init.embedding.*`,
  /// read by the embedding model).
  OllamaModelTypeInit embedding = OllamaModelTypeInit();

  /// The decision model's pull (`spring.ai.ollama.init.decision.*`, read
  /// by the decision model).
  OllamaModelTypeInit decision = OllamaModelTypeInit();

  /// The options of the pulls of [models].
  ModelManagementOptions toOptions(OllamaModelTypeInit models) =>
      ModelManagementOptions(
        pullModelStrategy: models.include
            ? pullModelStrategy
            : PullModelStrategy.never,
        additionalModels: models.additionalModels,
        timeout: timeout,
        maxRetries: maxRetries,
      );
}

/// The `spring.ai.ollama.init.chat.*`, `.embedding.*` and `.decision.*`
/// properties.
///
/// Spring AI (Java): `OllamaInitializationProperties.ModelTypeInit`.
class OllamaModelTypeInit {
  /// Whether the model is pulled. Default: `true` (when
  /// `pull-model-strategy` pulls at all).
  bool include = true;

  /// Models pulled with it. Default: none.
  List<String> additionalModels = [];
}
