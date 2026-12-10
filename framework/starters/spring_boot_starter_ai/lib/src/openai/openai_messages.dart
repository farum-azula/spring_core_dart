import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of the Chat Completions API (`POST /chat/completions`).
///
/// [extra] holds the properties of `OpenAiChatOptions.extraBody`, written
/// into the request as they are (a compatible server's own parameters).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiChatRequest {
  /// A request for [model] with [messages].
  const OpenAiChatRequest({
    required this.model,
    required this.messages,
    this.maxTokens,
    this.maxCompletionTokens,
    this.temperature,
    this.topP,
    this.frequencyPenalty,
    this.presencePenalty,
    this.stop,
    this.seed,
    this.logitBias,
    this.logprobs,
    this.topLogprobs,
    this.n,
    this.modalities,
    this.audio,
    this.tools,
    this.toolChoice,
    this.parallelToolCalls,
    this.responseFormat,
    this.reasoningEffort,
    this.verbosity,
    this.serviceTier,
    this.promptCacheKey,
    this.safetyIdentifier,
    this.user,
    this.store,
    this.metadata,
    this.stream,
    this.streamOptions,
    this.extra = const {},
  });

  /// The model, such as `gpt-6.1-terra`.
  final String model;

  /// The messages of the conversation.
  final List<OpenAiMessage> messages;

  /// The most tokens of the answer (deprecated by OpenAI).
  final int? maxTokens;

  /// The most tokens of the answer, reasoning included.
  final int? maxCompletionTokens;

  /// How random the answer is, 0 to 2.
  final double? temperature;

  /// Nucleus sampling, 0 to 1.
  final double? topP;

  /// How much a token repeated often is penalized, -2 to 2.
  final double? frequencyPenalty;

  /// How much a token that appeared at all is penalized, -2 to 2.
  final double? presencePenalty;

  /// Texts that end the answer (up to 4).
  final List<String>? stop;

  /// The seed of a sampling meant to be repeatable.
  final int? seed;

  /// How much more or less likely each token (by its id, as text) is,
  /// -100 to 100.
  final Map<String, int>? logitBias;

  /// Whether the answer's tokens come with their log probabilities.
  final bool? logprobs;

  /// How many of the likeliest tokens at each position come with their
  /// log probabilities, 0 to 20.
  final int? topLogprobs;

  /// How many answers to give.
  final int? n;

  /// What the answer is made of: `text`, and `audio` for an audio model.
  final List<String>? modalities;

  /// The voice and format of an audio answer.
  final OpenAiAudioParameters? audio;

  /// The tools the model may call.
  final List<OpenAiTool>? tools;

  /// Which tool the model calls: `auto`, `none`, `required`, or a function
  /// (`{"type": "function", "function": {"name": ...}}`).
  final Object? toolChoice;

  /// Whether the model may call several tools at once.
  final bool? parallelToolCalls;

  /// The format of the answer: text, JSON, or the JSON of a schema.
  final OpenAiResponseFormat? responseFormat;

  /// How hard a reasoning model thinks.
  final String? reasoningEffort;

  /// How long the answer is: `low`, `medium` or `high`.
  final String? verbosity;

  /// The processing tier.
  final String? serviceTier;

  /// The key that groups requests of one prompt prefix for the cache.
  final String? promptCacheKey;

  /// A stable, hashed id of the end user, for OpenAI's abuse checks.
  final String? safetyIdentifier;

  /// The end user's id (deprecated by OpenAI for [safetyIdentifier] and
  /// [promptCacheKey]).
  final String? user;

  /// Whether OpenAI keeps the answer.
  final bool? store;

  /// Up to 16 key-value pairs kept with a stored answer.
  final Map<String, String>? metadata;

  /// Whether the answer comes as server-sent events.
  final bool? stream;

  /// What a streamed answer adds: its usage at the end.
  final OpenAiStreamOptions? streamOptions;

  /// Other properties, written into the request as they are.
  @JsonAnyGetter()
  final Map<String, Object?> extra;
}

/// One message of a conversation, in a request or an answer.
///
/// [content] is text, or (in a user message) a list of
/// [OpenAiContentPart]s. [reasoningContent] and [reasoning] are what some
/// compatible servers add to an answer (DeepSeek's `reasoning_content`,
/// Groq's `reasoning`); OpenAI shows no reasoning on this API. [audio] is
/// the spoken answer of an audio model.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiMessage {
  /// A message of [role] with [content].
  const OpenAiMessage({
    required this.role,
    this.content,
    this.toolCalls,
    this.toolCallId,
    this.refusal,
    this.reasoningContent,
    this.reasoning,
    this.audio,
  });

  /// `system`, `developer`, `user`, `assistant` or `tool`.
  final String role;

  /// Text, or the parts of a user message.
  final Object? content;

  /// An assistant message's tool calls.
  final List<OpenAiToolCall>? toolCalls;

  /// A tool message's call id.
  final String? toolCallId;

  /// Why the model refused, in place of an answer.
  final String? refusal;

  /// The reasoning of a compatible server (DeepSeek).
  final String? reasoningContent;

  /// The reasoning of a compatible server (Groq).
  final String? reasoning;

  /// The spoken answer of an audio model (`modalities` with `audio`).
  final OpenAiChatAudio? audio;
}

