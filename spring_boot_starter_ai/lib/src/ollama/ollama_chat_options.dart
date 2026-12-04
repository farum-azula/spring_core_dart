import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The options of Ollama's chat model: the portable ones (`maxTokens` is
/// sent as `num_predict`, `stopSequences` as `stop`), the format of the
/// answer, thinking, how long the model stays loaded, the truncation of a
/// long conversation, and the model's parameters (the context window, the
/// GPU layers, the memory, the sampling).
///
/// Only what is set is sent. Some of Spring AI 2.1's parameters are older
/// llama.cpp ones that recent Ollama versions skip, with a warning in the
/// server's log (`numa`, `low_vram`, `f16_kv`, `logits_all`,
/// `vocab_only`, `use_mlock`, `tfs_z`, `typical_p`, the `mirostat` ones,
/// `penalize_newline`): they are here for a server that still reads them.
///
/// ```dart
/// Future<String?> summarize(ChatClient chat, String longNote) => chat
///     .prompt('Summarize this note in three lines: $longNote')
///     .options(
///       const OllamaChatOptions(numCtx: 8192, think: OllamaThinkOption.high),
///     )
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `OllamaChatOptions`.
class OllamaChatOptions extends ChatOptions
    implements StructuredOutputChatOptions {
  /// Options with these values; `null` leaves a value to the model (its
  /// Modelfile's).
  const OllamaChatOptions({
    super.model,
    super.maxTokens,
    super.temperature,
    super.topP,
    super.topK,
    super.stopSequences,
    super.frequencyPenalty,
    super.presencePenalty,
    super.toolCallbacks,
    super.toolContext,
    this.format,
    this.keepAlive,
    this.truncate,
    this.think,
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
    this.numKeep,
    this.seed,
    this.minP,
    this.tfsZ,
    this.typicalP,
    this.repeatLastN,
    this.repeatPenalty,
    this.mirostat,
    this.mirostatTau,
    this.mirostatEta,
    this.penalizeNewline,
  });

  /// The format of the answer: `json`, or a JSON Schema (a map), which
  /// `outputSchema` reads and `withOutputSchema` sets.
  final Object? format;

  /// How long the model stays loaded after a request, such as `5m`, or
  /// `0` to unload it at once. Default (Ollama's): `5m`.
  final String? keepAlive;

  /// Whether a conversation over the context window is cut at its start
  /// (`true`) or refused (`false`).
  final bool? truncate;

  /// Whether a thinking model thinks, and how hard.
  final OllamaThinkOption? think;

  /// Whether the model is spread over the NUMA nodes (`numa`).
  ///
  /// Spring AI (Java): `getUseNUMA()`.
  final bool? useNuma;

  /// The size of the context window, in tokens (`num_ctx`).
  final int? numCtx;

  /// The prompt's tokens read at once (`num_batch`).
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

  /// Whether the logits of every token come back, not only the last
  /// (`logits_all`).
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

  /// The tokens of the prompt's start kept when the context is full
  /// (`num_keep`).
  final int? numKeep;

  /// The random seed, for the same answer to the same prompt.
  final int? seed;

  /// The least probability of a token, relative to the most likely one
  /// (`min_p`).
  final double? minP;

  /// Tail free sampling: how much the unlikely tokens are cut (`tfs_z`;
  /// `1` off).
  ///
  /// Spring AI (Java): `getTfsZ()`.
  final double? tfsZ;

  /// Locally typical sampling (`typical_p`; `1` off).
  ///
  /// Spring AI (Java): `getTypicalP()`.
  final double? typicalP;

  /// How far back repetitions are looked for (`repeat_last_n`: `0` none,
  /// `-1` the context window).
  final int? repeatLastN;

  /// How strongly repetitions are penalized (`repeat_penalty`).
  final double? repeatPenalty;

  /// Mirostat sampling, which keeps the perplexity steady (`mirostat`:
  /// `0` off, `1` Mirostat, `2` Mirostat 2.0).
  ///
  /// Spring AI (Java): `getMirostat()`.
  final int? mirostat;

  /// How coherent (lower) or diverse (higher) Mirostat keeps the answer
  /// (`mirostat_tau`).
  ///
  /// Spring AI (Java): `getMirostatTau()`.
  final double? mirostatTau;

  /// How fast Mirostat follows the text written (`mirostat_eta`).
  ///
  /// Spring AI (Java): `getMirostatEta()`.
  final double? mirostatEta;

  /// Whether the newline is penalized as a repetition
  /// (`penalize_newline`).
  ///
  /// Spring AI (Java): `getPenalizeNewline()`.
  final bool? penalizeNewline;

  @override
  Map<String, Object?>? get outputSchema => switch (format) {
    final Map<String, Object?> schema => schema,
    _ => null,
  };

  @override
  OllamaChatOptions withOutputSchema(Map<String, Object?> schema) =>
      _copy(format: schema);

  /// The model's parameters these options set, as Ollama names them in a
  /// request's `options`.
  ///
  /// Spring AI (Java): `OllamaChatOptions.toMap()` (without `model`,
  /// `format`, `keep_alive` and `truncate`, which are the request's).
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
    'num_keep': ?numKeep,
    'seed': ?seed,
    'num_predict': ?maxTokens,
    'top_k': ?topK,
    'top_p': ?topP,
    'min_p': ?minP,
    'tfs_z': ?tfsZ,
    'typical_p': ?typicalP,
    'repeat_last_n': ?repeatLastN,
    'temperature': ?temperature,
    'repeat_penalty': ?repeatPenalty,
    'presence_penalty': ?presencePenalty,
    'frequency_penalty': ?frequencyPenalty,
    'mirostat': ?mirostat,
    'mirostat_tau': ?mirostatTau,
    'mirostat_eta': ?mirostatEta,
    'penalize_newline': ?penalizeNewline,
    'stop': ?stopSequences,
  };

  @override
  OllamaChatOptions mergedWith(ChatOptions? over) {
    if (over == null) {
      return this;
    }
    final base = super.mergedWith(over);
    final own = over is OllamaChatOptions ? over : null;
    return OllamaChatOptions(
      model: base.model,
      maxTokens: base.maxTokens,
      temperature: base.temperature,
      topP: base.topP,
      topK: base.topK,
      stopSequences: base.stopSequences,
      frequencyPenalty: base.frequencyPenalty,
      presencePenalty: base.presencePenalty,
      toolCallbacks: base.toolCallbacks,
      toolContext: base.toolContext,
      format: own?.format ?? format,
      keepAlive: own?.keepAlive ?? keepAlive,
      truncate: own?.truncate ?? truncate,
      think: own?.think ?? think,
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
      numKeep: own?.numKeep ?? numKeep,
      seed: own?.seed ?? seed,
      minP: own?.minP ?? minP,
      tfsZ: own?.tfsZ ?? tfsZ,
      typicalP: own?.typicalP ?? typicalP,
      repeatLastN: own?.repeatLastN ?? repeatLastN,
      repeatPenalty: own?.repeatPenalty ?? repeatPenalty,
      mirostat: own?.mirostat ?? mirostat,
      mirostatTau: own?.mirostatTau ?? mirostatTau,
      mirostatEta: own?.mirostatEta ?? mirostatEta,
      penalizeNewline: own?.penalizeNewline ?? penalizeNewline,
    );
  }

  /// These options with other [toolCallbacks].
  @override
  OllamaChatOptions withTools(List<ToolCallback> toolCallbacks) =>
      _copy(toolCallbacks: toolCallbacks);

  OllamaChatOptions _copy({
    Object? format,
    List<ToolCallback>? toolCallbacks,
  }) => OllamaChatOptions(
    model: model,
    maxTokens: maxTokens,
    temperature: temperature,
    topP: topP,
    topK: topK,
    stopSequences: stopSequences,
    frequencyPenalty: frequencyPenalty,
    presencePenalty: presencePenalty,
    toolCallbacks: toolCallbacks ?? this.toolCallbacks,
    toolContext: toolContext,
    format: format ?? this.format,
    keepAlive: keepAlive,
    truncate: truncate,
    think: think,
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
}

