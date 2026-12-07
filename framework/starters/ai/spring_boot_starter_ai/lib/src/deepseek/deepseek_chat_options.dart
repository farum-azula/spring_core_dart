import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The options of DeepSeek's chat model: the portable ones, and thinking,
/// the effort, the format of the answer, the log probabilities of its
/// tokens, tools of the application's own and how the model picks tools.
///
/// `frequencyPenalty`, `presencePenalty` and `topK` are not sent (the
/// model logs a warning once and drops them): DeepSeek ignores the
/// penalties and has no `top_k`. In thinking mode (DeepSeek's default)
/// `temperature` has no effect and `topP` is mostly ignored; they are sent
/// with a warning, as Spring AI 2.1 does.
///
/// DeepSeek has no JSON Schema of the answer (only
/// `OpenAiResponseFormat.jsonObject()`), so `entity<T>()` asks for the
/// JSON in the prompt.
///
/// ```dart
/// Future<String?> titleNote(ChatClient chat, String note) => chat
///     .prompt('Give this note a short title: $note')
///     .options(
///       const DeepSeekChatOptions(
///         thinking: DeepSeekThinking.disabled,
///         temperature: 0.2,
///       ),
///     )
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `DeepSeekChatOptions`.
class DeepSeekChatOptions extends ChatOptions {
  /// Options with these values; `null` leaves a value to the model.
  const DeepSeekChatOptions({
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
    this.responseFormat,
    this.logprobs,
    this.topLogprobs,
    this.tools,
    this.toolChoice,
    this.thinking,
    this.reasoningEffort,
  });

  /// The format of the answer: `OpenAiResponseFormat.jsonObject()` (the
  /// prompt must ask for JSON too) or `.text()`.
  final OpenAiResponseFormat? responseFormat;

  /// Whether the answer comes with the log probabilities of its tokens
  /// (in each generation's metadata, `logprobs`).
  ///
  /// Spring AI (Java): `getLogprobs()`.
  final bool? logprobs;

  /// How many of the most likely tokens come with each token's log
  /// probability, 0 to 20 (with [logprobs]).
  ///
  /// Spring AI (Java): `getTopLogprobs()`.
  final int? topLogprobs;

  /// Tools the model may call that have no callback here: the application
  /// runs their calls itself. Sent only when there are no
  /// `toolCallbacks`, whose tools replace them (as in Spring AI); a
  /// prompt's are added to the default ones.
  ///
  /// Spring AI (Java): `getTools()`.
  final List<OpenAiTool>? tools;

  /// How the model picks tools.
  final DeepSeekToolChoice? toolChoice;

  /// Whether the model thinks (DeepSeek's default: it does). Wins over
  /// [reasoningEffort] for the mode.
  final DeepSeekThinking? thinking;

  /// How hard the model thinks: `none` (no thinking), `low`, `high`
  /// (DeepSeek's default) or `max`.
  final String? reasoningEffort;

  @override
  DeepSeekChatOptions mergedWith(ChatOptions? over) {
    if (over == null) {
      return this;
    }
    final base = super.mergedWith(over);
    final own = over is DeepSeekChatOptions ? over : null;
    return DeepSeekChatOptions(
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
      responseFormat: own?.responseFormat ?? responseFormat,
      logprobs: own?.logprobs ?? logprobs,
      topLogprobs: own?.topLogprobs ?? topLogprobs,
      tools: switch ((tools, own?.tools)) {
        (final base?, final over?) => List.unmodifiable([...base, ...over]),
        (final base, final over) => over ?? base,
      },
      toolChoice: own?.toolChoice ?? toolChoice,
      thinking: own?.thinking ?? thinking,
      reasoningEffort: own?.reasoningEffort ?? reasoningEffort,
    );
  }

  /// These options with other [toolCallbacks].
  @override
  DeepSeekChatOptions withTools(List<ToolCallback> toolCallbacks) =>
      DeepSeekChatOptions(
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
        responseFormat: responseFormat,
        logprobs: logprobs,
        topLogprobs: topLogprobs,
        tools: tools,
        toolChoice: toolChoice,
        thinking: thinking,
        reasoningEffort: reasoningEffort,
      );
}

/// How the model picks tools: `auto`, `none`, `required`, or one function
/// by its name. DeepSeek refuses `required` and a function in thinking
/// mode.
///
/// Spring AI (Java): `DeepSeekApi.ChatCompletionRequest.ToolChoiceBuilder`.
final class DeepSeekToolChoice {
  /// The function [name] only.
  DeepSeekToolChoice.function(String name)
    : value = {
        'type': 'function',
        'function': {'name': name},
      };

  const DeepSeekToolChoice._(String this.value);

  /// The model answers or calls tools, as it decides.
  static const auto = DeepSeekToolChoice._('auto');

  /// The model calls no tool.
  static const none = DeepSeekToolChoice._('none');

  /// The model calls one tool or more.
  static const required = DeepSeekToolChoice._('required');

  /// The choice named by [text]: `auto`, `none` or `required` (in any
  /// case); `null` for no text, an [ArgumentError] for another name.
  static DeepSeekToolChoice? parse(String? text) =>
      switch (text?.trim().toLowerCase()) {
        null || '' => null,
        'auto' => auto,
        'none' => none,
        'required' => required,
        final other => throw ArgumentError.value(
          other,
          'toolChoice',
          'is auto, none or required',
        ),
      };

  /// The request's `tool_choice`: the name of a mode, or the function by
  /// name.
  final Object value;
}
