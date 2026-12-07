import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/google_genai/google_genai_interactions.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The options of Google GenAI's chat model: the portable ones, and the
/// thinking level, the thoughts' summaries, the answer's media type and
/// JSON schema, the tool choice, Google Search grounding, the safety
/// settings, the billing labels, the service tier, `store`, and whether
/// the usage has Google's detailed counts.
///
/// `temperature`, `topP`, `topK` and the penalties are not sent: the
/// Interactions API has no `top_k` nor penalties, and Google deprecated
/// `temperature` and `top_p` (Gemini 4 and 3.6+ ignore them, `v1` has
/// none); the model logs a warning once and drops them.
///
/// Spring AI's options without a counterpart on the Interactions API are
/// not here: `thinkingBudget` (the thinking level replaces it),
/// `candidateCount` (an interaction has one answer), `cachedContentName`,
/// `useCachedContent`, `autoCacheThreshold` and `autoCacheTtl` (the
/// Interactions API has no explicit context caching, only Google's
/// implicit one; Spring AI's own model never reads the last two), and
/// `includeServerSideToolInvocations` (the Interactions API always gives
/// the server-side tools' steps).
///
/// ```dart
/// Future<String?> recommend(ChatClient chat) => chat
///     .prompt('Recommend a book for a rainy evening.')
///     .options(
///       const GoogleGenAiChatOptions(
///         thinkingLevel: GoogleGenAiThinkingLevel.low,
///         includeThoughts: true,
///       ),
///     )
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `GoogleGenAiChatOptions`.
class GoogleGenAiChatOptions extends ChatOptions
    implements StructuredOutputChatOptions {
  /// Options with these values.
  const GoogleGenAiChatOptions({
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
    this.thinkingLevel,
    this.includeThoughts,
    this.responseMimeType,
    this.outputSchema,
    this.toolChoice,
    this.safetySettings,
    this.serviceTier,
    this.store,
    this.googleSearchRetrieval,
    this.labels,
    this.includeExtendedUsageMetadata,
  });

  /// How hard the model thinks (`thinking_level`); `null` for the model's
  /// default.
  final GoogleGenAiThinkingLevel? thinkingLevel;

  /// Whether the answer holds the summaries of the model's thoughts
  /// (`thinking_summaries: auto`, or `none` when `false`); `null` for the
  /// API's default (none). The thoughts' signatures always go back.
  final bool? includeThoughts;

  /// The media type of the answer's text: `application/json` or
  /// `text/plain`. [outputSchema] sends `application/json` with its
  /// schema.
  final String? responseMimeType;

  /// The JSON Schema of the answer, sent as `response_format` with the
  /// media type `application/json`.
  @override
  final Map<String, Object?>? outputSchema;

  /// How the model picks tools.
  final GoogleGenAiToolChoice? toolChoice;

  /// What the safety filters block.
  final List<GoogleGenAiSafetySetting>? safetySettings;

  /// The service tier; `null` for the API's (`standard`).
  final GoogleGenAiServiceTier? serviceTier;

  /// Whether Google keeps the request and the answer (`store`). The model
  /// sends `false` when it is not set: nothing is kept on Google's servers
  /// unless asked (the API keeps them by default).
  final bool? store;

  /// Whether the model may search Google to ground its answer: sends the
  /// built-in tool `google_search` with the application's tools. The
  /// searches and their results come back as the answer's server-side
  /// steps.
  final bool? googleSearchRetrieval;

  /// The labels billing reports are split by (`labels`): each key begins
  /// with a letter; keys and values hold at most 63 lowercase letters,
  /// digits, `_` and `-`.
  final Map<String, String>? labels;

  /// Whether the usage's `nativeUsage` holds Google's counts (by
  /// modality, of the grounding tools) and the cached tokens are told;
  /// `null` for yes, as Spring AI's default. With `false` the usage has
  /// the tokens in, out and in all only.
  final bool? includeExtendedUsageMetadata;

  @override
  GoogleGenAiChatOptions withOutputSchema(Map<String, Object?> schema) =>
      _copy(outputSchema: schema);

  @override
  GoogleGenAiChatOptions mergedWith(ChatOptions? over) {
    if (over == null) {
      return this;
    }
    final base = super.mergedWith(over);
    final own = over is GoogleGenAiChatOptions ? over : null;
    return GoogleGenAiChatOptions(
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
      thinkingLevel: own?.thinkingLevel ?? thinkingLevel,
      includeThoughts: own?.includeThoughts ?? includeThoughts,
      responseMimeType: own?.responseMimeType ?? responseMimeType,
      outputSchema: own?.outputSchema ?? outputSchema,
      toolChoice: own?.toolChoice ?? toolChoice,
      safetySettings: own?.safetySettings ?? safetySettings,
      serviceTier: own?.serviceTier ?? serviceTier,
      store: own?.store ?? store,
      googleSearchRetrieval:
          own?.googleSearchRetrieval ?? googleSearchRetrieval,
      labels: own?.labels ?? labels,
      includeExtendedUsageMetadata:
          own?.includeExtendedUsageMetadata ?? includeExtendedUsageMetadata,
    );
  }

  /// These options with other [toolCallbacks].
  @override
  GoogleGenAiChatOptions withTools(List<ToolCallback> toolCallbacks) =>
      _copy(toolCallbacks: toolCallbacks);

  GoogleGenAiChatOptions _copy({
    Map<String, Object?>? outputSchema,
    List<ToolCallback>? toolCallbacks,
  }) => GoogleGenAiChatOptions(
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
    thinkingLevel: thinkingLevel,
    includeThoughts: includeThoughts,
    responseMimeType: responseMimeType,
    outputSchema: outputSchema ?? this.outputSchema,
    toolChoice: toolChoice,
    safetySettings: safetySettings,
    serviceTier: serviceTier,
    store: store,
    googleSearchRetrieval: googleSearchRetrieval,
    labels: labels,
    includeExtendedUsageMetadata: includeExtendedUsageMetadata,
  );
}

