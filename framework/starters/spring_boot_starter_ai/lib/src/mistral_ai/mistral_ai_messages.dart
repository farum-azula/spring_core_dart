import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of Mistral AI's chat API (`POST /v1/chat/completions`). It
/// has no `top_k`: Mistral AI's API takes none.
///
/// Spring AI (Java): `MistralAiApi.ChatCompletionRequest`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class MistralAiChatRequest {
  /// A request for [model] with [messages].
  const MistralAiChatRequest({
    required this.model,
    required this.messages,
    this.tools,
    this.toolChoice,
    this.temperature,
    this.topP,
    this.maxTokens,
    this.n,
    this.presencePenalty,
    this.frequencyPenalty,
    this.stream,
    this.safePrompt,
    this.stop,
    this.reasoningEffort,
    this.randomSeed,
    this.responseFormat,
  });

  /// The model, such as `mistral-large-4-0`.
  final String model;

  /// The messages of the conversation.
  final List<MistralAiMessage> messages;

  /// The tools the model may call.
  final List<MistralAiTool>? tools;

  /// `auto`, `none`, `any` or `required`.
  final String? toolChoice;

  /// How random the answer is.
  final double? temperature;

  /// Nucleus sampling.
  final double? topP;

  /// The most tokens of the answer.
  final int? maxTokens;

  /// How many answers.
  final int? n;

  /// How much a token that appeared at all is penalized.
  final double? presencePenalty;

  /// How much a token repeated often is penalized.
  final double? frequencyPenalty;

  /// Whether the answer comes as server-sent events.
  final bool? stream;

  /// Whether a safety prompt goes before the conversation.
  final bool? safePrompt;

  /// Texts that end the answer.
  final List<String>? stop;

  /// How hard a reasoning model thinks.
  final String? reasoningEffort;

  /// The seed of the sampling.
  final int? randomSeed;

  /// The format of the answer: text, JSON, or the JSON of a schema.
  final MistralAiResponseFormat? responseFormat;
}

/// One message of a conversation, in a request or an answer.
///
/// [content] is text or a list of chunks (as JSON maps: `text`,
/// `image_url`, `document_url`, `thinking`, `reference`, ...).
///
/// Spring AI (Java): `MistralAiApi.ChatCompletionMessage`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class MistralAiMessage {
  /// A message of [role] with [content].
  const MistralAiMessage({
    this.role,
    this.content,
    this.name,
    this.toolCalls,
    this.toolCallId,
  });

  /// `system`, `user`, `assistant` or `tool`; in a streamed delta only in
  /// the first.
  final String? role;

  /// Text, or the chunks of the message.
  final Object? content;

  /// A tool message's tool name.
  final String? name;

  /// An assistant message's tool calls.
  final List<MistralAiToolCall>? toolCalls;

  /// A tool message's call id.
  final String? toolCallId;
}

/// A tool call of an assistant message, or a piece of one in a streamed
/// delta.
///
/// Spring AI (Java): `MistralAiApi.ChatCompletionMessage.ToolCall`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class MistralAiToolCall {
  /// The call [id] of [function].
  const MistralAiToolCall({this.id, this.type, this.function, this.index});

  /// The call's id.
  final String? id;

  /// `function`.
  final String? type;

  /// The function and its arguments.
  final MistralAiFunctionCall? function;

  /// The call's position among the answer's calls.
  final int? index;
}

/// The function of a tool call: its [name] and its [arguments] (JSON
/// text, or a JSON object).
///
/// Spring AI (Java):
/// `MistralAiApi.ChatCompletionMessage.ChatCompletionFunction`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class MistralAiFunctionCall {
  /// The call of [name] with [arguments].
  const MistralAiFunctionCall({this.name, this.arguments});

  /// The tool's name.
  final String? name;

  /// The arguments: JSON text (as sent), or a JSON object.
  final Object? arguments;
}

/// A tool the model may call: a `function`.
///
/// ```dart
/// const withFindBooks = MistralAiChatOptions(
///   tools: [
///     MistralAiTool(
///       function: MistralAiFunction(
///         name: 'findBooks',
///         description: 'Finds books in the catalog by a phrase',
///         parameters: {
///           'type': 'object',
///           'properties': {
///             'phrase': {'type': 'string'},
///           },
///           'required': ['phrase'],
///         },
///       ),
///     ),
///   ],
/// );
/// ```
///
/// Spring AI (Java): `MistralAiApi.FunctionTool`.
@Introspected()
class MistralAiTool {
  /// The tool of [function].
  const MistralAiTool({required this.function, this.type = 'function'});

  /// `function`.
  final String type;

  /// The function.
  final MistralAiFunction function;
}

/// A function the model may call: its [name], what it does and its
/// arguments' JSON Schema.
///
/// Spring AI (Java): `MistralAiApi.FunctionTool.Function`.
@Introspected()
class MistralAiFunction {
  /// The function [name].
  const MistralAiFunction({
    required this.name,
    required this.description,
    required this.parameters,
  });

  /// The tool's name.
  final String name;

  /// What it does.
  final String description;

  /// The JSON Schema of the arguments.
  final Map<String, Object?> parameters;
}