/// Whether a thinking model thinks: on, off, or a level the model names
/// (`/api/show` lists a model's `thinking.values`).
///
/// Spring AI (Java): `ThinkOption` (`ThinkBoolean`, `ThinkLevel`).
final class OllamaThinkOption {
  /// The level [level], such as `high`.
  const OllamaThinkOption.level(String level) : value = level;

  const OllamaThinkOption._(this.value);

  /// The model thinks (`true`).
  static const enabled = OllamaThinkOption._(true);

  /// The model does not think (`false`); one that must uses its lowest
  /// level.
  static const disabled = OllamaThinkOption._(false);

  /// The level `low`.
  static const low = OllamaThinkOption.level('low');

  /// The level `medium`.
  static const medium = OllamaThinkOption.level('medium');

  /// The level `high`.
  static const high = OllamaThinkOption.level('high');

  /// The level `max`.
  static const max = OllamaThinkOption.level('max');

  /// The option of a property value: `true`, `false` or a level; `null`
  /// for none.
  static OllamaThinkOption? parse(String? text) =>
      switch (text?.trim().toLowerCase()) {
        null || '' => null,
        'true' => enabled,
        'false' => disabled,
        final level => OllamaThinkOption.level(level),
      };

  /// What the request's `think` holds: a `bool` or a `String`.
  final Object value;

  @override
  bool operator ==(Object other) =>
      other is OllamaThinkOption && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'OllamaThinkOption($value)';
}
