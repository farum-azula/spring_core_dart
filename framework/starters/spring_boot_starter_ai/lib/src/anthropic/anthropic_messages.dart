import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_web_search.dart';

/// A request of the Messages API (`POST /v1/messages`).
///
/// No `temperature`, `top_p` or `top_k`: the API version
/// `2026-10-21` refuses them.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class AnthropicRequest {
  /// A request for [model] with [messages], answered in at most
  /// [maxTokens] tokens.
  const AnthropicRequest({
    required this.model,
    required this.maxTokens,
    required this.messages,
    this.system,
    this.tools,
    this.toolChoice,
    this.thinking,
    this.outputConfig,
    this.stopSequences,
    this.metadata,
    this.serviceTier,
    this.inferenceGeo,
    this.container,
    this.stream,
  });

  /// The model, such as `claude-sonnet-5-5`.
  final String model;

  /// The most tokens of the answer.
  final int maxTokens;

  /// The turns of the conversation, alternating, the last one the user's.
  final List<AnthropicTurn> messages;

  /// The system prompt, as text blocks.
  final List<AnthropicContentBlock>? system;

  /// The tools the model may call: the application's, and Anthropic's
  /// own (the web search, the code execution).
  final List<AnthropicTool>? tools;

  /// Which tool the model calls, sent only with [tools].
  final AnthropicToolChoice? toolChoice;

  /// Extended thinking.
  final AnthropicThinking? thinking;

  /// The effort and the JSON format of the answer.
  final AnthropicOutputConfig? outputConfig;

  /// Texts that end the answer.
  final List<String>? stopSequences;

  /// About the request: the end user's id.
  final AnthropicMetadata? metadata;

  /// `auto` or `standard_only`.
  final String? serviceTier;

  /// Where the model runs: `us` or `eu`.
  final String? inferenceGeo;

  /// The container the code execution runs in: `{skills: [...]}`, the
  /// Agent Skills it loads.
  final Map<String, Object?>? container;

  /// Whether the answer comes as server-sent events.
  final bool? stream;
}

/// One turn of a conversation: its [role] and its [content] blocks.
@Introspected()
class AnthropicTurn {
  /// A turn of [role] (`user` or `assistant`) with [content].
  const AnthropicTurn({required this.role, required this.content});

  /// `user` or `assistant`.
  final String role;

  /// The blocks of the turn.
  final List<AnthropicContentBlock> content;
}

/// A block of content, in a request or an answer: `text`, `image`,
/// `document`, `tool_use`, `tool_result`, `thinking`, `redacted_thinking`,
/// or a kind this version does not know, whose properties are kept in
/// [extra] so that it goes back as it came.
///
/// Spring AI (Java): `AnthropicApi.ContentBlock` (1.x; 2.x uses Anthropic's
/// Java SDK).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class AnthropicContentBlock {
  /// A block of [type].
  const AnthropicContentBlock({
    required this.type,
    this.text,
    this.source,
    this.id,
    this.name,
    this.input,
    this.toolUseId,
    this.content,
    this.isError,
    this.thinking,
    this.signature,
    this.data,
    this.title,
    this.context,
    this.citations,
    this.cacheControl,
    this.extra = const {},
  });

  /// The kind of block.
  final String type;

  /// A `text` block's text.
  final String? text;

  /// An `image` or `document` block's file.
  final AnthropicSource? source;

  /// A `document` block's title.
  final String? title;

  /// A `document` block's context: about the document, not cited.
  final String? context;

  /// A `document` block's `{enabled: ...}` in a request; a `text` block's
  /// citations (a list of their JSON) in an answer.
  final Object? citations;

  /// The prompt cache breakpoint at this block: everything up to it is
  /// cached.
  final AnthropicCacheControl? cacheControl;

  /// A `tool_use` block's call id.
  final String? id;

  /// A `tool_use` block's tool name.
  final String? name;

  /// A `tool_use` block's arguments.
  final Map<String, Object?>? input;

  /// A `tool_result` block's call id.
  final String? toolUseId;

  /// A `tool_result` block's result: text, or blocks (and the content of
  /// a block of another kind, as it came).
  final Object? content;

  /// Whether a `tool_result` is an error.
  final bool? isError;

  /// A `thinking` block's text.
  final String? thinking;

  /// A `thinking` block's signature, sent back unchanged.
  final String? signature;

  /// A `redacted_thinking` block's data, sent back unchanged.
  final String? data;

  /// The other properties of the block (all of a block of an unknown
  /// kind), written back as they came.
  @JsonAnyGetter()
  @JsonAnySetter()
  final Map<String, Object?> extra;
}

