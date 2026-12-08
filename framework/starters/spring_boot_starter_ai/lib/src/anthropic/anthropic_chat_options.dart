import 'package:spring_boot_starter_ai/src/anthropic/anthropic_cache_options.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_citations.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_messages.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_skills.dart';
import 'package:spring_boot_starter_ai/src/anthropic/anthropic_web_search.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';

/// The options of Anthropic's chat model: the portable ones, and extended
/// thinking, the effort, the answer's JSON schema, the end user's
/// metadata, the tool choice, prompt caching, citation documents, the web
/// search, Agent Skills, the request's own HTTP headers, the service tier
/// and where the model runs.
///
/// `temperature`, `topP` and `topK` are not sent: the Messages API version
/// `2026-10-21` refuses them (the model logs a warning once and drops
/// them, as Spring AI 2.1 does).
///
/// ```dart
/// const options = AnthropicChatOptions(
///   model: 'claude-sonnet-5-5',
///   thinking: AnthropicThinking.adaptive(),
///   effort: 'medium',
///   toolChoice: AnthropicToolChoice.auto(),
///   disableParallelToolUse: true,
///   cacheOptions: AnthropicCacheOptions(
///     strategy: AnthropicCacheStrategy.systemAndTools,
///   ),
/// );
/// ```
///
/// Spring AI (Java): `AnthropicChatOptions`.
class AnthropicChatOptions extends ChatOptions
    implements StructuredOutputChatOptions {
  /// Options with these values.
  const AnthropicChatOptions({
    super.model,
    super.maxTokens,
    super.temperature,
    super.topP,
    super.topK,
    super.stopSequences,
    super.toolCallbacks,
    super.toolContext,
    this.thinking,
    this.effort,
    this.outputSchema,
    this.metadata,
    this.toolChoice,
    this.disableParallelToolUse,
    this.citationDocuments,
    this.cacheOptions = AnthropicCacheOptions.disabled,
    this.httpHeaders = const {},
    this.skillContainer,
    this.webSearchTool,
    this.serviceTier,
    this.inferenceGeo,
  });

  /// Extended thinking, such as `AnthropicThinking.adaptive()`.
  final AnthropicThinking? thinking;

  /// How much effort the model spends on the answer
  /// (`output_config.effort`): `low`, `medium`, `high`, `xhigh` or `max`.
  final String? effort;

  @override
  final Map<String, Object?>? outputSchema;

  /// About the request: the end user's id.
  final AnthropicMetadata? metadata;

  /// Which tool the model calls; sent only when the request has tools.
  final AnthropicToolChoice? toolChoice;

  /// Whether the model calls one tool at most: set on [toolChoice], or
  /// sent as an `auto` choice when there is none; only when the request
  /// has tools.
  final bool? disableParallelToolUse;

  /// The documents the model reads and cites, before the first user
  /// message; all enable citations or none (else the request fails with
  /// an [ArgumentError], [validateCitationConsistency]).
  final List<AnthropicCitationDocument>? citationDocuments;

  /// Prompt caching: none unless a strategy is set.
  final AnthropicCacheOptions cacheOptions;

  /// HTTP headers of each request (after the connection's
  /// `custom-headers`), such as an `anthropic-beta`.
  final Map<String, String> httpHeaders;

  /// The Agent Skills the request loads, in a code execution container.
  final AnthropicSkillContainer? skillContainer;

  /// Anthropic's web search, offered to the model with the tools.
  final AnthropicWebSearchTool? webSearchTool;

  /// `auto` or `standard_only`.
  final String? serviceTier;

  /// Where the model runs: `us` or `eu`.
  final String? inferenceGeo;

  /// The `output_config` of [effort] and [outputSchema], or `null` for
  /// neither. The schema goes as the API takes it: without its `$schema`,
  /// and every object closed (`additionalProperties: false` unless it says
  /// otherwise; the API refuses an object without it), nested objects,
  /// array items, `$defs` and the branches of `anyOf`, `oneOf` and
  /// `allOf` alike.
  ///
  /// Spring AI (Java): `AnthropicChatOptions.getOutputConfig`.
  AnthropicOutputConfig? get outputConfig {
    final schema = outputSchema;
    if (effort == null && schema == null) {
      return null;
    }
    return AnthropicOutputConfig(
      effort: effort,
      format: schema == null
          ? null
          : AnthropicOutputFormat(
              schema:
                  _closed({
                        for (final MapEntry(:key, :value) in schema.entries)
                          if (key != r'$schema') key: value,
                      })!
                      as Map<String, Object?>,
            ),
    );
  }

  // A copy of [schema] with every object closed.
  static Object? _closed(Object? schema) {
    switch (schema) {
      case final List<Object?> list:
        return [for (final item in list) _closed(item)];
      case final Map<Object?, Object?> map:
        final copy = <String, Object?>{
          for (final MapEntry(:key, :value) in map.entries)
            '$key': switch ('$key') {
              'properties' || r'$defs' || 'definitions' =>
                value is Map<Object?, Object?>
                    ? {
                        for (final MapEntry(:key, :value) in value.entries)
                          '$key': _closed(value),
                      }
                    : value,
              'items' || 'anyOf' || 'oneOf' || 'allOf' => _closed(value),
              _ => value,
            },
        };
        final type = copy['type'];
        final isObject =
            type == 'object' ||
            (type is List<Object?> && type.contains('object')) ||
            copy['properties'] is Map;
        if (isObject) {
          copy.putIfAbsent('additionalProperties', () => false);
        }
        return copy;
      default:
        return schema;
    }
  }

  /// Fails when some [citationDocuments] enable citations and others do
  /// not: Anthropic takes all or none.
  ///
  /// Spring AI (Java): `AnthropicChatOptions.validateCitationConsistency`.
  void validateCitationConsistency() {
    final documents = citationDocuments;
    if (documents == null || documents.isEmpty) {
      return;
    }
    final enabled = documents.any((d) => d.citationsEnabled);
    final disabled = documents.any((d) => !d.citationsEnabled);
    if (enabled && disabled) {
      throw ArgumentError(
        'Anthropic Citations API requires all documents to have consistent '
        'citation settings. Either enable citations for all documents or '
        'disable for all documents.',
      );
    }
  }

  @override
  AnthropicChatOptions withOutputSchema(Map<String, Object?> schema) =>
      _copy(outputSchema: schema);

  /// These options with every value [over] sets, as
  /// `ChatOptions.mergedWith` does, and of Anthropic's options: the
  /// citation documents of both, the HTTP headers merged ([over]'s
  /// winning), [over]'s cache options when they have a strategy, and
  /// every other value of [over] that is set.
  ///
  /// Spring AI (Java): `AnthropicChatOptions.Builder.combineWith`.
  @override
  AnthropicChatOptions mergedWith(ChatOptions? over) {
    if (over == null) {
      return this;
    }
    final base = super.mergedWith(over);
    final own = over is AnthropicChatOptions ? over : null;
    return AnthropicChatOptions(
      model: base.model,
      maxTokens: base.maxTokens,
      temperature: base.temperature,
      topP: base.topP,
      topK: base.topK,
      stopSequences: base.stopSequences,
      toolCallbacks: base.toolCallbacks,
      toolContext: base.toolContext,
      thinking: own?.thinking ?? thinking,
      effort: own?.effort ?? effort,
      outputSchema: own?.outputSchema ?? outputSchema,
      metadata: own?.metadata ?? metadata,
      toolChoice: own?.toolChoice ?? toolChoice,
      disableParallelToolUse:
          own?.disableParallelToolUse ?? disableParallelToolUse,
      citationDocuments: _mergeDocuments(
        citationDocuments,
        own?.citationDocuments,
      ),
      cacheOptions:
          own != null &&
              own.cacheOptions.strategy != AnthropicCacheStrategy.none
          ? own.cacheOptions
          : cacheOptions,
      httpHeaders: own == null || own.httpHeaders.isEmpty
          ? httpHeaders
          : {...httpHeaders, ...own.httpHeaders},
      skillContainer: own?.skillContainer ?? skillContainer,
      webSearchTool: own?.webSearchTool ?? webSearchTool,
      serviceTier: own?.serviceTier ?? serviceTier,
      inferenceGeo: own?.inferenceGeo ?? inferenceGeo,
    );
  }

  static List<AnthropicCitationDocument>? _mergeDocuments(
    List<AnthropicCitationDocument>? base,
    List<AnthropicCitationDocument>? over,
  ) => over == null
      ? base
      : base == null
      ? over
      : List.unmodifiable([...base, ...over]);

  /// These options with other [toolCallbacks].
  @override
  AnthropicChatOptions withTools(List<ToolCallback> toolCallbacks) =>
      _copy(toolCallbacks: toolCallbacks);

  AnthropicChatOptions _copy({
    Map<String, Object?>? outputSchema,
    List<ToolCallback>? toolCallbacks,
  }) => AnthropicChatOptions(
    model: model,
    maxTokens: maxTokens,
    temperature: temperature,
    topP: topP,
    topK: topK,
    stopSequences: stopSequences,
    toolCallbacks: toolCallbacks ?? this.toolCallbacks,
    toolContext: toolContext,
    thinking: thinking,
    effort: effort,
    outputSchema: outputSchema ?? this.outputSchema,
    metadata: metadata,
    toolChoice: toolChoice,
    disableParallelToolUse: disableParallelToolUse,
    citationDocuments: citationDocuments,
    cacheOptions: cacheOptions,
    httpHeaders: httpHeaders,
    skillContainer: skillContainer,
    webSearchTool: webSearchTool,
    serviceTier: serviceTier,
    inferenceGeo: inferenceGeo,
  );
}
