import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';

/// What kind of end an answer came to, the same for every provider: the
/// provider's own reason is in `ChatGenerationMetadata.finishReason`.
///
/// Spring AI (Java): `FinishReasonCategory` (2.1).
enum FinishReasonCategory {
  /// The model finished (`end_turn`, `stop`, `STOP`, a stop sequence).
  completed,

  /// The answer was cut at the token limit or the context window.
  truncated,

  /// The model stopped to call tools.
  toolCall,

  /// A safety filter or a refusal stopped it.
  filtered,

  /// Another reason the provider gave.
  other,

  /// No reason given (a streamed delta before the end).
  unspecified;

  /// The category of a provider's raw [reason], for a generation that
  /// carries none: `stop`, `end_turn`, `stop_sequence` completed; `length`,
  /// `max_tokens` and the context window's truncated; `tool_calls`,
  /// `tool_call`, `tool_use` a tool call; `content_filter`, `safety`,
  /// `recitation`, `prohibited_content`, `spii`, `blocklist`, `refusal`
  /// and a guard's refusal filtered; any other text [other]; none
  /// [unspecified].
  ///
  /// Spring AI (Java): `FinishReasonCategory.categorize`.
  static FinishReasonCategory categorize(String? reason) {
    if (reason == null || reason.trim().isEmpty) {
      return unspecified;
    }
    return switch (reason.trim().toLowerCase()) {
      'stop' || 'end_turn' || 'stop_sequence' => completed,
      'length' ||
      'max_tokens' ||
      'context_window_exceeded' ||
      'model_context_window_exceeded' => truncated,
      'tool_calls' || 'tool_call' || 'tool_use' => toolCall,
      'content_filter' ||
      'safety' ||
      'recitation' ||
      'prohibited_content' ||
      'spii' ||
      'blocklist' ||
      'refusal' ||
      'guardrailrefusal' => filtered,
      _ => other,
    };
  }
}

/// The tokens a call used.
///
/// Spring AI (Java): `Usage` (`getPromptTokens()`, `getCompletionTokens()`,
/// `getTotalTokens()`, and since 2.0 `getCacheReadInputTokens()` and
/// `getCacheWriteInputTokens()`).
final class Usage {
  /// The usage of [promptTokens] in and [completionTokens] out.
  const Usage({
    this.promptTokens = 0,
    this.completionTokens = 0,
    int? totalTokens,
    this.cacheReadInputTokens,
    this.cacheWriteInputTokens,
    this.nativeUsage,
  }) : totalTokens = totalTokens ?? promptTokens + completionTokens;

  /// No tokens.
  static const empty = Usage();

  /// The tokens of the prompt, cached ones included.
  final int promptTokens;

  /// The tokens of the answer, reasoning included.
  final int completionTokens;

  /// All tokens: the provider's count, else in and out added.
  final int totalTokens;

  /// The prompt tokens read from the provider's cache, `null` when not
  /// told.
  final int? cacheReadInputTokens;

  /// The prompt tokens written to the provider's cache, `null` when not
  /// told.
  final int? cacheWriteInputTokens;

  /// The provider's own usage object, as it came.
  final Object? nativeUsage;

  /// This usage and [other] added, as a tool loop adds its rounds.
  Usage operator +(Usage other) => Usage(
    promptTokens: promptTokens + other.promptTokens,
    completionTokens: completionTokens + other.completionTokens,
    totalTokens: totalTokens + other.totalTokens,
    cacheReadInputTokens: _add(
      cacheReadInputTokens,
      other.cacheReadInputTokens,
    ),
    cacheWriteInputTokens: _add(
      cacheWriteInputTokens,
      other.cacheWriteInputTokens,
    ),
  );

  static int? _add(int? a, int? b) =>
      a == null && b == null ? null : (a ?? 0) + (b ?? 0);

  @override
  String toString() =>
      'Usage(prompt: $promptTokens, completion: $completionTokens, '
      'total: $totalTokens)';
}

/// About one generation: why it ended and what else the provider said.
///
/// Spring AI (Java): `ChatGenerationMetadata`.
final class ChatGenerationMetadata {
  /// The metadata of a generation that ended for [finishReason], of
  /// [category] (when not given, [FinishReasonCategory.categorize]'s of
  /// the reason).
  const ChatGenerationMetadata({
    this.finishReason,
    this._category,
    this.values = const {},
  });

  /// None: a delta of a stream before its end.
  static const empty = ChatGenerationMetadata();

  /// The provider's reason, such as `end_turn` or `length`; `null` before
  /// the end.
  final String? finishReason;

  final FinishReasonCategory? _category;

  /// The kind of end, the same for every provider: the provider's, else
  /// that of [finishReason].
  ///
  /// Spring AI (Java): `getFinishReasonCategory()`.
  FinishReasonCategory get category =>
      _category ?? FinishReasonCategory.categorize(finishReason);

