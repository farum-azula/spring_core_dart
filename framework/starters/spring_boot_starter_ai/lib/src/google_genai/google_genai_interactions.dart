import 'package:spring_boot_dart/spring_boot_dart.dart';

/// A request of the Interactions API (`POST /interactions`).
///
/// No `temperature`, `top_p` or `top_k`: the API's `v1` has none of them,
/// and `v1beta` keeps the first two only as deprecated fields that Gemini 4
/// and 3.6+ ignore.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiInteractionRequest {
  /// A request for [model] with the conversation's [input] steps.
  const GoogleGenAiInteractionRequest({
    required this.model,
    required this.input,
    this.systemInstruction,
    this.tools,
    this.generationConfig,
    this.responseFormat,
    this.safetySettings,
    this.labels,
    this.serviceTier,
    this.store,
    this.stream,
  });

  /// The model, such as `gemini-3.8-flash`.
  final String model;

  /// The conversation: the user's inputs, the model's thoughts, outputs and
  /// function calls, the functions' results.
  final List<GoogleGenAiStep> input;

  /// The system instruction.
  final String? systemInstruction;

  /// The tools the model may call.
  final List<GoogleGenAiTool>? tools;

  /// The length, the stop sequences, the thinking and the tool choice.
  final GoogleGenAiGenerationConfig? generationConfig;

  /// The format of the answer: JSON of a schema, or plain text.
  final GoogleGenAiResponseFormat? responseFormat;

  /// What the safety filters block.
  final List<GoogleGenAiSafetySetting>? safetySettings;

  /// The labels billing reports are split by.
  final Map<String, String>? labels;

  /// `flex`, `standard` or `priority`.
  final String? serviceTier;

  /// Whether Google keeps the request and the answer.
  final bool? store;

  /// Whether the answer comes as server-sent events.
  final bool? stream;
}

/// A step of an interaction, in a request or an answer: `user_input`,
/// `model_output`, `thought`, `function_call`, `function_result`, a
/// server-side tool's step (`google_search_call`, ...), or a kind this
/// version does not know, whose properties are kept in [extra] so that it
/// goes back as it came.
///
/// Spring AI (Java): none (Spring AI 2.1 is on `generateContent`); the
/// Interactions API's `Step`.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiStep {
  /// A step of [type].
  const GoogleGenAiStep({
    required this.type,
    this.content,
    this.summary,
    this.signature,
    this.id,
    this.name,
    this.arguments,
    this.callId,
    this.result,
    this.isError,
    this.extra = const {},
  });

  /// The kind of step.
  final String type;

  /// A `user_input`'s or a `model_output`'s content.
  final List<GoogleGenAiContent>? content;

  /// A `thought`'s summary.
  final List<GoogleGenAiContent>? summary;

  /// A `thought`'s (or a server-side tool step's) signature, sent back
  /// unchanged.
  final String? signature;

  /// A `function_call`'s id, which its result names.
  final String? id;

  /// A `function_call`'s or a `function_result`'s tool name.
  final String? name;

  /// A `function_call`'s arguments (a JSON object).
  final Object? arguments;

  /// A `function_result`'s call id.
  final String? callId;

  /// A `function_result`'s result: content blocks, an object or text.
  final Object? result;

  /// Whether a `function_result` is an error.
  final bool? isError;

  /// The other properties of the step (all of a step of an unknown kind),
  /// written back as they came.
  @JsonAnyGetter()
  @JsonAnySetter()
  final Map<String, Object?> extra;
}

/// A block of content: `text`, `image`, `audio`, `video`, `document`, or a
/// kind this version does not know (its properties in [extra]).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiContent {
  /// A block of [type].
  const GoogleGenAiContent({
    required this.type,
    this.text,
    this.data,
    this.uri,
    this.mimeType,
    this.extra = const {},
  });

  /// A `text` block.
  const GoogleGenAiContent.text(String this.text)
    : type = 'text',
      data = null,
      uri = null,
      mimeType = null,
      extra = const {};

  /// The kind of block.
  final String type;

  /// A `text` block's text.
  final String? text;

  /// A file's bytes, in base64.
  final String? data;

  /// A file's address: a public URL or a Files API URI.
  final String? uri;

  /// A file's media type, such as `image/png`.
  final String? mimeType;

  /// The other properties of the block (a text's annotations), as they
  /// came.
  @JsonAnyGetter()
  @JsonAnySetter()
  final Map<String, Object?> extra;
}