/// The spoken answer of an audio model: the [data] in the format asked
/// for, its [transcript], and the [id] OpenAI keeps it under until
/// [expiresAt].
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiChatAudio {
  /// The audio [id] of [data].
  const OpenAiChatAudio({this.id, this.data, this.transcript, this.expiresAt});

  /// The audio's id (`audio_...`).
  final String? id;

  /// The audio's bytes in base64.
  final String? data;

  /// What the audio says.
  final String? transcript;

  /// When OpenAI forgets the audio, in seconds since the epoch.
  final int? expiresAt;
}

/// A part of a user message: `text`, an `image_url`, an `input_audio` or a
/// `file`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiContentPart {
  /// A part of [type].
  const OpenAiContentPart({
    required this.type,
    this.text,
    this.imageUrl,
    this.inputAudio,
    this.file,
  });

  /// A `text` part.
  const OpenAiContentPart.text(String this.text)
    : type = 'text',
      imageUrl = null,
      inputAudio = null,
      file = null;

  /// An `image_url` part.
  const OpenAiContentPart.image(OpenAiImageUrl this.imageUrl)
    : type = 'image_url',
      text = null,
      inputAudio = null,
      file = null;

  /// An `input_audio` part.
  const OpenAiContentPart.audio(OpenAiInputAudio this.inputAudio)
    : type = 'input_audio',
      text = null,
      imageUrl = null,
      file = null;

  /// A `file` part.
  const OpenAiContentPart.file(OpenAiFile this.file)
    : type = 'file',
      text = null,
      imageUrl = null,
      inputAudio = null;

  /// `text`, `image_url`, `input_audio` or `file`.
  final String type;

  /// A `text` part's text.
  final String? text;

  /// An `image_url` part's image.
  final OpenAiImageUrl? imageUrl;

  /// An `input_audio` part's audio.
  final OpenAiInputAudio? inputAudio;

  /// A `file` part's file.
  final OpenAiFile? file;
}

/// The audio of a user message: its bytes in base64 and their format.
@Introspected()
class OpenAiInputAudio {
  /// The audio [data] of [format].
  const OpenAiInputAudio({required this.data, required this.format});

  /// The bytes in base64.
  final String data;

  /// `wav` or `mp3`.
  final String format;
}

/// A file of a user message (a PDF): its bytes as a `data:` URL (or, on
/// some compatible servers, its address) with its name, or the id of a
/// file uploaded to OpenAI.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiFile {
  /// The file of [fileData] named [filename], or of [fileId].
  const OpenAiFile({this.fileData, this.filename, this.fileId});

  /// A `data:application/pdf;base64,...` URL.
  final String? fileData;

  /// The file's name, such as `report.pdf`.
  final String? filename;

  /// The id of a file uploaded to OpenAI (`file-...`).
  final String? fileId;
}

/// An image of a user message: its address, or its bytes as a `data:`
/// URL.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiImageUrl {
  /// The image at [url], looked at in [detail].
  const OpenAiImageUrl({required this.url, this.detail});

  /// An `https:` address or a `data:image/png;base64,...` URL.
  final String url;

  /// `auto`, `low`, `high` or `original`; `null` for `auto`.
  final String? detail;
}

/// A tool call of an assistant message, or a piece of one in a streamed
/// delta (its [index], the [id] and name in the first piece only).
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiToolCall {
  /// The call [id] of [function].
  const OpenAiToolCall({this.id, this.type, this.function, this.index});

  /// The call's id (`call_...`).
  final String? id;

  /// `function`.
  final String? type;

  /// The function and its arguments.
  final OpenAiFunctionCall? function;

  /// The call's position among the answer's calls, in a streamed delta.
  final int? index;
}

/// The function of a tool call: its [name] and its [arguments] (JSON
/// text, in pieces in a stream).
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiFunctionCall {
  /// The call of [name] with [arguments].
  const OpenAiFunctionCall({this.name, this.arguments});

  /// The tool's name.
  final String? name;

  /// The arguments as JSON text.
  final String? arguments;
}

