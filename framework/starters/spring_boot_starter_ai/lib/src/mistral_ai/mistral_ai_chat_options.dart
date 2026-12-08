import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_messages.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The options of Mistral AI's chat model: the portable ones, and the
/// safety prompt, the seed, the format of the answer, the number of
/// answers, tools of the application's own, how the model picks tools and
/// how hard it thinks.
///
/// Only what is set is sent: Mistral's own defaults stand for the rest
/// (Spring AI 2.1 sends `temperature` 0.7, `top_p` 1, the penalties 0 and
/// `safe_prompt` false when not set). `topK` is not sent (the model logs
/// a warning once): Mistral AI's API has no `top_k`.
///
/// ```dart
/// Future<String?> planReading(ChatClient chat) => chat
///     .prompt('Plan my reading for next week: three short novels.')
///     .options(
///       const MistralAiChatOptions(reasoningEffort: 'high', randomSeed: 42),
///     )
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `MistralAiChatOptions`.
class MistralAiChatOptions extends ChatOptions
    implements StructuredOutputChatOptions {
  /// Options with these values; `null` leaves a value to the model.
  const MistralAiChatOptions({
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
    this.safePrompt,
    this.randomSeed,
    this.responseFormat,
    this.outputSchema,
    this.n,
    this.tools,
    this.toolChoice,
    this.reasoningEffort,
  });

  /// Whether a safety prompt goes before the conversation (Mistral's
  /// default: no).
  final bool? safePrompt;

  /// The seed of the sampling, for the same answer to the same prompt.
  final int? randomSeed;

  /// The format of the answer, such as
  /// `MistralAiResponseFormat.jsonObject()`. [outputSchema] wins over it.
  final MistralAiResponseFormat? responseFormat;

  /// The JSON Schema of the answer, sent as a strict `json_schema` format
  /// named `custom_schema` (Spring AI's).
  @override
  final Map<String, Object?>? outputSchema;

  /// How many answers (each a generation).
  final int? n;

  /// Tools the model may call that have no callback here: the application
  /// runs their calls itself. Sent only when there are no
  /// `toolCallbacks`, whose tools replace them (as in Spring AI); a
  /// prompt's are added to the default ones.
  ///
  /// Spring AI (Java): `getTools()`.
  final List<MistralAiTool>? tools;

  /// How the model picks tools.
  final MistralAiToolChoice? toolChoice;

  /// How hard a reasoning model thinks: `none`, `minimal`, `low`,
  /// `medium`, `high`, `xhigh` or `max` (the values a model takes vary).
  final String? reasoningEffort;

  @override
  MistralAiChatOptions withOutputSchema(Map<String, Object?> schema) =>
      _copy(outputSchema: schema);

  @override
  MistralAiChatOptions mergedWith(ChatOptions? over) {
    if (over == null) {
      return this;
    }
    final base = super.mergedWith(over);
    final own = over is MistralAiChatOptions ? over : null;
    return MistralAiChatOptions(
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
      safePrompt: own?.safePrompt ?? safePrompt,
      randomSeed: own?.randomSeed ?? randomSeed,
      responseFormat: own?.responseFormat ?? responseFormat,
      outputSchema: own?.outputSchema ?? outputSchema,
      n: own?.n ?? n,
      tools: switch ((tools, own?.tools)) {
        (final base?, final over?) => List.unmodifiable([...base, ...over]),
        (final base, final over) => over ?? base,
      },
      toolChoice: own?.toolChoice ?? toolChoice,
      reasoningEffort: own?.reasoningEffort ?? reasoningEffort,
    );
  }

  /// These options with other [toolCallbacks].
  @override
  MistralAiChatOptions withTools(List<ToolCallback> toolCallbacks) =>
      _copy(toolCallbacks: toolCallbacks);

  MistralAiChatOptions _copy({
    Map<String, Object?>? outputSchema,
    List<ToolCallback>? toolCallbacks,
  }) => MistralAiChatOptions(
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
    safePrompt: safePrompt,
    randomSeed: randomSeed,
    responseFormat: responseFormat,
    outputSchema: outputSchema ?? this.outputSchema,
    n: n,
    tools: tools,
    toolChoice: toolChoice,
    reasoningEffort: reasoningEffort,
  );
}

/// How the model picks tools.
///
/// Spring AI (Java): `MistralAiApi.ChatCompletionRequest.ToolChoice`.
enum MistralAiToolChoice {
  /// The model answers or calls tools, as it decides.
  auto,

  /// The model calls no tool.
  none,

  /// The model calls one tool or more.
  any,

  /// The model calls one tool or more (as [any]).
  required,
}