/// A tool the model may call: a function of the application, or a tool
/// Google runs (`google_search`, ...).
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiTool {
  /// The function [name], what it does, and its arguments' JSON Schema.
  const GoogleGenAiTool({
    required String this.name,
    required String this.description,
    required Map<String, Object?> this.parameters,
    this.type = 'function',
  });

  /// A tool Google runs, of [type], such as `google_search`.
  const GoogleGenAiTool.builtIn(this.type)
    : name = null,
      description = null,
      parameters = null;

  /// Google Search, which grounds the answer in the web's pages.
  ///
  /// Spring AI (Java): `GoogleGenAiChatOptions.googleSearchRetrieval`
  /// (Google's SDK `Tool.googleSearch`).
  static const googleSearch = GoogleGenAiTool.builtIn('google_search');

  /// `function`, or the kind of a tool Google runs.
  final String type;

  /// The function's name.
  final String? name;

  /// What it does.
  final String? description;

  /// The JSON Schema of the arguments.
  final Map<String, Object?>? parameters;
}

/// The settings of the generation.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiGenerationConfig {
  /// The config of these settings.
  const GoogleGenAiGenerationConfig({
    this.maxOutputTokens,
    this.stopSequences,
    this.thinkingLevel,
    this.thinkingSummaries,
    this.toolChoice,
  });

  /// The most tokens of the answer, thoughts included.
  final int? maxOutputTokens;

  /// Texts that end the answer.
  final List<String>? stopSequences;

  /// `minimal`, `low`, `medium`, `high` or `xhigh`.
  final String? thinkingLevel;

  /// `auto` (the thoughts' summaries in the answer) or `none`.
  final String? thinkingSummaries;

  /// `auto`, `any`, `none` or `validated`, or a
  /// [GoogleGenAiToolChoiceConfig] naming the tools allowed.
  final Object? toolChoice;
}

/// A tool choice that names the tools the model may call.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
class GoogleGenAiToolChoiceConfig {
  /// The choice of [allowedTools].
  const GoogleGenAiToolChoiceConfig({required this.allowedTools});

  /// The mode and the tools.
  final GoogleGenAiAllowedTools allowedTools;
}

/// The mode of a tool choice and the tools it allows.
@Introspected()
class GoogleGenAiAllowedTools {
  /// The tools [tools] in [mode].
  const GoogleGenAiAllowedTools({required this.mode, required this.tools});

  /// `any` or `validated`.
  final String mode;

  /// The names of the tools the model may call.
  final List<String> tools;
}

/// The format of the answer's text: JSON of a [schema], or another media
/// type.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiResponseFormat {
  /// Text of [mimeType], following [schema] when it is JSON.
  const GoogleGenAiResponseFormat({
    this.mimeType,
    this.schema,
    this.type = 'text',
  });

  /// `text`.
  final String type;

  /// `application/json` or `text/plain`.
  final String? mimeType;

  /// The JSON Schema of the answer.
  final Map<String, Object?>? schema;
}

/// What a safety filter blocks: the content of [category] above
/// [threshold].
///
/// ```dart
/// const blockHarassment = GoogleGenAiChatOptions(
///   safetySettings: [
///     GoogleGenAiSafetySetting(
///       category: 'harassment',
///       threshold: 'block_only_high',
///     ),
///   ],
/// );
/// ```
///
/// Spring AI (Java): `GoogleGenAiSafetySetting`.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiSafetySetting {
  /// The setting of [category] at [threshold], by [method].
  const GoogleGenAiSafetySetting({
    required this.category,
    required this.threshold,
    this.method,
  });

  /// `hate_speech`, `dangerous_content`, `harassment`,
  /// `sexually_explicit` or `jailbreak`.
  @JsonProperty('type')
  final String category;

  /// `block_low_and_above`, `block_medium_and_above`, `block_only_high` or
  /// `off`.
  final String threshold;

  /// `severity` or `probability` (the default).
  final String? method;
}

/// An interaction of the API: the answer to a request, or (in a stream
/// event) its state.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class GoogleGenAiInteraction {
  /// The interaction [id] with the model's [steps].
  const GoogleGenAiInteraction({
    this.id,
    this.status,
    this.model,
    this.steps,
    this.usage,
    this.errors,
    this.error,
  });

  /// The interaction's id, by which a stored one is read again.
  final String? id;

  /// `completed`, `requires_action`, `incomplete`, `failed`, `cancelled`,
  /// `in_progress` or `requires_continuation`.
  final String? status;

  /// The model that answered.
  final String? model;

  /// The model's steps: thoughts, outputs, function calls, server-side
  /// tools' steps; `null` when the answer has no `steps`, which the chat
  /// model refuses unless the interaction failed.
  final List<GoogleGenAiStep>? steps;

  /// The tokens used.
  final GoogleGenAiUsage? usage;

  /// Why a `failed` interaction failed.
  final List<GoogleGenAiError>? errors;

  /// The failure a successful answer carries in place of an interaction
  /// (Google's error body, `{"error": {"code": ..., "message": ...}}`),
  /// which the chat model throws.
  final GoogleGenAiError? error;
}