/// The file of an `image` or `document` block: `base64` data, a `url`,
/// plain `text`, or a document's `content` blocks.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class AnthropicSource {
  /// A source of [type] (`base64`, `url`, `text`, `content`).
  const AnthropicSource({
    required this.type,
    this.mediaType,
    this.data,
    this.url,
    this.content,
    this.extra = const {},
  });

  /// `base64`, `url`, `text` or `content`.
  final String type;

  /// The media type of `base64` data or `text`.
  final String? mediaType;

  /// The base64 data, or the plain text of a `text` source.
  final String? data;

  /// The address of a `url` source.
  final String? url;

  /// The text blocks of a `content` source (a document of custom content,
  /// cited block by block).
  final List<AnthropicContentBlock>? content;

  /// The other properties of the source, written back as they came.
  @JsonAnyGetter()
  @JsonAnySetter()
  final Map<String, Object?> extra;
}

/// A tool the model may call: one of the application's (a [name], a
/// [description] and an [inputSchema]), or one Anthropic runs itself, of
/// a versioned [type] (the web search, the code execution).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class AnthropicTool {
  /// The tool [name], what it does, and its arguments' JSON Schema.
  const AnthropicTool({
    required this.name,
    this.description,
    this.inputSchema,
    this.type,
    this.cacheControl,
    this.allowedCallers,
    this.allowedDomains,
    this.blockedDomains,
    this.maxUses,
    this.userLocation,
  });

  /// Anthropic's web search of [tool]'s settings (`web_search_20260318`).
  ///
  /// Spring AI (Java): `AnthropicChatModel.toSdkWebSearchTool` (which
  /// sends `web_search_20260209` without `allowed_callers`).
  AnthropicTool.webSearch(AnthropicWebSearchTool tool)
    : this(
        type: webSearchType,
        name: 'web_search',
        allowedCallers: tool.allowedCallers,
        allowedDomains: tool.allowedDomains,
        blockedDomains: tool.blockedDomains,
        maxUses: tool.maxUses,
        userLocation: tool.userLocation,
      );

  /// Anthropic's code execution (`code_execution_20260120`), which the
  /// Agent Skills run in.
  ///
  /// Spring AI (Java): `CodeExecutionTool20260120` (Anthropic's Java SDK).
  const AnthropicTool.codeExecution()
    : this(type: codeExecutionType, name: 'code_execution');

  /// The type of the web search tool: its latest version (dynamic
  /// filtering, `response_inclusion`).
  static const webSearchType = 'web_search_20260318';

  /// The type of the code execution tool.
  static const codeExecutionType = 'code_execution_20260120';

  /// The tool's name.
  final String name;

  /// What it does.
  final String? description;

  /// The JSON Schema of the arguments.
  final Map<String, Object?>? inputSchema;

  /// The versioned type of a tool Anthropic runs; none for the
  /// application's.
  final String? type;

  /// The prompt cache breakpoint at this tool: the tools up to it are
  /// cached.
  final AnthropicCacheControl? cacheControl;

  /// Who may call the web search: `direct`, a code execution version, or
  /// both.
  final List<String>? allowedCallers;

  /// The only domains the web search searches.
  final List<String>? allowedDomains;

  /// The domains the web search never searches.
  final List<String>? blockedDomains;

  /// The most searches in one request.
  final int? maxUses;

  /// Where the web search's results are localized for.
  final AnthropicWebSearchUserLocation? userLocation;
}

/// A prompt cache breakpoint: the content up to the block it is on is
/// cached for [ttl].
///
/// Spring AI (Java): `CacheControlEphemeral` (Anthropic's Java SDK).
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class AnthropicCacheControl {
  /// An `ephemeral` breakpoint kept [ttl] (`5m`, `1h`).
  const AnthropicCacheControl({this.ttl, this.type = 'ephemeral'});

  /// `ephemeral`.
  final String type;

  /// How long the cache is kept: `5m` or `1h`.
  final String? ttl;
}

