import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_responses_options.dart';

/// The `spring.ai.openai.responses.*` properties: the chat model on the
/// Responses API (`spring.ai.openai.chat.api: responses`), its connection
/// (each setting not set is `spring.ai.openai.*`'s) and its default
/// options.
///
/// ```yaml
/// spring:
///   ai:
///     openai:
///       api-key: ${OPENAI_API_KEY}
///       chat:
///         api: responses
///       responses:
///         model: gpt-6.1-terra
///         reasoning-effort: low
///         hosted-tools:
///           web-search:
///             enabled: true
/// ```
///
/// Spring AI (Java): `OpenAiResponsesChatProperties`.
@ConfigurationProperties('spring.ai.openai.responses')
class OpenAiResponsesProperties {
  /// The model's own address, instead of `spring.ai.openai.base-url`.
  /// Default: none.
  String? baseUrl;

  /// The model's own key, instead of `spring.ai.openai.api-key` (blank:
  /// none sent). Default: none.
  String? apiKey;

  /// The model's own organization. Default: none.
  String? organizationId;

  /// The model's own project. Default: none.
  String? projectId;

  /// The model's own timeout. Default: none (`spring.ai.openai.timeout`).
  Duration? timeout;

  /// The model's own headers, instead of
  /// `spring.ai.openai.custom-headers`. Default: none.
  Map<String, String> customHeaders = {};

  /// Whether the model's API is Microsoft Foundry's, as
  /// `spring.ai.openai.microsoft-foundry` (either one `true` is enough).
  /// Default: `false`.
  bool microsoftFoundry = false;

  /// Whether the model's API is GitHub Models', as
  /// `spring.ai.openai.git-hub-models`: GitHub Models has no Responses
  /// API, so the model fails to start. Default: `false`.
  bool gitHubModels = false;

  /// The model's own Microsoft Foundry deployment, sent as its model,
  /// instead of `spring.ai.openai.microsoft-deployment-name`. Default:
  /// none.
  String? microsoftDeploymentName;

  /// The model's own Microsoft Foundry API version, instead of
  /// `spring.ai.openai.microsoft-foundry-service-version`. Default: none.
  String? microsoftFoundryServiceVersion;

  /// The model, such as `gpt-6.1-terra`. Required: no default model.
  String? model;

  /// The most tokens of an answer, reasoning included
  /// (`max_output_tokens`). Default: none (the model's).
  int? maxOutputTokens;

  /// How random the answer is, 0 to 2. Default: none (the model's).
  double? temperature;

  /// Nucleus sampling, 0 to 1. Default: none (the model's).
  double? topP;

  /// How hard a reasoning model thinks: `none`, `minimal`, `low`,
  /// `medium`, `high`, `xhigh` or `max`. Default: none (the model's).
  String? reasoningEffort;

  /// The summary of the reasoning: `auto`, `concise` or `detailed`.
  /// Default: none (no summary).
  String? reasoningSummary;

  /// How long the answer is: `low`, `medium` or `high`. Default: none.
  String? verbosity;

  /// The format of the answer (`type: json_object`, or `json_schema` with
  /// its `json-schema`), unless a prompt asks for its own. Default: none
  /// (text).
  OpenAiResponseFormat? responseFormat;

  /// Whether the function tools' arguments must follow their schemas
  /// exactly. Default: none (`false` sent).
  bool? strict;

  /// Which tool the model calls: `auto`, `none`, `required`, or the JSON
  /// of a function (`{"type": "function", "name": "find_book"}`) or of a
  /// hosted tool (`{"type": "web_search"}`). Default: none (`auto`).
  String? toolChoice;

  /// Whether the model may call several tools at once. Default: none
  /// (OpenAI's: yes).
  bool? parallelToolCalls;

  /// The most calls of the hosted tools in one answer. Default: none.
  int? maxToolCalls;

  /// More items of the answer to include; `reasoning.encrypted_content` is
  /// always asked for. Default: none.
  List<String>? include;

  /// `auto` or `disabled`. Default: none (`disabled`).
  String? truncation;

  /// The processing tier. Default: none (`auto`).
  String? serviceTier;

  /// The key that groups requests of one prompt prefix for the cache.
  /// Default: none.
  String? promptCacheKey;

  /// A stable, hashed id of the end user. Default: none.
  String? safetyIdentifier;