/// A tool the model may call: a `function`.
@Introspected()
class OpenAiTool {
  /// The tool of [function].
  const OpenAiTool({required this.function, this.type = 'function'});

  /// `function`.
  final String type;

  /// The function.
  final OpenAiFunction function;
}

/// A function the model may call: its [name], what it does and its
/// arguments' JSON Schema.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiFunction {
  /// The function [name].
  const OpenAiFunction({
    required this.name,
    required this.description,
    required this.parameters,
    this.strict,
  });

  /// The tool's name.
  final String name;

  /// What it does.
  final String description;

  /// The JSON Schema of the arguments.
  final Map<String, Object?> parameters;

  /// Whether the arguments must follow [parameters] exactly (OpenAI's
  /// strict mode, which takes only closed schemas).
  final bool? strict;
}

/// The format of the answer: `text`, `json_object`, or `json_schema`
/// with a [jsonSchema].
///
/// Spring AI (Java): `ResponseFormat`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiResponseFormat {
  /// The format of [type].
  const OpenAiResponseFormat({required this.type, this.jsonSchema});

  /// Plain text.
  const OpenAiResponseFormat.text() : type = 'text', jsonSchema = null;

  /// Any JSON object (JSON mode, without a schema).
  const OpenAiResponseFormat.jsonObject()
    : type = 'json_object',
      jsonSchema = null;

  /// The JSON of [schema] (structured outputs).
  const OpenAiResponseFormat.jsonSchema(OpenAiJsonSchema schema)
    : type = 'json_schema',
      jsonSchema = schema;

  /// `text`, `json_object` or `json_schema`.
  final String type;

  /// The schema of a `json_schema` format.
  final OpenAiJsonSchema? jsonSchema;
}

/// A named JSON Schema of the answer.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiJsonSchema {
  /// The schema [name] (letters, digits, `_` and `-`, at most 64).
  const OpenAiJsonSchema({
    required this.name,
    required this.schema,
    this.strict,
    this.description,
  });

  /// The schema's name.
  final String name;

  /// The JSON Schema.
  final Map<String, Object?> schema;

  /// Whether the answer must follow [schema] exactly (OpenAI's strict
  /// mode, which takes only closed schemas).
  final bool? strict;

  /// What the format is for.
  final String? description;
}

/// What a streamed answer adds (`stream_options`): its usage at the end,
/// the padding of its chunks, and properties of a compatible server's
/// own.
///
/// Spring AI (Java): `OpenAiChatOptions.StreamOptions`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiStreamOptions {
  /// The options; [includeUsage] adds a last chunk with the usage.
  const OpenAiStreamOptions({
    this.includeUsage,
    this.includeObfuscation,
    this.additionalProperties = const {},
  });

  /// Whether a last chunk carries the usage. The model sends `true` when
  /// not set.
  final bool? includeUsage;

  /// Whether each chunk is padded with random characters (OpenAI's
  /// default), which hides the length of its text from whoever watches
  /// the traffic; `false` saves the bytes. Not sent when not set.
  final bool? includeObfuscation;

  /// Other properties, written into the options as they are.
  @JsonAnyGetter()
  final Map<String, Object?> additionalProperties;
}

/// The voice and the format of an audio model's spoken answer (`audio`).
///
/// Spring AI (Java): `OpenAiChatOptions.AudioParameters`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiAudioParameters {
  /// The answer in [voice], written as [format].
  const OpenAiAudioParameters({this.voice, this.format});

  /// The voice: `alloy`, `ash`, `ballad`, `coral`, `echo`, `fable`,
  /// `nova`, `onyx`, `sage`, `shimmer`, `verse`, `marin`, `cedar` (the
  /// voices a model has vary).
  final String? voice;

  /// How the audio is written.
  final OpenAiAudioFormat? format;
}

/// How an audio answer is written.
///
/// Spring AI (Java): `OpenAiChatOptions.AudioParameters.AudioResponseFormat`.
enum OpenAiAudioFormat {
  /// MP3.
  mp3,

  /// FLAC.
  flac,

  /// Opus.
  opus,

  /// Raw 16-bit PCM, 24 kHz mono.
  pcm16,

  /// WAV.
  wav,

  /// AAC.
  aac,
}

/// An answer of the Chat Completions API.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiChatCompletion {
  /// An answer [id] with its [choices].
  const OpenAiChatCompletion({
    this.id,
    this.model,
    this.choices,
    this.usage,
    this.serviceTier,
    this.error,
  });

  /// The answer's id (`chatcmpl-...`).
  final String? id;

  /// The model that answered.
  final String? model;

  /// The answers, one unless `n` asked for more; `null` when the answer
  /// has no `choices`, which the chat model refuses.
  final List<OpenAiChoice>? choices;

  /// The tokens used.
  final OpenAiUsage? usage;

  /// The tier that processed the request.
  final String? serviceTier;

  /// The failure a successful answer carries in place of choices, which
  /// the chat model throws as a stream's.
  final OpenAiError? error;
}