  /// Other values of the provider, by name.
  final Map<String, Object?> values;
}

/// One answer of a model: its message and why it ended.
///
/// Spring AI (Java): `Generation` (`getOutput()`, `getMetadata()`).
final class Generation {
  /// The answer [output] with its [metadata].
  const Generation(this.output, {this.metadata = ChatGenerationMetadata.empty});

  /// The model's message.
  final AssistantMessage output;

  /// Why it ended, and the provider's other values.
  final ChatGenerationMetadata metadata;

  @override
  String toString() => 'Generation($output, ${metadata.category.name})';
}

/// The rate limits a provider reported with an answer: the requests and
/// tokens allowed in the current window, those left, and the time until
/// each window resets; each `null` when not reported. A provider that
/// reports more extends it (`AnthropicRateLimit`, with the input and
/// output tokens).
///
/// Spring AI (Java): `RateLimit` (and `EmptyRateLimit`, here [empty]),
/// renamed: the core's `RateLimit` is the rate limiter's.
base class AiRateLimit {
  /// The limits with these values.
  const AiRateLimit({
    this.requestsLimit,
    this.requestsRemaining,
    this.requestsReset,
    this.tokensLimit,
    this.tokensRemaining,
    this.tokensReset,
  });

  /// None reported.
  static const empty = AiRateLimit();

  /// The most requests allowed in the window.
  final int? requestsLimit;

  /// The requests left in the window.
  final int? requestsRemaining;

  /// The time until the requests' window resets.
  final Duration? requestsReset;

  /// The most tokens allowed in the window.
  final int? tokensLimit;

  /// The tokens left in the window.
  final int? tokensRemaining;

  /// The time until the tokens' window resets.
  final Duration? tokensReset;

  /// Whether no limit was reported.
  bool get isEmpty =>
      requestsLimit == null &&
      requestsRemaining == null &&
      requestsReset == null &&
      tokensLimit == null &&
      tokensRemaining == null &&
      tokensReset == null;

  @override
  String toString() =>
      'AiRateLimit(requests: $requestsRemaining/$requestsLimit, reset '
      '$requestsReset; tokens: $tokensRemaining/$tokensLimit, reset '
      '$tokensReset)';
}

/// About a whole response: its id, the model that wrote it, the tokens it
/// used, the rate limits reported with it.
///
/// Spring AI (Java): `ChatResponseMetadata`.
final class ChatResponseMetadata {
  /// The metadata of the response [id] of [model].
  const ChatResponseMetadata({
    this.id,
    this.model,
    this.usage = Usage.empty,
    this.rateLimit = AiRateLimit.empty,
    this.values = const {},
  });

  /// None.
  static const empty = ChatResponseMetadata();

  /// The provider's id of the response.
  final String? id;

  /// The model that answered, as the provider names it.
  final String? model;

  /// The tokens used.
  final Usage usage;

  /// The rate limits the provider reported with the response (OpenAI's
  /// `x-ratelimit-*` headers, Anthropic's `anthropic-ratelimit-*`);
  /// [AiRateLimit.empty] when none.
  ///
  /// Spring AI (Java): `getRateLimit()`.
  final AiRateLimit rateLimit;

  /// Other values of the provider (its request id, for one), by name.
  final Map<String, Object?> values;

  /// This metadata with [usage].
  ChatResponseMetadata withUsage(Usage usage) => ChatResponseMetadata(
    id: id,
    model: model,
    usage: usage,
    rateLimit: rateLimit,
    values: values,
  );

  /// This metadata with [values] added to its own.
  ChatResponseMetadata withValues(Map<String, Object?> values) =>
      ChatResponseMetadata(
        id: id,
        model: model,
        usage: usage,
        rateLimit: rateLimit,
        values: {...this.values, ...values},
      );
}

/// A model's response: its generations (one unless several were asked
/// for) and its metadata.
///
/// Spring AI (Java): `ChatResponse` (`getResult()`, `getResults()`,
/// `getMetadata()`, `hasToolCalls()`,
/// `hasFinishReasonCategory(FinishReasonCategory)`).
final class ChatResponse {
  /// The response of [results] with [metadata].
  ChatResponse(
    List<Generation> results, {
    this.metadata = ChatResponseMetadata.empty,
  }) : results = List.unmodifiable(results);

  /// The generations.
  final List<Generation> results;

  /// About the whole response.
  final ChatResponseMetadata metadata;

  /// The first generation, or `null` for none.
  Generation? get result => results.firstOrNull;

  /// The first generation's text, empty when there is none.
  String get text => result?.output.text ?? '';

  /// Whether a generation asks for tool calls.
  bool get hasToolCalls => results.any((g) => g.output.hasToolCalls);

  /// Whether a generation ended for a reason of [category].
  bool hasFinishReasonCategory(FinishReasonCategory category) =>
      results.any((g) => g.metadata.category == category);

  @override
  String toString() => 'ChatResponse($results)';
}