  /// Up to 16 key-value pairs sent with each request (`metadata`).
  /// Default: none.
  Map<String, String>? metadata;

  /// Properties written into each request body as they are. Default:
  /// none.
  Map<String, Object?> extraBody = {};

  /// The tools OpenAI runs itself.
  OpenAiHostedToolsProperties hostedTools = OpenAiHostedToolsProperties();

  /// The chat model's default options of these properties, of
  /// [defaultModel] (`spring.ai.openai.model`) when they name no model,
  /// of [deploymentName] (Microsoft Foundry's) over both.
  OpenAiResponsesChatOptions toOptions([
    String? defaultModel,
    String? deploymentName,
  ]) => OpenAiResponsesChatOptions(
    model: deploymentName ?? model ?? defaultModel,
    maxOutputTokens: maxOutputTokens,
    temperature: temperature,
    topP: topP,
    reasoningEffort: reasoningEffort,
    reasoningSummary: reasoningSummary,
    verbosity: verbosity,
    responseFormat: responseFormat,
    strict: strict,
    toolChoice: toolChoice,
    parallelToolCalls: parallelToolCalls,
    maxToolCalls: maxToolCalls,
    hostedTools: hostedTools.toHostedTools(),
    include: include,
    truncation: truncation,
    serviceTier: serviceTier,
    promptCacheKey: promptCacheKey,
    safetyIdentifier: safetyIdentifier,
    metadata: metadata,
    extraBody: extraBody,
  );
}

/// The `spring.ai.openai.responses.hosted-tools.*` properties: each tool
/// offered when enabled (the file search when it names vector stores).
///
/// Spring AI (Java): `OpenAiResponsesChatProperties.HostedTools`.
class OpenAiHostedToolsProperties {
  /// The web search.
  OpenAiWebSearchProperties webSearch = OpenAiWebSearchProperties();

  /// The file search.
  OpenAiFileSearchProperties fileSearch = OpenAiFileSearchProperties();

  /// The code interpreter.
  OpenAiCodeInterpreterProperties codeInterpreter =
      OpenAiCodeInterpreterProperties();

  /// The image generation.
  OpenAiImageGenerationProperties imageGeneration =
      OpenAiImageGenerationProperties();

  /// The tools enabled, or `null` for none.
  List<HostedTool>? toHostedTools() {
    final tools = <HostedTool>[
      if (webSearch.enabled)
        WebSearchTool(
          searchContextSize: webSearch.searchContextSize,
          allowedDomains: webSearch.allowedDomains,
        ),
      if (fileSearch.vectorStoreIds case final ids? when ids.isNotEmpty)
        FileSearchTool(ids, maxNumResults: fileSearch.maxNumResults),
      if (codeInterpreter.enabled)
        CodeInterpreterTool(containerId: codeInterpreter.containerId),
      if (imageGeneration.enabled)
        ImageGenerationTool(
          model: imageGeneration.model,
          size: imageGeneration.size,
        ),
    ];
    return tools.isEmpty ? null : tools;
  }
}

/// The `spring.ai.openai.responses.hosted-tools.web-search.*` properties.
class OpenAiWebSearchProperties {
  /// Whether the model may search the web. Default: `false`.
  bool enabled = false;

  /// How much of the pages it reads: `low`, `medium` or `high`. Default:
  /// none (`medium`).
  String? searchContextSize;

  /// The only domains searched. Default: none (any).
  List<String>? allowedDomains;
}

/// The `spring.ai.openai.responses.hosted-tools.file-search.*`
/// properties.
class OpenAiFileSearchProperties {
  /// The vector stores searched; the tool is offered when there is one.
  /// Default: none.
  List<String>? vectorStoreIds;

  /// The most results. Default: none.
  int? maxNumResults;
}

/// The `spring.ai.openai.responses.hosted-tools.code-interpreter.*`
/// properties.
class OpenAiCodeInterpreterProperties {
  /// Whether the model may run Python. Default: `false`.
  bool enabled = false;

  /// The container, or none for a new one. Default: none.
  String? containerId;
}

/// The `spring.ai.openai.responses.hosted-tools.image-generation.*`
/// properties.
class OpenAiImageGenerationProperties {
  /// Whether the model may make images. Default: `false`.
  bool enabled = false;

  /// The image model. Default: none.
  String? model;

  /// The size, such as `1024x1024`. Default: none.
  String? size;
}
