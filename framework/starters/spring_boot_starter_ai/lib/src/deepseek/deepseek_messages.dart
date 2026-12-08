import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';

/// A request of DeepSeek's chat API (`POST /chat/completions`, OpenAI's
/// format): the answer is OpenAI's `OpenAiChatCompletion` (its streamed
/// chunks `OpenAiChatCompletionChunk`), which this module reads too.
///
/// No `frequency_penalty` nor `presence_penalty`: DeepSeek ignores them.
///
/// Spring AI (Java): `DeepSeekApi.ChatCompletionRequest`.
@Introspected(classes: [OpenAiChatCompletionChunk])
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class DeepSeekChatRequest {
  /// A request for [model] with [messages].
  const DeepSeekChatRequest({
    required this.model,
    required this.messages,
    this.maxTokens,
    this.responseFormat,
    this.stop,
    this.stream,
    this.temperature,
    this.topP,
    this.logprobs,
    this.topLogprobs,
    this.tools,
    this.toolChoice,
    this.thinking,
    this.reasoningEffort,
  });

  /// The model, such as `deepseek-flash`.
  final String model;

  /// The messages of the conversation.
  final List<DeepSeekMessage> messages;

  /// The most tokens of the answer.
  final int? maxTokens;

  /// The format of the answer: `text` or `json_object`.
  final OpenAiResponseFormat? responseFormat;

  /// Texts that end the answer.
  final List<String>? stop;

  /// Whether the answer comes as server-sent events.
  final bool? stream;

  /// How random the answer is (no effect in thinking mode).
  final double? temperature;

  /// Nucleus sampling (what DeepSeek uses of it depends on the model and
  /// the mode).
  final double? topP;

  /// Whether the answer comes with the log probabilities of its tokens.
  final bool? logprobs;

  /// How many of the most likely tokens come with each token's log
  /// probability.
  final int? topLogprobs;

  /// The tools the model may call.
  final List<OpenAiTool>? tools;

  /// `auto`, `none`, `required`, or a function by name.
  final Object? toolChoice;

  /// Whether the model thinks.
  final DeepSeekThinking? thinking;

  /// How hard the model thinks: `none`, `low`, `high` or `max`.
  final String? reasoningEffort;
}

/// One message of a request.
///
/// Spring AI (Java): `DeepSeekApi.ChatCompletionMessage`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class DeepSeekMessage {
  /// A message of [role] with [content].
  const DeepSeekMessage({
    required this.role,
    this.content,
    this.name,
    this.toolCallId,
    this.toolCalls,
    this.prefix,
    this.reasoningContent,
  });

  /// `system`, `user`, `assistant` or `tool`.
  final String role;

  /// Text, or the parts of a user message (as JSON maps: `text`,
  /// `image_url`).
  final Object? content;

  /// A participant's name.
  final String? name;

  /// A tool message's call id.
  final String? toolCallId;

  /// An assistant message's tool calls.
  final List<OpenAiToolCall>? toolCalls;

  /// Whether the last assistant message is the start the answer goes on
  /// from (chat prefix completion, DeepSeek's beta).
  final bool? prefix;

  /// An assistant message's reasoning, sent back as it came.
  final String? reasoningContent;
}

/// Whether the model thinks: `enabled` (DeepSeek's default) or
/// `disabled`.
///
/// Spring AI (Java): `DeepSeekApi.ChatCompletionRequest.Thinking`.
@Introspected()
class DeepSeekThinking {
  /// Thinking of [type].
  const DeepSeekThinking(this.type);

  /// The model thinks.
  static const enabled = DeepSeekThinking('enabled');

  /// The model does not think.
  static const disabled = DeepSeekThinking('disabled');

  /// `enabled` or `disabled`.
  final String type;
}