/// The tokens of an interaction. The input tokens include the cached
/// ones; the thought tokens are apart from the output tokens.
///
/// Spring AI (Java): `GoogleGenAiUsage` (the extended usage metadata:
/// thoughts, cached and tool-use tokens, the counts by modality).
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class GoogleGenAiUsage {
  /// The usage of these counts.
  const GoogleGenAiUsage({
    this.totalInputTokens,
    this.totalCachedTokens,
    this.totalOutputTokens,
    this.totalThoughtTokens,
    this.totalToolUseTokens,
    this.totalTokens,
    this.inputTokensByModality,
    this.cachedTokensByModality,
    this.outputTokensByModality,
    this.toolUseTokensByModality,
    this.groundingToolCount,
  });

  /// The input tokens, cached ones included.
  final int? totalInputTokens;

  /// The input tokens read from the cache.
  final int? totalCachedTokens;

  /// The output tokens, thoughts not included.
  final int? totalOutputTokens;

  /// The thought tokens.
  final int? totalThoughtTokens;

  /// The tokens of tool-use prompts.
  final int? totalToolUseTokens;

  /// All tokens.
  final int? totalTokens;

  /// The input tokens by modality.
  final List<GoogleGenAiModalityTokens>? inputTokensByModality;

  /// The cached tokens by modality.
  final List<GoogleGenAiModalityTokens>? cachedTokensByModality;

  /// The output tokens by modality.
  final List<GoogleGenAiModalityTokens>? outputTokensByModality;

  /// The tool-use tokens by modality.
  final List<GoogleGenAiModalityTokens>? toolUseTokensByModality;

  /// How many times each grounding tool (`google_search`, `google_maps`)
  /// ran.
  final List<GoogleGenAiGroundingToolCount>? groundingToolCount;
}

/// The tokens of one modality.
///
/// Spring AI (Java): `GoogleGenAiModalityTokenCount`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GoogleGenAiModalityTokens {
  /// The [tokens] of [modality].
  const GoogleGenAiModalityTokens({this.modality, this.tokens});

  /// `text`, `image`, `audio`, `video` or `document`.
  final String? modality;

  /// The tokens.
  final int? tokens;
}

/// How many times a grounding tool ran.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GoogleGenAiGroundingToolCount {
  /// The [count] of [type].
  const GoogleGenAiGroundingToolCount({this.type, this.count});

  /// `google_search` or `google_maps`.
  final String? type;

  /// The runs.
  final int? count;
}

/// An error of the API: in an error body, an `error` event, or a failed
/// interaction's `errors`.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class GoogleGenAiError {
  /// The error of [code] saying [message].
  const GoogleGenAiError({this.code, this.message});

  /// Such as `rate_limit_exceeded` or `safety`.
  final String? code;

  /// What went wrong.
  final String? message;
}

/// One server-sent event of a streamed interaction:
/// `interaction.created`, `interaction.status_update`, `step.start`,
/// `step.delta`, `step.stop`, `interaction.completed`, `error`, or a kind
/// this version does not know (ignored).
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class GoogleGenAiStreamEvent {
  /// An event of [eventType].
  const GoogleGenAiStreamEvent({
    required this.eventType,
    this.interaction,
    this.status,
    this.index,
    this.step,
    this.delta,
    this.error,
  });

  /// The kind of event.
  final String eventType;

  /// The interaction of `interaction.created` and `interaction.completed`
  /// (no steps).
  final GoogleGenAiInteraction? interaction;

  /// `interaction.status_update`'s status.
  final String? status;

  /// The step a `step.*` event is about.
  final int? index;

  /// `step.start`'s step, with what it has so far.
  final GoogleGenAiStep? step;

  /// `step.delta`'s piece.
  final GoogleGenAiDelta? delta;

  /// An `error` event's error.
  final GoogleGenAiError? error;
}

/// A piece of a streamed step: `text`, `thought_summary`,
/// `thought_signature`, `arguments_delta`, a file (`image`, ...), or a
/// server-side tool step's piece (its other properties in [extra]).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class GoogleGenAiDelta {
  /// A piece of [type].
  const GoogleGenAiDelta({
    required this.type,
    this.text,
    this.content,
    this.signature,
    this.arguments,
    this.data,
    this.uri,
    this.mimeType,
    this.extra = const {},
  });

  /// The kind of piece.
  final String type;

  /// A `text` piece's text.
  final String? text;

  /// A `thought_summary`'s new summary block.
  final GoogleGenAiContent? content;

  /// A `thought_signature`'s (or a server-side tool piece's) signature.
  final String? signature;

  /// An `arguments_delta`'s piece of the arguments (JSON text), or a
  /// server-side tool call's arguments.
  final Object? arguments;

  /// A file piece's bytes, in base64.
  final String? data;

  /// A file piece's address.
  final String? uri;

  /// A file piece's media type.
  final String? mimeType;

  /// The other properties of the piece, as they came.
  @JsonAnyGetter()
  @JsonAnySetter()
  final Map<String, Object?> extra;
}