/// One answer of a completion.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiChoice {
  /// The [message] of the answer, stopped by [finishReason].
  const OpenAiChoice({
    required this.message,
    this.index,
    this.finishReason,
    this.logprobs,
  });

  /// The position of the answer.
  final int? index;

  /// The model's message.
  final OpenAiMessage message;

  /// Why the answer ended: `stop`, `length`, `tool_calls`,
  /// `content_filter`, ...
  final String? finishReason;

  /// The log probabilities of the answer's tokens (with `logprobs`), as
  /// they came.
  final Object? logprobs;
}

/// The tokens of a call. The prompt tokens include the cached ones.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiUsage {
  /// The usage of [promptTokens] and [completionTokens].
  const OpenAiUsage({
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
    this.promptTokensDetails,
    this.completionTokensDetails,
    this.promptCacheHitTokens,
    this.promptCacheMissTokens,
  });

  /// The prompt tokens, cached ones included.
  final int? promptTokens;

  /// The answer's tokens, reasoning included.
  final int? completionTokens;

  /// All tokens.
  final int? totalTokens;

  /// The prompt tokens read from and written to the cache.
  final OpenAiPromptTokensDetails? promptTokensDetails;

  /// The reasoning tokens of the answer.
  final OpenAiCompletionTokensDetails? completionTokensDetails;

  /// DeepSeek's: the prompt tokens read from its cache.
  final int? promptCacheHitTokens;

  /// DeepSeek's: the prompt tokens not in its cache.
  final int? promptCacheMissTokens;
}

/// The cached prompt tokens.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiPromptTokensDetails {
  /// The details of [cachedTokens] read and [cacheWriteTokens] written.
  const OpenAiPromptTokensDetails({this.cachedTokens, this.cacheWriteTokens});

  /// The prompt tokens read from the cache.
  final int? cachedTokens;

  /// The prompt tokens written to the cache.
  final int? cacheWriteTokens;
}

/// The reasoning tokens of an answer.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiCompletionTokensDetails {
  /// The details of [reasoningTokens].
  const OpenAiCompletionTokensDetails({this.reasoningTokens});

  /// The tokens the model reasoned with.
  final int? reasoningTokens;
}

/// One chunk of a streamed answer (`chat.completion.chunk`): the deltas of
/// its [choices], and at the end (with `include_usage`) a chunk of no
/// choices with the [usage]. A server that fails in the middle of a stream
/// sends a chunk with an [error].
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiChatCompletionChunk {
  /// A chunk of [choices].
  const OpenAiChatCompletionChunk({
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
  final List<OpenAiChunkChoice> choices;

  /// The tokens used, in the last chunk.
  final OpenAiUsage? usage;

  /// The failure that ends the stream.
  final OpenAiError? error;
}

/// The delta of one answer in a chunk.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiChunkChoice {
  /// The [delta] of the answer [index].
  const OpenAiChunkChoice({this.index, this.delta, this.finishReason});

  /// The position of the answer.
  final int? index;

  /// What is new.
  final OpenAiDelta? delta;

  /// Why the answer ended, in its last chunk.
  final String? finishReason;
}

/// What a chunk adds to an answer: text, a refusal, reasoning (of a
/// compatible server), pieces of tool calls.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiDelta {
  /// A delta of [content].
  const OpenAiDelta({
    this.role,
    this.content,
    this.refusal,
    this.reasoningContent,
    this.reasoning,
    this.toolCalls,
  });

  /// `assistant`, in the first chunk.
  final String? role;

  /// A piece of the text.
  final String? content;

  /// A piece of a refusal.
  final String? refusal;

  /// A piece of the reasoning (DeepSeek).
  final String? reasoningContent;

  /// A piece of the reasoning (Groq).
  final String? reasoning;

  /// Pieces of tool calls, each with its index.
  final List<OpenAiToolCall>? toolCalls;
}

/// An error of the API, in an error body, a successful answer or a
/// streamed chunk or event.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiError {
  /// The error saying [message].
  const OpenAiError({this.message, this.type, this.code, this.param});

  /// What went wrong.
  final String? message;

  /// Such as `invalid_request_error` or `server_error`.
  final String? type;

  /// Such as `rate_limit_exceeded` (a number on some compatible servers).
  final Object? code;

  /// The parameter at fault.
  final String? param;
}
