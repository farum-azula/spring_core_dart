import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The options of OpenAI's chat model on the Responses API
/// (`OpenAiResponsesChatModel`): the portable ones (but `topK`, the stop
/// sequences and the penalties, which the API has none of), the
/// reasoning, the format and verbosity of the answer, the tools hosted by
/// OpenAI ([hostedTools]), the tool choice, the items to [include], the
/// truncation, the service tier, the cache key, the end user's id, the
/// metadata, the headers and the body of a compatible server.
///
/// Every request is stateless (`store: false`, the whole conversation
/// sent) and asks for the reasoning's encrypted content
/// (`reasoning.encrypted_content`, added to [include]), so a reasoning
/// model's thinking goes back with the next turn.
///
/// ```dart
/// Future<String?> releaseNotes(ChatClient chat) => chat
///     .prompt('What changed in the latest Dart release?')
///     .options(
///       const OpenAiResponsesChatOptions(
///         reasoningEffort: 'low',
///         hostedTools: [WebSearchTool()],
///       ),
///     )
///     .call()
///     .content();
/// ```
///
/// Spring AI (Java): `OpenAiResponsesChatOptions` (its connection
/// settings are the properties' here).
class OpenAiResponsesChatOptions extends ChatOptions
    implements StructuredOutputChatOptions {
  /// Options with these values.
  const OpenAiResponsesChatOptions({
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
    this.maxOutputTokens,
    this.reasoningEffort,
    this.reasoningSummary,
    this.verbosity,
    this.responseFormat,
    this.outputSchema,
    this.strict,
    this.toolChoice,
    this.parallelToolCalls,
    this.maxToolCalls,
    this.hostedTools,
    this.include,
    this.truncation,
    this.serviceTier,
    this.promptCacheKey,
    this.safetyIdentifier,
    this.metadata,
    this.customHeaders = const {},
    this.extraBody = const {},
  });

  /// The most tokens of the answer, reasoning included
  /// (`max_output_tokens`); the portable `maxTokens` when not set.
  final int? maxOutputTokens;

  /// How hard a reasoning model thinks: `none`, `minimal`, `low`,
  /// `medium`, `high`, `xhigh` or `max` (the values a model takes vary).
  final String? reasoningEffort;

  /// The summary of the reasoning, shown as the answer's reasoning:
  /// `auto`, `concise` or `detailed`.
  final String? reasoningSummary;

  /// How long the answer is: `low`, `medium` or `high`.
  final String? verbosity;

  /// The format of the answer, such as
  /// `OpenAiResponseFormat.jsonObject()`. [outputSchema] wins over it.
  final OpenAiResponseFormat? responseFormat;

  /// The JSON Schema of the answer, sent as the `json_schema` format
  /// `custom_schema` of `text.format`, strict when the schema is closed
  /// (every object with `additionalProperties: false` and all of its
  /// properties required).
  @override
  final Map<String, Object?>? outputSchema;

  /// Whether the function tools' arguments must follow their schemas
  /// exactly (OpenAI's strict mode, which needs closed schemas: the
  /// schemas are sent as they are, not made strict). Default: `false`,
  /// sent as such on each function tool.
  final bool? strict;

  /// Which tool the model calls: `auto`, `none`, `required`, a function
  /// (`{"type": "function", "name": "find_book"}`, as JSON text or a
  /// map) or a hosted tool (`{"type": "web_search"}`).
  final Object? toolChoice;

  /// Whether the model may call several tools at once.
  final bool? parallelToolCalls;

  /// The most calls of the hosted tools in one answer.
  final int? maxToolCalls;

  /// The tools OpenAI runs itself: [WebSearchTool], [FileSearchTool],
  /// [CodeInterpreterTool], [RemoteMcpTool], [ImageGenerationTool],
  /// [RawHostedTool].
  final List<HostedTool>? hostedTools;

  /// More items of the answer to include, such as
  /// `web_search_call.action.sources`; `reasoning.encrypted_content` is
  /// always asked for.
  final List<String>? include;

  /// What happens to a conversation longer than the model's window:
  /// `auto` (its oldest items dropped) or `disabled` (an error).
  final String? truncation;

  /// `auto`, `default`, `flex`, `scale`, `priority` or `fast`.
  final String? serviceTier;

  /// The key that groups requests of one prompt prefix for the cache.
  final String? promptCacheKey;

  /// A stable, hashed id of the end user, for OpenAI's abuse checks.
  final String? safetyIdentifier;

  /// Up to 16 key-value pairs sent with the request (`metadata`).
  final Map<String, String>? metadata;

  /// Headers sent with each request, after the connection's
  /// `custom-headers` (a header of both: this value).
  final Map<String, String> customHeaders;

  /// Properties written into the request body as they are, for a
  /// compatible server's own parameters or one this version does not
  /// know.
  final Map<String, Object?> extraBody;

  /// The item always included: the reasoning's encrypted content.
  static const encryptedReasoning = 'reasoning.encrypted_content';

  /// The items included: [encryptedReasoning], then [include]'s.
  List<String> get includes => [
    encryptedReasoning,
    for (final item in include ?? const <String>[])
      if (item != encryptedReasoning) item,
  ];

  @override
  OpenAiResponsesChatOptions withOutputSchema(Map<String, Object?> schema) =>
      _copy(outputSchema: schema);

  /// These options with every value [over] sets, as
  /// `ChatOptions.mergedWith` does; [over]'s [include], [metadata],
  /// [customHeaders] and [extraBody] added to these.
  @override
  OpenAiResponsesChatOptions mergedWith(ChatOptions? over) {
    if (over == null) {
      return this;
    }
    final base = super.mergedWith(over);
    final own = over is OpenAiResponsesChatOptions ? over : null;
    return OpenAiResponsesChatOptions(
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
      maxOutputTokens:
          own?.maxOutputTokens ??
          (maxOutputTokens == null ? null : over.maxTokens) ??
          maxOutputTokens,
      reasoningEffort: own?.reasoningEffort ?? reasoningEffort,
      reasoningSummary: own?.reasoningSummary ?? reasoningSummary,
      verbosity: own?.verbosity ?? verbosity,
      responseFormat: own?.responseFormat ?? responseFormat,
      outputSchema: own?.outputSchema ?? outputSchema,
      strict: own?.strict ?? strict,
      toolChoice: own?.toolChoice ?? toolChoice,
      parallelToolCalls: own?.parallelToolCalls ?? parallelToolCalls,
      maxToolCalls: own?.maxToolCalls ?? maxToolCalls,
      hostedTools: own?.hostedTools ?? hostedTools,
      include: _union(include, own?.include),
      truncation: own?.truncation ?? truncation,
      serviceTier: own?.serviceTier ?? serviceTier,
      promptCacheKey: own?.promptCacheKey ?? promptCacheKey,
      safetyIdentifier: own?.safetyIdentifier ?? safetyIdentifier,
      metadata: own?.metadata == null
          ? metadata
          : {...?metadata, ...own!.metadata!},
      customHeaders: own == null || own.customHeaders.isEmpty
          ? customHeaders
          : {...customHeaders, ...own.customHeaders},
      extraBody: own == null || own.extraBody.isEmpty
          ? extraBody
          : {...extraBody, ...own.extraBody},
    );
  }

  static List<T>? _union<T>(List<T>? base, List<T>? over) =>
      over == null ? base : (base == null ? over : {...base, ...over}.toList());

  /// These options with other [toolCallbacks].
  @override
  OpenAiResponsesChatOptions withTools(List<ToolCallback> toolCallbacks) =>
      _copy(toolCallbacks: toolCallbacks);

  OpenAiResponsesChatOptions _copy({
    Map<String, Object?>? outputSchema,
    List<ToolCallback>? toolCallbacks,
  }) => OpenAiResponsesChatOptions(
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
    maxOutputTokens: maxOutputTokens,
    reasoningEffort: reasoningEffort,
    reasoningSummary: reasoningSummary,
    verbosity: verbosity,
    responseFormat: responseFormat,
    outputSchema: outputSchema ?? this.outputSchema,
    strict: strict,
    toolChoice: toolChoice,
    parallelToolCalls: parallelToolCalls,
    maxToolCalls: maxToolCalls,
    hostedTools: hostedTools,
    include: include,
    truncation: truncation,
    serviceTier: serviceTier,
    promptCacheKey: promptCacheKey,
    safetyIdentifier: safetyIdentifier,
    metadata: metadata,
    customHeaders: customHeaders,
    extraBody: extraBody,
  );
}