/// Which tool the model calls: `auto` (it decides), `any` (one of
/// them), `tool` (the one of [name]) or `none`; `auto`, `any` and `tool`
/// can ask for one call at most ([disableParallelToolUse]).
///
/// Spring AI (Java): `ToolChoice` (Anthropic's Java SDK).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class AnthropicToolChoice {
  /// The choice of [type].
  const AnthropicToolChoice({
    required this.type,
    this.name,
    this.disableParallelToolUse,
  });

  /// The model decides whether to call a tool.
  ///
  /// Spring AI (Java): `ToolChoiceAuto` (Anthropic's Java SDK).
  const factory AnthropicToolChoice.auto({bool? disableParallelToolUse}) =
      AnthropicToolChoice._auto;

  /// The model calls one of the tools.
  ///
  /// Spring AI (Java): `ToolChoiceAny` (Anthropic's Java SDK).
  const factory AnthropicToolChoice.any({bool? disableParallelToolUse}) =
      AnthropicToolChoice._any;

  /// The model calls the tool of [name].
  ///
  /// Spring AI (Java): `ToolChoiceTool` (Anthropic's Java SDK).
  const factory AnthropicToolChoice.tool(
    String name, {
    bool? disableParallelToolUse,
  }) = AnthropicToolChoice._tool;

  /// The model calls no tool.
  ///
  /// Spring AI (Java): `ToolChoiceNone` (Anthropic's Java SDK).
  const factory AnthropicToolChoice.none() = AnthropicToolChoice._none;

  // Factories above, so that the properties bind the one constructor.
  const AnthropicToolChoice._auto({this.disableParallelToolUse})
    : type = 'auto',
      name = null;

  const AnthropicToolChoice._any({this.disableParallelToolUse})
    : type = 'any',
      name = null;

  const AnthropicToolChoice._tool(
    String this.name, {
    this.disableParallelToolUse,
  }) : type = 'tool';

  const AnthropicToolChoice._none()
    : type = 'none',
      name = null,
      disableParallelToolUse = null;

  /// `auto`, `any`, `tool` or `none`.
  final String type;

  /// The tool a `tool` choice calls.
  final String? name;

  /// Whether the model calls one tool at most (`auto`, `any`, `tool`).
  final bool? disableParallelToolUse;

  /// This choice with one tool call at most; `none` as it is.
  ///
  /// Spring AI (Java): `AnthropicChatModel.applyDisableParallelToolUse`.
  AnthropicToolChoice withParallelToolUseDisabled() => type == 'none'
      ? this
      : AnthropicToolChoice(
          type: type,
          name: name,
          disableParallelToolUse: true,
        );
}

/// About a request: the id of the end user it is made for, which helps
/// Anthropic find abuse (a hash or an opaque id, never a name or an
/// address).
///
/// Spring AI (Java): `Metadata` (Anthropic's Java SDK).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class AnthropicMetadata {
  /// The metadata of [userId].
  const AnthropicMetadata({this.userId});

  /// The end user's opaque id.
  final String? userId;
}

/// Extended thinking: `adaptive`, `enabled` with a budget, or `disabled`.
///
/// Spring AI (Java): `ThinkingConfigParam` (Anthropic's Java SDK).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class AnthropicThinking {
  /// Thinking of [type].
  const AnthropicThinking({
    required this.type,
    this.budgetTokens,
    this.display,
  });

  /// The model decides how much to think.
  ///
  /// Spring AI (Java): `AnthropicChatOptions.Builder.thinkingAdaptive`.
  const factory AnthropicThinking.adaptive({String? display}) =
      AnthropicThinking._adaptive;

  /// Thinking within [budgetTokens] (at least 1024, below `max_tokens`).
  ///
  /// Spring AI (Java): `AnthropicChatOptions.Builder.thinkingEnabled`.
  const factory AnthropicThinking.enabled(int budgetTokens, {String? display}) =
      AnthropicThinking._enabled;

  /// No thinking.
  ///
  /// Spring AI (Java): `AnthropicChatOptions.Builder.thinkingDisabled`.
  const factory AnthropicThinking.disabled() = AnthropicThinking._disabled;

  // Factories above, so that the properties bind the one constructor.
  const AnthropicThinking._adaptive({this.display})
    : type = 'adaptive',
      budgetTokens = null;

  const AnthropicThinking._enabled(int this.budgetTokens, {this.display})
    : type = 'enabled';

  const AnthropicThinking._disabled()
    : type = 'disabled',
      budgetTokens = null,
      display = null;

  /// `adaptive`, `enabled` or `disabled`.
  final String type;

  /// The budget of `enabled` thinking, in tokens (at least 1024, below
  /// `max-tokens`).
  final int? budgetTokens;

  /// How the thinking is shown: `summarized` or `omitted`. Default: none
  /// (not sent).
  final String? display;
}

