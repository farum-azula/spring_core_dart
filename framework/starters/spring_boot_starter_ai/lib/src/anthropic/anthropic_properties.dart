import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_cache_options.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_chat_options.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_messages.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_web_search.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';

/// The `spring.ai.anthropic.*` properties: where the Messages API is, the
/// key, the connection's timeout and headers, and the chat model's
/// settings.
///
/// ```yaml
/// spring:
///   ai:
///     anthropic:
///       api-key: ${ANTHROPIC_API_KEY}
///       timeout: 120s
///       chat:
///         model: claude-sonnet-5-5
///         thinking:
///           type: adaptive
///         output-config:
///           effort: medium
///         cache-options:
///           strategy: system-and-tools
/// ```
///
/// A failed call is tried again by `spring.ai.retry.*` (Spring AI's
/// `spring.ai.anthropic.max-retries` is the Anthropic SDK's own retry,
/// which this starter does not have).
///
/// Spring AI (Java): `AnthropicConnectionProperties` and
/// `AnthropicChatProperties` (`spring.ai.anthropic.chat.*`, without the
/// `.options` segment of 1.x).
@ConfigurationProperties('spring.ai.anthropic')
class AnthropicProperties {
  /// Where the Messages API is. Default: the environment variable
  /// `ANTHROPIC_BASE_URL`, else `https://api.anthropic.com`.
  String baseUrl = 'https://api.anthropic.com';

  /// The API key, sent as `x-api-key`. Default: none (the environment
  /// variable `ANTHROPIC_API_KEY` for `https://api.anthropic.com`).
  String? apiKey;

  /// How long a call waits for the server without a byte. Default: 60
  /// seconds.
  Duration timeout = const Duration(seconds: 60);

  /// Headers sent with every call. Default: none.
  Map<String, String> customHeaders = {};

  /// The chat model's settings.
  AnthropicChatProperties chat = AnthropicChatProperties();
}

/// The `spring.ai.anthropic.chat.*` properties: the chat model's default
/// options.
///
/// Spring AI (Java): `AnthropicChatProperties`.
class AnthropicChatProperties {
  /// The model, such as `claude-sonnet-5-5`. Required: no default model.
  String? model;

  /// The most tokens of an answer. Default: 4096, as in Spring AI 2.x.
  int maxTokens = 4096;

  /// About each request: the end user's id (`metadata.user-id`), an
  /// opaque id or a hash, never a name or an address. Default: none.
  AnthropicMetadata? metadata;

  /// Texts that end the answer. Default: none.
  List<String>? stopSequences;

  /// Not sent: the Messages API version `2026-10-21` refuses it; set, the
  /// model logs a warning once. Default: none.
  double? temperature;

  /// Not sent, as [temperature]. Default: none.
  double? topP;

  /// Not sent, as [temperature]. Default: none.
  int? topK;

  /// Which tool the model calls (`tool-choice.type`: `auto`, `any`,
  /// `tool` with its `tool-choice.name`, or `none`), sent only with tools.
  /// Default: none (Anthropic's `auto`).
  AnthropicToolChoice? toolChoice;

  /// Extended thinking (`thinking.type`: `adaptive`, `enabled` with its
  /// `thinking.budget-tokens`, or `disabled`; `thinking.display`:
  /// `summarized` or `omitted`). Default: none (the model's).
  AnthropicThinking? thinking;

  /// Whether the model calls one tool at most, sent only with tools.
  /// Default: none (Anthropic's: several at once).
  bool? disableParallelToolUse;

  /// The effort (`output-config.effort`: `low`, `medium`, `high`, `xhigh`
  /// or `max`) and the JSON schema of the answer
  /// (`output-config.format.schema`). Default: none (the model's).
  AnthropicOutputConfig? outputConfig;

  /// Anthropic's web search (`web_search_20260318`), offered to the model
  /// when any of its settings is set: `allowed-callers` (`[direct]` for a
  /// model without programmatic tool calling, such as Claude Haiku 4.5,
  /// and for Zero Data Retention; unset, Anthropic's
  /// `[code_execution_20260120]`), `allowed-domains`, `blocked-domains`,
  /// `max-uses`, `user-location`. Default: none (no web search).
  AnthropicWebSearchTool? webSearchTool;

  /// The capacity a request is routed to: `auto` (priority when there is
  /// some) or `standard_only`. Default: none (Anthropic's `auto`).
  String? serviceTier;

  /// Where the model runs: `us` or `eu`. Default: none (anywhere).
  String? inferenceGeo;

  /// Prompt caching. Default: none (no breakpoints).
  AnthropicCacheProperties cacheOptions = AnthropicCacheProperties();

  /// HTTP headers of each request, such as an `anthropic-beta`. Default:
  /// none.
  Map<String, String> httpHeaders = {};

  /// The chat model's default options of these properties.
  ///
  /// Spring AI (Java): `AnthropicChatProperties.toOptions`.
  AnthropicChatOptions toOptions() => AnthropicChatOptions(
    model: model,
    maxTokens: maxTokens,
    metadata: metadata,
    stopSequences: stopSequences,
    temperature: temperature,
    topP: topP,
    topK: topK,
    toolChoice: toolChoice,
    thinking: thinking,
    disableParallelToolUse: disableParallelToolUse,
    effort: outputConfig?.effort,
    outputSchema: outputConfig?.format?.schema,
    webSearchTool: webSearchTool,
    serviceTier: serviceTier,
    inferenceGeo: inferenceGeo,
    cacheOptions: cacheOptions.toOptions(),
    httpHeaders: Map.unmodifiable(httpHeaders),
  );
}

/// The `spring.ai.anthropic.chat.cache-options.*` properties.
///
/// ```yaml
/// spring.ai.anthropic.chat.cache-options:
///   strategy: SYSTEM_AND_TOOLS
///   message-type-ttl:
///     system: ONE_HOUR
///   message-type-min-content-lengths:
///     user: 2048
/// ```
///
/// Spring AI (Java): `AnthropicCacheProperties`.
class AnthropicCacheProperties {
  /// Where the breakpoints go: `none`, `tools-only`, `system-only`,
  /// `system-and-tools` or `conversation-history`. Default: `none`.
  AnthropicCacheStrategy strategy = AnthropicCacheStrategy.none;

  /// How long each kind of message (`system`, `user`, `assistant`,
  /// `tool`) is kept: `five-minutes` or `one-hour`; the tools and the
  /// citation documents as long as `system`. Default: five minutes each.
  Map<MessageType, AnthropicCacheTtl> messageTypeTtl = {};

  /// The shortest content, in characters, of each kind of message that is
  /// cached. Default: 1 each.
  Map<MessageType, int> messageTypeMinContentLengths = {};

  /// Whether several system messages are blocks of their own, the
  /// breakpoint on the one before the last. Default: `false`.
  bool multiBlockSystemCaching = false;

  /// Whether the last tool result of a request is cached (with the
  /// `conversation-history` strategy). Default: `false`.
  bool cacheToolResults = false;

  /// The cache options of these properties.
  ///
  /// Spring AI (Java): `AnthropicCacheProperties.toOptions`.
  AnthropicCacheOptions toOptions() => AnthropicCacheOptions(
    strategy: strategy,
    messageTypeTtl: Map.unmodifiable(messageTypeTtl),
    messageTypeMinContentLengths: Map.unmodifiable(
      messageTypeMinContentLengths,
    ),
    multiBlockSystemCaching: multiBlockSystemCaching,
    cacheToolResults: cacheToolResults,
  );
}
