import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The options of OpenAI's chat model on Chat Completions
/// (`OpenAiChatModel`, and a compatible server's): the portable ones, and
/// the reasoning effort, the completion tokens, the format, length and
/// modalities of the answer (an audio model's voice), the sampling seed,
/// the log probabilities and the logit bias, the number of answers, the
/// tool choice, strict tools and parallel tool calls, the service tier,
/// the cache key, the end user's ids, `store` and its metadata, the
/// stream's options, the role of the system messages, the request's
/// headers and the body of a compatible server. The model on the
/// Responses API (`OpenAiResponsesChatModel`) has options of its own,
/// `OpenAiResponsesChatOptions`: of these it reads only the portable ones.
///
/// [maxCompletionTokens] and `maxTokens` are exclusive: with
/// [maxCompletionTokens] set, `max_tokens` is not sent (OpenAI's reasoning
/// models refuse it). `temperature`, `topP` and the penalties are sent;
/// some reasoning models refuse any value but the default. `topK` is not
/// sent (OpenAI has no such parameter, a warning is logged once; a
/// compatible server that has one gets it through [extraBody]). An option
/// not set is not sent, but [strict] (`false` on each tool) and
/// [replayReasoningContent] (on unless `false`).
///
/// ```dart
/// Future<String?> summarize(ChatClient chat, String notes) => chat
///     .prompt('Summarize these notes: $notes')
///     .options(
///       const OpenAiChatOptions(
///         reasoningEffort: 'low',
///         maxCompletionTokens: 2048,
///         extraBody: {'reasoning_format': 'parsed'}, // a Groq parameter
///       ),
///     )
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `OpenAiChatOptions` (its connection settings, the
/// Microsoft Foundry deployment among them, are the properties' here).
class OpenAiChatOptions extends ChatOptions
    implements StructuredOutputChatOptions {
  /// Options with these values.
  const OpenAiChatOptions({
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
    this.maxCompletionTokens,
    this.reasoningEffort,
    this.reasoningSummary,
    this.verbosity,
    this.responseFormat,
    this.outputSchema,
    this.n,
    this.outputModalities,
    this.outputAudio,
    this.seed,
    this.logitBias,
    this.logprobs,
    this.topLogprobs,
    this.toolChoice,
    this.strict,
    this.parallelToolCalls,
    this.serviceTier,
    this.promptCacheKey,
    this.safetyIdentifier,
    this.user,
    this.store,
    this.metadata,
    this.streamOptions,
    this.replayReasoningContent,
    this.systemRole,
    this.customHeaders = const {},
    this.extraBody = const {},
  });

  /// The most tokens of the answer, reasoning included
  /// (`max_completion_tokens`); set, `maxTokens` is not sent.
  final int? maxCompletionTokens;

  /// `none`, `minimal`, `low`, `medium`, `high`, `xhigh` or `max` (the
  /// values a model takes vary).
  final String? reasoningEffort;

  /// The summary of the reasoning: `auto`, `concise` or `detailed`. Not
  /// sent: Chat Completions has no such parameter (the Responses API's is
  /// `OpenAiResponsesChatOptions.reasoningSummary`).
  final String? reasoningSummary;

  /// How long the answer is: `low`, `medium` or `high`.
  final String? verbosity;

  /// The format of the answer, such as
  /// `OpenAiResponseFormat.jsonObject()`. [outputSchema] wins over it.
  final OpenAiResponseFormat? responseFormat;

  /// The JSON Schema of the answer, sent as a `json_schema` format named
  /// `custom_schema`, strict when the schema is closed (every object with
  /// `additionalProperties: false` and all of its properties required,
  /// as OpenAI's strict mode demands), else not strict.
  @override
  final Map<String, Object?>? outputSchema;

  /// How many answers to give, each a generation of the response (each
  /// one billed).
  final int? n;

  /// What the answer is made of (`modalities`): `text`, and `audio` for an
  /// audio model (`gpt-audio`), which then needs [outputAudio]. Sent in
  /// lower case.
  final List<String>? outputModalities;

  /// The voice and the format of an audio model's spoken answer, which
  /// comes back as a `MediaPart` (its transcript as the text when there is
  /// no other).
  final OpenAiAudioParameters? outputAudio;

  /// The seed of a sampling meant to be repeatable (a best effort).
  final int? seed;

  /// How much more or less likely each token (by its id, as text) is,
  /// -100 to 100.
  final Map<String, int>? logitBias;

  /// Whether the answer's tokens come with their log probabilities.
  final bool? logprobs;

  /// How many of the likeliest tokens at each position come with their
  /// log probabilities, 0 to 20; needs [logprobs].
  final int? topLogprobs;

  /// Which tool the model calls: `auto`, `none`, `required`, or a function
  /// (`{"type": "function", "function": {"name": "findBooks"}}`, as JSON
  /// text or a map; the Responses API's form,
  /// `{"type": "function", "name": "findBooks"}`, is taken too). Anything
  /// else fails the request with an [ArgumentError].
  final Object? toolChoice;

  /// Whether the tools' arguments must follow their schemas exactly
  /// (OpenAI's strict mode): each tool's schema is then made strict, every
  /// object closed and every property required, an optional one taking
  /// `null` too. Default: `false`, sent as such.
  final bool? strict;

  /// Whether the model may call several tools at once (OpenAI's default:
  /// yes).
  final bool? parallelToolCalls;

  /// `auto`, `default`, `flex`, `scale`, `priority` or `fast`.
  final String? serviceTier;

  /// The key that groups requests of one prompt prefix for the cache.
  final String? promptCacheKey;

  /// A stable, hashed id of the end user, for OpenAI's abuse checks.
  final String? safetyIdentifier;

  /// The end user's id (`user`), which OpenAI replaces with
  /// [safetyIdentifier] and [promptCacheKey].
  final String? user;

  /// Whether OpenAI keeps the answer (`store`), to be found later in its
  /// dashboard with its [metadata]; sent only when set. (The model on the
  /// Responses API always sends `false`.)
  final bool? store;

  /// Up to 16 key-value pairs kept with a stored answer, to find it in
  /// OpenAI's dashboard.
  final Map<String, String>? metadata;

  /// What a streamed answer adds (`stream_options`); the usage is asked
  /// for unless [OpenAiStreamOptions.includeUsage] is `false`.
  final OpenAiStreamOptions? streamOptions;

  /// Whether the reasoning of an earlier answer (its `ReasoningPart`s,
  /// joined, when no provider signed them) goes back as the
  /// `reasoning_content` of its message, which DeepSeek's thinking mode
  /// needs and Groq refuses (set `false` for Groq). Default: sent unless
  /// `false`, as in Spring AI.
  final bool? replayReasoningContent;

  /// The role of the prompt's system messages: `system` (the default,
  /// which every compatible server takes) or `developer` (OpenAI's name
  /// for it since its reasoning models; OpenAI reads `system` as
  /// `developer` for them). Not a property: set on the options only.
  final String? systemRole;

  /// Headers sent with the request, after the connection's
  /// `custom-headers` (a header of both: this value).
  final Map<String, String> customHeaders;

  /// Properties written into the request body as they are, for a
  /// compatible server's own parameters (Groq's `reasoning_format`,
  /// vLLM's `top_k`, ...) or one this version does not know.
  final Map<String, Object?> extraBody;

  @override
  OpenAiChatOptions withOutputSchema(Map<String, Object?> schema) =>
      _copy(outputSchema: schema);

  /// These options with every value [over] sets, as
  /// `ChatOptions.mergedWith` does; [over]'s [logitBias], [metadata],
  /// [customHeaders] and [extraBody] added to these, its
  /// [outputModalities] to these (each once). A `maxTokens` of [over] over
  /// a [maxCompletionTokens] of these options replaces the latter: the
  /// request's limit, in the parameter the defaults chose.
  @override
  OpenAiChatOptions mergedWith(ChatOptions? over) {
    if (over == null) {
      return this;
    }
    final base = super.mergedWith(over);
    final own = over is OpenAiChatOptions ? over : null;
    return OpenAiChatOptions(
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
      maxCompletionTokens:
          own?.maxCompletionTokens ??
          (maxCompletionTokens == null ? null : over.maxTokens) ??
          maxCompletionTokens,
      reasoningEffort: own?.reasoningEffort ?? reasoningEffort,
      reasoningSummary: own?.reasoningSummary ?? reasoningSummary,
      verbosity: own?.verbosity ?? verbosity,
      responseFormat: own?.responseFormat ?? responseFormat,
      outputSchema: own?.outputSchema ?? outputSchema,
      n: own?.n ?? n,
      outputModalities: switch ((outputModalities, own?.outputModalities)) {
        (final base?, final over?) => {...base, ...over}.toList(),
        (final base, final over) => over ?? base,
      },
      outputAudio: own?.outputAudio ?? outputAudio,
      seed: own?.seed ?? seed,
      logitBias: _merged(logitBias, own?.logitBias),
      logprobs: own?.logprobs ?? logprobs,
      topLogprobs: own?.topLogprobs ?? topLogprobs,
      toolChoice: own?.toolChoice ?? toolChoice,
      strict: own?.strict ?? strict,
      parallelToolCalls: own?.parallelToolCalls ?? parallelToolCalls,
      serviceTier: own?.serviceTier ?? serviceTier,
      promptCacheKey: own?.promptCacheKey ?? promptCacheKey,
      safetyIdentifier: own?.safetyIdentifier ?? safetyIdentifier,
      user: own?.user ?? user,
      store: own?.store ?? store,
      metadata: _merged(metadata, own?.metadata),
      streamOptions: own?.streamOptions ?? streamOptions,
      replayReasoningContent:
          own?.replayReasoningContent ?? replayReasoningContent,
      systemRole: own?.systemRole ?? systemRole,
      customHeaders: own == null || own.customHeaders.isEmpty
          ? customHeaders
          : {...customHeaders, ...own.customHeaders},
      extraBody: own == null || own.extraBody.isEmpty
          ? extraBody
          : {...extraBody, ...own.extraBody},
    );
  }

  static Map<String, V>? _merged<V>(
    Map<String, V>? base,
    Map<String, V>? over,
  ) => over == null ? base : (base == null ? over : {...base, ...over});

  /// These options with other [toolCallbacks].
  @override
  OpenAiChatOptions withTools(List<ToolCallback> toolCallbacks) =>
      _copy(toolCallbacks: toolCallbacks);

  OpenAiChatOptions _copy({
    Map<String, Object?>? outputSchema,
    List<ToolCallback>? toolCallbacks,
  }) => OpenAiChatOptions(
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
    maxCompletionTokens: maxCompletionTokens,
    reasoningEffort: reasoningEffort,
    reasoningSummary: reasoningSummary,
    verbosity: verbosity,
    responseFormat: responseFormat,
    outputSchema: outputSchema ?? this.outputSchema,
    n: n,
    outputModalities: outputModalities,
    outputAudio: outputAudio,
    seed: seed,
    logitBias: logitBias,
    logprobs: logprobs,
    topLogprobs: topLogprobs,
    toolChoice: toolChoice,
    strict: strict,
    parallelToolCalls: parallelToolCalls,
    serviceTier: serviceTier,
    promptCacheKey: promptCacheKey,
    safetyIdentifier: safetyIdentifier,
    user: user,
    store: store,
    metadata: metadata,
    streamOptions: streamOptions,
    replayReasoningContent: replayReasoningContent,
    systemRole: systemRole,
    customHeaders: customHeaders,
    extraBody: extraBody,
  );
}
