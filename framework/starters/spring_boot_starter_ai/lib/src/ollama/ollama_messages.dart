import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of Ollama's chat API (`POST /api/chat`).
///
/// Spring AI (Java): `OllamaApi.ChatRequest`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OllamaChatRequest {
  /// A request for [model] with [messages], whole or streamed by
  /// [stream].
  const OllamaChatRequest({
    required this.model,
    required this.messages,
    required this.stream,
    this.tools,
    this.format,
    this.options,
    this.think,
    this.keepAlive,
    this.truncate,
  });

  /// The model, such as `qwen3:8b`.
  final String model;

  /// The messages of the conversation.
  final List<OllamaMessage> messages;

  /// Whether the answer comes as newline-delimited JSON (Ollama's default
  /// is `true`, so it is always sent).
  final bool stream;

  /// The tools the model may call.
  final List<OllamaTool>? tools;

  /// `json`, or the JSON Schema of the answer.
  final Object? format;

  /// The model's parameters (`temperature`, `num_ctx`, ...).
  final Map<String, Object?>? options;

  /// Whether a thinking model thinks: `true`, `false` or a level.
  final Object? think;

  /// How long the model stays loaded after the request, such as `5m`.
  final String? keepAlive;

  /// Whether a conversation over the context window is cut at its start
  /// instead of refused.
  final bool? truncate;
}

/// One message of a conversation, in a request or an answer.
///
/// Spring AI (Java): `OllamaApi.Message`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OllamaMessage {
  /// A message of [role] with [content].
  const OllamaMessage({
    required this.role,
    this.content,
    this.thinking,
    this.images,
    this.toolCalls,
    this.toolName,
    this.toolCallId,
  });

  /// `system`, `user`, `assistant` or `tool`.
  final String role;

  /// The text (a piece of it in a streamed answer).
  final String? content;

  /// What a thinking model thought (a piece of it in a streamed answer).
  final String? thinking;

  /// The images of a user message, base64.
  final List<String>? images;

  /// An assistant message's tool calls.
  final List<OllamaToolCall>? toolCalls;

  /// A tool message's tool name.
  final String? toolName;

  /// A tool message's call id.
  final String? toolCallId;
}

/// A tool call of an assistant message: always whole, also in a stream.
///
/// Spring AI (Java): `OllamaApi.Message.ToolCall`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class OllamaToolCall {
  /// The call [id] of [function].
  const OllamaToolCall({required this.function, this.id});

  /// The call's id; `null` from a version of Ollama that gives none.
  final String? id;

  /// The function and its arguments.
  final OllamaToolCallFunction function;
}

/// The function of a tool call: its [name] and its [arguments].
///
/// Spring AI (Java): `OllamaApi.Message.ToolCallFunction`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class OllamaToolCallFunction {
  /// The call of [name] with [arguments].
  const OllamaToolCallFunction({
    required this.name,
    this.arguments = const {},
    this.index,
  });

  /// The tool's name.
  final String name;

  /// The arguments, a JSON object.
  final Map<String, Object?> arguments;

  /// The call's position among the answer's calls.
  final int? index;
}

/// A tool the model may call: a `function`.
///
/// Spring AI (Java): `OllamaApi.ChatRequest.Tool`.
@Introspected()
class OllamaTool {
  /// The tool of [function].
  const OllamaTool({required this.function, this.type = 'function'});

  /// `function`.
  final String type;

  /// The function.
  final OllamaFunction function;
}

/// A function the model may call: its [name], what it does and its
/// arguments' JSON Schema.
///
/// Spring AI (Java): `OllamaApi.ChatRequest.Tool.Function`.
@Introspected()
class OllamaFunction {
  /// The function [name].
  const OllamaFunction({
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

/// An answer of the chat API, or one line of a streamed answer: the last
/// one is `done`, with the reason and the counts. A stream that fails
/// after it began ends with a line of an [error].
///
/// Spring AI (Java): `OllamaApi.ChatResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OllamaChatResponse {
  /// An answer of [model] with [message].
  const OllamaChatResponse({
    this.model,
    this.createdAt,
    this.message,
    this.done,
    this.doneReason,
    this.totalDuration,
    this.loadDuration,
    this.promptEvalCount,
    this.promptEvalCachedCount,
    this.promptEvalDuration,
    this.evalCount,
    this.evalDuration,
    this.error,
  });

  /// The model that answered.
  final String? model;

  /// When the answer (the line) was made, in ISO 8601.
  final String? createdAt;

  /// The model's message (a piece of it in a stream).
  final OllamaMessage? message;

  /// Whether it is the whole answer or the last line.
  final bool? done;

  /// Why the answer ended: `stop`, `length`, `load`, `unload`.
  final String? doneReason;

  /// The time of the whole request, in nanoseconds.
  final int? totalDuration;

  /// The time spent loading the model, in nanoseconds.
  final int? loadDuration;

  /// The prompt's tokens.
  final int? promptEvalCount;

  /// The prompt's tokens read from the cache.
  final int? promptEvalCachedCount;

  /// The time spent reading the prompt, in nanoseconds.
  final int? promptEvalDuration;

  /// The answer's tokens.
  final int? evalCount;

  /// The time spent writing the answer, in nanoseconds.
  final int? evalDuration;

  /// What went wrong, in the last line of a stream that failed.
  final String? error;
}

/// The answer of `GET /api/tags`: the models Ollama has.
///
/// Spring AI (Java): `OllamaApi.ListModelResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OllamaListModelResponse {
  /// The list of [models].
  const OllamaListModelResponse({this.models});

  /// The models; `null` when the answer has no `models`, which
  /// `OllamaModelManager` refuses rather than read as none.
  final List<OllamaModelSummary>? models;
}

/// A model Ollama has.
///
/// Spring AI (Java): `OllamaApi.Model`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OllamaModelSummary {
  /// The model [name].
  const OllamaModelSummary({
    required this.name,
    this.model,
    this.modifiedAt,
    this.size,
    this.digest,
  });

  /// Its name with its tag, such as `qwen3:latest`.
  final String name;

  /// Its name again.
  final String? model;

  /// When it last changed, in ISO 8601.
  final String? modifiedAt;

  /// Its size in bytes.
  final int? size;

  /// Its digest.
  final String? digest;
}

/// A request of `POST /api/pull`.
///
/// Spring AI (Java): `OllamaApi.PullModelRequest`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OllamaPullModelRequest {
  /// The pull of [model], its progress streamed.
  const OllamaPullModelRequest({required this.model, this.stream = true});

  /// The model, such as `qwen3:8b`.
  final String model;

  /// Whether the progress comes as newline-delimited JSON.
  final bool stream;
}

/// One line of a pull's progress: `pulling manifest`, ..., `success`, or
/// an [error].
///
/// Spring AI (Java): `OllamaApi.ProgressResponse`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OllamaProgressResponse {
  /// The progress of [status].
  const OllamaProgressResponse({
    this.status,
    this.digest,
    this.total,
    this.completed,
    this.error,
  });

  /// What the pull is doing.
  final String? status;

  /// The layer being downloaded.
  final String? digest;

  /// The layer's bytes.
  final int? total;

  /// The layer's bytes downloaded.
  final int? completed;

  /// What went wrong.
  final String? error;
}

/// A request of `DELETE /api/delete`.
///
/// Spring AI (Java): `OllamaApi.DeleteModelRequest`.
@Introspected()
class OllamaDeleteModelRequest {
  /// The deletion of [model].
  const OllamaDeleteModelRequest({required this.model});

  /// The model, such as `qwen3:8b`.
  final String model;
}
