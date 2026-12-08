import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The settings of a call that every chat model understands: the model,
/// the length and the sampling of the answer, and the tools it may call.
///
/// Options are immutable; [mutate] gives a builder holding them, for
/// another set. A provider's own options (`AnthropicChatOptions`, ...)
/// add theirs and are read by its model only; another model reads the
/// settings below.
///
/// ```dart
/// final ChatOptions options = ChatOptions.builder()
///     .model('claude-sonnet-5-5')
///     .maxTokens(1024)
///     .build();
/// final ChatOptions shorter = options.mutate().maxTokens(256).build();
/// ```
///
/// Spring AI (Java): `ChatOptions` and `ToolCallingChatOptions`, immutable
/// since 2.0 (`mutate()`, no `copy()`).
class ChatOptions {
  /// Options with these values; `null` leaves a value to the model's
  /// defaults.
  const ChatOptions({
    this.model,
    this.maxTokens,
    this.temperature,
    this.topP,
    this.topK,
    this.stopSequences,
    this.frequencyPenalty,
    this.presencePenalty,
    this.toolCallbacks = const [],
    this.toolContext = const {},
  });

  /// A builder of new options.
  static ChatOptionsBuilder builder() => ChatOptionsBuilder();

  /// The model, such as `claude-sonnet-5-5`.
  final String? model;

  /// The most tokens of the answer.
  final int? maxTokens;

  /// How random the answer is, usually 0 to 1 (or 2).
  final double? temperature;

  /// Nucleus sampling: only the most likely tokens whose probabilities add
  /// up to it.
  final double? topP;

  /// Only the [topK] most likely tokens.
  final int? topK;

  /// Texts that end the answer.
  final List<String>? stopSequences;

  /// How much a token repeated often is penalized.
  final double? frequencyPenalty;

  /// How much a token that appeared at all is penalized.
  final double? presencePenalty;

  /// The tools the model may call.
  final List<ToolCallback> toolCallbacks;

  /// Values given to every tool call, never sent to the model.
  final Map<String, Object?> toolContext;

  /// A builder holding these options.
  // Spring AI's name.
  // ignore: use_to_and_as_if_applicable
  ChatOptionsBuilder mutate() => ChatOptionsBuilder._from(this);

  /// These options with every value [over] sets, as a request's options
  /// replace the defaults: a value of [over] wins, `null` keeps this one;
  /// the tools of both, [over]'s winning by name; the tool contexts merged.
  ///
  /// A provider's options override it to keep their own settings too;
  /// a provider's [over] on portable options here keeps its settings
  /// (`thinking` of `AnthropicChatOptions` over a client's default
  /// `ChatOptions`), these filling what it leaves unset.
  ChatOptions mergedWith(ChatOptions? over) {
    if (over == null) {
      return this;
    }
    final merged = ChatOptions(
      model: over.model ?? model,
      maxTokens: over.maxTokens ?? maxTokens,
      temperature: over.temperature ?? temperature,
      topP: over.topP ?? topP,
      topK: over.topK ?? topK,
      stopSequences: mergeStopSequences(stopSequences, over.stopSequences),
      frequencyPenalty: over.frequencyPenalty ?? frequencyPenalty,
      presencePenalty: over.presencePenalty ?? presencePenalty,
      toolCallbacks: mergeToolCallbacks(toolCallbacks, over.toolCallbacks),
      toolContext: {...toolContext, ...over.toolContext},
    );
    // Portable options under a provider's: its own merge, with the
    // portable values merged here, keeps its settings. (A provider's
    // options here call this for their portable part: plain then.)
    if (runtimeType != ChatOptions || over.runtimeType == ChatOptions) {
      return merged;
    }
    return over.mergedWith(merged);
  }

  /// These options with other [toolCallbacks] (only those); a provider's
  /// options keep their own settings too.
  ChatOptions withTools(List<ToolCallback> toolCallbacks) => ChatOptions(
    model: model,
    maxTokens: maxTokens,
    temperature: temperature,
    topP: topP,
    topK: topK,
    stopSequences: stopSequences,
    frequencyPenalty: frequencyPenalty,
    presencePenalty: presencePenalty,
    toolCallbacks: toolCallbacks,
    toolContext: toolContext,
  );

  /// The stop sequences of [base] and then [over]'s, each once: a
  /// request's stops are added to the defaults', not put in their place.
  ///
  /// Spring AI (Java): `DefaultChatOptionsBuilder.combineWith`.
  static List<String>? mergeStopSequences(
    List<String>? base,
    List<String>? over,
  ) => over == null
      ? base
      : base == null
      ? over
      : List.unmodifiable({...base, ...over});