/// How hard a Gemini model thinks. The levels a model takes vary: Gemini 4
/// has no [minimal], only Gemini 4 Neon and Hydrogen have [xhigh].
///
/// Spring AI (Java): `GoogleGenAiThinkingLevel`.
enum GoogleGenAiThinkingLevel {
  /// Little to no thinking.
  minimal,

  /// Low thinking.
  low,

  /// Medium thinking.
  medium,

  /// High thinking.
  high,

  /// Extra high thinking, above [high].
  xhigh,
}

/// The service tier of a request.
///
/// Spring AI (Java): `GoogleGenAiChatOptions` `serviceTier` (`STANDARD`,
/// `PRIORITY`, `FLEX`).
enum GoogleGenAiServiceTier {
  /// The standard tier.
  standard,

  /// Faster answers, at a higher price.
  priority,

  /// Cheaper answers, when there is room.
  flex,
}

/// How the model picks tools, and the tools it may pick.
///
/// ```dart
/// const mustFindBooks = GoogleGenAiChatOptions(
///   toolChoice: GoogleGenAiToolChoice(
///     GoogleGenAiToolChoiceMode.any,
///     allowedFunctionNames: ['findBooks'],
///   ),
/// );
/// ```
///
/// Spring AI (Java): `GoogleGenAiChatOptions.ToolChoice`.
final class GoogleGenAiToolChoice {
  /// The choice in [mode], of [allowedFunctionNames] when given.
  const GoogleGenAiToolChoice(this.mode, {this.allowedFunctionNames});

  /// How the model picks tools.
  final GoogleGenAiToolChoiceMode mode;

  /// The only tools the model may call; read in the modes `any` and
  /// `validated` only, as Spring AI does.
  final List<String>? allowedFunctionNames;
}

/// The mode of a [GoogleGenAiToolChoice].
///
/// Spring AI (Java): `GoogleGenAiChatOptions.ToolChoice.Mode`.
enum GoogleGenAiToolChoiceMode {
  /// The model calls tools or answers, as it decides (the default).
  auto,

  /// The model always calls a tool.
  any,

  /// The model never calls a tool.
  none,

  /// The model calls a tool or answers in text, of the allowed tools when
  /// they are named.
  validated,
}