/// The format of the answer: `text`, `json_object`, or `json_schema` with
/// a [jsonSchema].
///
/// Spring AI (Java):
/// `MistralAiApi.ChatCompletionRequest.ResponseFormat`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class MistralAiResponseFormat {
  /// The format of [type].
  const MistralAiResponseFormat({required this.type, this.jsonSchema});

  /// Plain text.
  const MistralAiResponseFormat.text() : type = 'text', jsonSchema = null;

  /// Any JSON object (JSON mode: the prompt must ask for JSON too).
  const MistralAiResponseFormat.jsonObject()
    : type = 'json_object',
      jsonSchema = null;

  /// The JSON of [schema].
  const MistralAiResponseFormat.jsonSchema(MistralAiJsonSchema schema)
    : type = 'json_schema',
      jsonSchema = schema;

  /// `text`, `json_object` or `json_schema`.
  final String type;

  /// The schema of a `json_schema` format.
  final MistralAiJsonSchema? jsonSchema;
}

/// A named JSON Schema of the answer.
///
/// Spring AI (Java):
/// `MistralAiApi.ChatCompletionRequest.ResponseFormat.JsonSchema`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class MistralAiJsonSchema {
  /// The schema [name].
  const MistralAiJsonSchema({
    required this.name,
    required this.schema,
    this.strict,
  });

  /// The schema's name.
  final String name;

  /// The JSON Schema.
  final Map<String, Object?> schema;

  /// Whether the answer must follow [schema] exactly.
  final bool? strict;
}

/// An answer of the chat API.
///
/// Spring AI (Java): `MistralAiApi.ChatCompletion`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class MistralAiChatCompletion {
  /// An answer [id] with its [choices].
  const MistralAiChatCompletion({
    this.id,
    this.model,
    this.created,
    this.choices,
    this.usage,
    this.error,
  });

  /// The answer's id.
  final String? id;

  /// The model that answered.
  final String? model;

  /// When it answered, in seconds since the epoch.
  final int? created;

  /// The answers, one unless `n` asked for more; `null` when the answer
  /// has no `choices`, which the chat model refuses.
  final List<MistralAiChoice>? choices;

  /// The tokens used.
  final MistralAiUsage? usage;

  /// The failure a successful answer carries in place of choices, which
  /// the chat model throws.
  final MistralAiError? error;
}

/// One answer of a completion.
///
/// Spring AI (Java): `MistralAiApi.ChatCompletion.Choice`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class MistralAiChoice {
  /// The [message] of the answer [index], stopped by [finishReason].
  const MistralAiChoice({this.index, this.message, this.finishReason});

  /// The position of the answer.
  final int? index;

  /// The model's message.
  final MistralAiMessage? message;

  /// Why the answer ended: `stop`, `length`, `model_length`, `error`,
  /// `tool_calls`.
  final String? finishReason;
}

/// The tokens of a call.
///
/// Spring AI (Java): `MistralAiApi.Usage`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class MistralAiUsage {
  /// The usage of [promptTokens] and [completionTokens].
  const MistralAiUsage({
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
    this.promptTokensDetails,
  });

  /// The prompt's tokens, cached ones included.
  final int? promptTokens;

  /// The answer's tokens.
  final int? completionTokens;

  /// All tokens.
  final int? totalTokens;

  /// The prompt's tokens read from the cache.
  final MistralAiPromptTokensDetails? promptTokensDetails;
}

/// The prompt's tokens read from the cache.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class MistralAiPromptTokensDetails {
  /// The details of [cachedTokens].
  const MistralAiPromptTokensDetails({this.cachedTokens});

  /// The prompt's tokens read from the cache.
  final int? cachedTokens;
}

/// One chunk of a streamed answer: the deltas of its [choices], and at
/// the end the [usage].
///
/// Spring AI (Java): `MistralAiApi.ChatCompletionChunk`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class MistralAiChatCompletionChunk {
  /// A chunk of [choices].
  const MistralAiChatCompletionChunk({
    this.id,
    this.model,
    this.choices = const [],
    this.usage,
    this.error,
  });

  /// The answer's id, the same in every chunk.
  final String? id;

  /// The model that answers.
  final String? model;

  /// The deltas, one per answer.
  final List<MistralAiChunkChoice> choices;

  /// The tokens used, in the last chunk.
  final MistralAiUsage? usage;

  /// The failure that ends the stream.
  final MistralAiError? error;
}

/// An error in a successful answer or a streamed chunk, as OpenAI's
/// format writes it (`{"error": {"message": ..., "type": ..., "code":
/// ...}}`).
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class MistralAiError {
  /// The error saying [message].
  const MistralAiError({this.message, this.type, this.code});

  /// What went wrong.
  final String? message;

  /// Such as `invalid_request_error`.
  final String? type;

  /// Its code: a text or a number.
  final Object? code;
}

/// The delta of one answer in a chunk.
///
/// Spring AI (Java): `MistralAiApi.ChatCompletionChunk.ChunkChoice`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class MistralAiChunkChoice {
  /// The [delta] of the answer [index].
  const MistralAiChunkChoice({this.index, this.delta, this.finishReason});

  /// The position of the answer.
  final int? index;

  /// What is new.
  final MistralAiMessage? delta;

  /// Why the answer ended, in its last chunk.
  final String? finishReason;
}