  /// [base] and [over], a tool of [over] replacing the one of [base] with
  /// its name.
  static List<ToolCallback> mergeToolCallbacks(
    List<ToolCallback> base,
    List<ToolCallback> over,
  ) {
    if (over.isEmpty) {
      return base;
    }
    final names = {for (final tool in over) tool.definition.name};
    return List.unmodifiable([
      for (final tool in base)
        if (!names.contains(tool.definition.name)) tool,
      ...over,
    ]);
  }

  @override
  String toString() =>
      'ChatOptions(${[
        if (model != null) 'model: $model',
        if (maxTokens != null) 'maxTokens: $maxTokens',
        if (temperature != null) 'temperature: $temperature',
        if (toolCallbacks.isNotEmpty) 'tools: ${toolCallbacks.length}',
      ].join(', ')})';
}

/// Options of a model that answers in the JSON of a schema itself (the
/// provider's own structured output): `entity<T>()` gives it the schema
/// with `useProviderStructuredOutput: true` (or
/// `AdvisorParams.enableNativeStructuredOutput`).
///
/// Spring AI (Java): `StructuredOutputChatOptions`.
abstract interface class StructuredOutputChatOptions implements ChatOptions {
  /// The JSON Schema the answer must follow, or `null`.
  Map<String, Object?>? get outputSchema;

  /// These options with [schema] as the schema of the answer.
  StructuredOutputChatOptions withOutputSchema(Map<String, Object?> schema);
}

/// Builds [ChatOptions].
///
/// Spring AI (Java): `ChatOptions.Builder`.
class ChatOptionsBuilder {
  /// An empty builder.
  ChatOptionsBuilder();

  ChatOptionsBuilder._from(ChatOptions options)
    : _origin = options,
      _model = options.model,
      _maxTokens = options.maxTokens,
      _temperature = options.temperature,
      _topP = options.topP,
      _topK = options.topK,
      _stopSequences = options.stopSequences,
      _frequencyPenalty = options.frequencyPenalty,
      _presencePenalty = options.presencePenalty,
      _toolCallbacks = options.toolCallbacks,
      _toolContext = options.toolContext;

  ChatOptions? _origin;
  String? _model;
  int? _maxTokens;
  double? _temperature;
  double? _topP;
  int? _topK;
  List<String>? _stopSequences;
  double? _frequencyPenalty;
  double? _presencePenalty;
  List<ToolCallback> _toolCallbacks = const [];
  Map<String, Object?> _toolContext = const {};

  /// Sets [ChatOptions.model].
  ChatOptionsBuilder model(String? model) => this.._model = model;

  /// Sets [ChatOptions.maxTokens].
  ChatOptionsBuilder maxTokens(int? maxTokens) => this.._maxTokens = maxTokens;

  /// Sets [ChatOptions.temperature].
  ChatOptionsBuilder temperature(double? temperature) =>
      this.._temperature = temperature;

  /// Sets [ChatOptions.topP].
  ChatOptionsBuilder topP(double? topP) => this.._topP = topP;

  /// Sets [ChatOptions.topK].
  ChatOptionsBuilder topK(int? topK) => this.._topK = topK;

  /// Sets [ChatOptions.stopSequences].
  ChatOptionsBuilder stopSequences(List<String>? stops) =>
      this.._stopSequences = stops == null ? null : List.unmodifiable(stops);

  /// Sets [ChatOptions.frequencyPenalty].
  ChatOptionsBuilder frequencyPenalty(double? penalty) =>
      this.._frequencyPenalty = penalty;

  /// Sets [ChatOptions.presencePenalty].
  ChatOptionsBuilder presencePenalty(double? penalty) =>
      this.._presencePenalty = penalty;

  /// Sets [ChatOptions.toolCallbacks].
  ChatOptionsBuilder toolCallbacks(List<ToolCallback> tools) =>
      this.._toolCallbacks = List.unmodifiable(tools);

  /// Sets [ChatOptions.toolContext].
  ChatOptionsBuilder toolContext(Map<String, Object?> context) =>
      this.._toolContext = Map.unmodifiable(context);

  /// The options: of the type of the options [ChatOptions.mutate] was
  /// called on, their own settings kept (a value set to `null` keeps
  /// theirs; the tool contexts are merged).
  ChatOptions build() {
    final values = ChatOptions(
      model: _model,
      maxTokens: _maxTokens,
      temperature: _temperature,
      topP: _topP,
      topK: _topK,
      stopSequences: _stopSequences,
      frequencyPenalty: _frequencyPenalty,
      presencePenalty: _presencePenalty,
      toolCallbacks: _toolCallbacks,
      toolContext: _toolContext,
    );
    return _origin?.mergedWith(values).withTools(_toolCallbacks) ?? values;
  }
}