/// A tool OpenAI runs itself, sent with the function tools; its calls and
/// results come back as items of the answer (`UnknownPart`s), which go
/// back unchanged with the next turn.
///
/// Spring AI (Java): `HostedTool`.
sealed class HostedTool {
  const HostedTool();

  /// The tool as the request's JSON.
  Map<String, Object?> toJson();
}

/// Searches the web (`web_search`), in [searchContextSize] (`low`,
/// `medium`, `high`), only on [allowedDomains] when given.
///
/// Spring AI (Java): `HostedTool.WebSearch`.
final class WebSearchTool extends HostedTool {
  /// The tool.
  const WebSearchTool({this.searchContextSize, this.allowedDomains});

  /// How much of the pages the model reads.
  final String? searchContextSize;

  /// The only domains searched.
  final List<String>? allowedDomains;

  @override
  Map<String, Object?> toJson() => {
    'type': 'web_search',
    'search_context_size': ?searchContextSize,
    if (allowedDomains case final domains? when domains.isNotEmpty)
      'filters': {'allowed_domains': domains},
  };
}

/// Searches OpenAI's vector stores [vectorStoreIds] (`file_search`),
/// [maxNumResults] at most.
///
/// Spring AI (Java): `HostedTool.FileSearch`.
final class FileSearchTool extends HostedTool {
  /// The tool; [vectorStoreIds] must not be empty.
  FileSearchTool(this.vectorStoreIds, {this.maxNumResults}) {
    if (vectorStoreIds.isEmpty) {
      throw ArgumentError.value(
        vectorStoreIds,
        'vectorStoreIds',
        'must not be empty',
      );
    }
  }