/// The effort and the JSON format of the answer (`output_config`).
///
/// Spring AI (Java): `OutputConfig` (Anthropic's Java SDK).
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class AnthropicOutputConfig {
  /// The config of [effort] and [format].
  const AnthropicOutputConfig({this.effort, this.format});

  /// `low`, `medium`, `high`, `xhigh` or `max`.
  final String? effort;

  /// The JSON format of the answer.
  final AnthropicOutputFormat? format;
}

/// An answer in the JSON of a schema (structured outputs).
@Introspected()
class AnthropicOutputFormat {
  /// The format of [schema].
  const AnthropicOutputFormat({
    required this.schema,
    this.type = 'json_schema',
  });

  /// The kind of format: `json_schema`, the only one. Default:
  /// `json_schema`.
  final String type;

  /// The JSON Schema of the answer. From the properties
  /// (`output-config.format.schema`) or the options' `outputSchema`, it
  /// is sent without its `$schema` and with every object closed
  /// (`AnthropicChatOptions.outputConfig`).
  final Map<String, Object?> schema;
}

/// An answer of the Messages API.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class AnthropicMessage {
  /// An answer [id] with its [content] blocks, stopped by [stopReason].
  const AnthropicMessage({
    this.id,
    this.model,
    this.content,
    this.stopReason,
    this.usage,
    this.error,
  });

  /// The answer's id (`msg_...`).
  final String? id;

  /// The model that answered.
  final String? model;

  /// The blocks of the answer; `null` when it has no `content`, which the
  /// chat model refuses.
  final List<AnthropicContentBlock>? content;

  /// Why the answer ended: `end_turn`, `max_tokens`, `tool_use`, ...
  final String? stopReason;

  /// The tokens used.
  final AnthropicUsage? usage;

  /// The failure a successful answer carries in place of content, which
  /// the chat model throws as a stream's `error` event.
  final AnthropicError? error;
}

/// The tokens of a call. The input tokens are those after the last cache
/// breakpoint; the cached ones are counted apart.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class AnthropicUsage {
  /// The usage of [inputTokens] and [outputTokens].
  const AnthropicUsage({
    this.inputTokens,
    this.outputTokens,
    this.cacheCreationInputTokens,
    this.cacheReadInputTokens,
  });

  /// The input tokens not read from or written to the cache.
  final int? inputTokens;

  /// The output tokens.
  final int? outputTokens;

  /// The input tokens written to the cache.
  final int? cacheCreationInputTokens;

  /// The input tokens read from the cache.
  final int? cacheReadInputTokens;
}

/// One server-sent event of a streamed answer: `message_start`,
/// `content_block_start`, `content_block_delta`, `content_block_stop`,
/// `message_delta`, `message_stop`, `ping`, `error`, or a kind this
/// version does not know (ignored).
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class AnthropicStreamEvent {
  /// An event of [type].
  const AnthropicStreamEvent({
    required this.type,
    this.index,
    this.message,
    this.contentBlock,
    this.delta,
    this.usage,
    this.error,
  });

  /// The kind of event.
  final String type;

  /// The block a `content_block_*` event is about.
  final int? index;

  /// `message_start`'s message (no content yet, the input usage).
  final AnthropicMessage? message;

  /// `content_block_start`'s block.
  final AnthropicContentBlock? contentBlock;

  /// A `content_block_delta`'s or `message_delta`'s change.
  final AnthropicDelta? delta;

  /// `message_delta`'s usage, a running total.
  final AnthropicUsage? usage;

  /// An `error` event's error.
  final AnthropicError? error;
}

/// The change of a delta event: `text_delta`, `input_json_delta`,
/// `thinking_delta`, `signature_delta`, `citations_delta`, or
/// `message_delta`'s end.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class AnthropicDelta {
  /// A delta of [type].
  const AnthropicDelta({
    this.type,
    this.text,
    this.partialJson,
    this.thinking,
    this.signature,
    this.citation,
    this.stopReason,
  });

  /// The kind of delta; `null` in `message_delta`.
  final String? type;

  /// A `text_delta`'s text.
  final String? text;

  /// An `input_json_delta`'s piece of the arguments.
  final String? partialJson;

  /// A `thinking_delta`'s text.
  final String? thinking;

  /// A `signature_delta`'s signature.
  final String? signature;

  /// A `citations_delta`'s citation, as its JSON.
  final Map<String, Object?>? citation;

  /// `message_delta`'s reason to end.
  final String? stopReason;
}

/// An error of the API, in an `error` event, an error body or a
/// successful answer.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class AnthropicError {
  /// The error of [type] saying [message].
  const AnthropicError({this.type, this.message});

  /// Such as `overloaded_error`.
  final String? type;

  /// What went wrong.
  final String? message;
}