  /// The stores searched.
  final List<String> vectorStoreIds;

  /// The most results.
  final int? maxNumResults;

  @override
  Map<String, Object?> toJson() => {
    'type': 'file_search',
    'vector_store_ids': vectorStoreIds,
    'max_num_results': ?maxNumResults,
  };
}

/// Runs Python in a container (`code_interpreter`): [containerId], or one
/// OpenAI makes.
///
/// Spring AI (Java): `HostedTool.CodeInterpreter`.
final class CodeInterpreterTool extends HostedTool {
  /// The tool.
  const CodeInterpreterTool({this.containerId});

  /// The container, or `null` for a new one.
  final String? containerId;

  @override
  Map<String, Object?> toJson() => {
    'type': 'code_interpreter',
    'container': containerId ?? {'type': 'auto'},
  };
}

/// The tools of a remote MCP server OpenAI calls (`mcp`): [serverUrl] or
/// a connector ([connectorId]), [allowedTools] only when given, with
/// [headers]. Its calls are not approved one by one: [requireApproval]
/// `always` is refused (an approval request would end the turn).
///
/// Spring AI (Java): `HostedTool.Mcp`.
final class RemoteMcpTool extends HostedTool {
  /// The tool of the server [serverLabel].
  RemoteMcpTool(
    this.serverLabel, {
    this.serverUrl,
    this.connectorId,
    this.allowedTools,
    this.headers,
    this.requireApproval = 'never',
  }) {
    if (serverLabel.trim().isEmpty) {
      throw ArgumentError.value(serverLabel, 'serverLabel', 'is empty');
    }
    if (requireApproval == 'always') {
      throw ArgumentError.value(
        requireApproval,
        'requireApproval',
        'always is not supported: an approval request would end the turn '
            'without running the tool; use never',
      );
    }
  }

  /// The server's label, which its calls name.
  final String serverLabel;

  /// The server's address.
  final String? serverUrl;

  /// A connector of OpenAI's instead of an address.
  final String? connectorId;

  /// The only tools offered.
  final List<String>? allowedTools;

  /// Headers sent to the server.
  final Map<String, String>? headers;

  /// `never`.
  final String? requireApproval;

  @override
  Map<String, Object?> toJson() => {
    'type': 'mcp',
    'server_label': serverLabel,
    'server_url': ?serverUrl,
    'connector_id': ?connectorId,
    if (allowedTools case final tools? when tools.isNotEmpty)
      'allowed_tools': tools,
    if (headers case final headers? when headers.isNotEmpty) 'headers': headers,
    'require_approval': ?requireApproval,
  };
}

/// Makes images (`image_generation`) with [model], of [size].
///
/// Spring AI (Java): `HostedTool.ImageGeneration`.
final class ImageGenerationTool extends HostedTool {
  /// The tool.
  const ImageGenerationTool({this.model, this.size});

  /// The image model.
  final String? model;

  /// The size, such as `1024x1024`.
  final String? size;

  @override
  Map<String, Object?> toJson() => {
    'type': 'image_generation',
    'model': ?model,
    'size': ?size,
  };
}

/// A hosted tool this version does not know, as its JSON.
///
/// Spring AI (Java): `HostedTool.Raw`.
final class RawHostedTool extends HostedTool {
  /// The tool [tool]; it must not be empty.
  RawHostedTool(this.tool) {
    if (tool.isEmpty) {
      throw ArgumentError.value(tool, 'tool', 'must not be empty');
    }
  }

  /// Its JSON.
  final Map<String, Object?> tool;

  @override
  Map<String, Object?> toJson() => tool;
}
