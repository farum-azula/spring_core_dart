import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';

/// A request of the Responses API (`POST /responses`).
///
/// [extra] holds the properties of `OpenAiResponsesChatOptions.extraBody`,
/// written into the request as they are.
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiResponsesRequest {
  /// A request for [model] with the conversation's [input] items.
  const OpenAiResponsesRequest({
    required this.model,
    required this.input,
    this.instructions,
    this.include,
    this.maxOutputTokens,
    this.temperature,
    this.topP,
    this.tools,
    this.toolChoice,
    this.parallelToolCalls,
    this.maxToolCalls,
    this.reasoning,
    this.text,
    this.truncation,
    this.serviceTier,
    this.promptCacheKey,
    this.safetyIdentifier,
    this.metadata,
    this.store,
    this.stream,
    this.extra = const {},
  });

  /// The model, such as `gpt-6.1-terra`.
  final String model;

  /// The conversation: messages, the model's function calls and reasoning,
  /// the tools' outputs.
  final List<OpenAiResponsesInputItem> input;

  /// The first system message's text.
  final String? instructions;

  /// More items of the answer to include
  /// (`reasoning.encrypted_content`, ...).
  final List<String>? include;

  /// The most tokens of the answer, reasoning included.
  final int? maxOutputTokens;

  /// How random the answer is, 0 to 2.
  final double? temperature;

  /// Nucleus sampling, 0 to 1.
  final double? topP;

  /// The tools the model may call: [OpenAiResponsesTool]s and the JSON
  /// of the hosted tools.
  final List<Object>? tools;

  /// Which tool the model calls: `auto`, `none`, `required`, or a map
  /// naming a function or a hosted tool.
  final Object? toolChoice;

  /// Whether the model may call several tools at once.
  final bool? parallelToolCalls;

  /// The most calls of the hosted tools.
  final int? maxToolCalls;

  /// How hard the model thinks, and whether it summarizes its reasoning.
  final OpenAiReasoning? reasoning;

  /// The format of the answer.
  final OpenAiResponsesText? text;

  /// `auto` or `disabled`.
  final String? truncation;

  /// The processing tier.
  final String? serviceTier;

  /// The key that groups requests of one prompt prefix for the cache.
  final String? promptCacheKey;

  /// A stable, hashed id of the end user, for OpenAI's abuse checks.
  final String? safetyIdentifier;

  /// Key-value pairs sent with the request.
  final Map<String, String>? metadata;

  /// Whether OpenAI keeps the answer (`false`: stateless).
  final bool? store;

  /// Whether the answer comes as server-sent events.
  final bool? stream;

  /// Other properties, written into the request as they are.
  @JsonAnyGetter()
  final Map<String, Object?> extra;
}

/// An item of a request's input: a `message`, a `function_call` of the
/// model, a `function_call_output`, or an item of the model's that goes
/// back as it came (`reasoning`, a hosted tool's call), whose properties
/// are in [extra].
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiResponsesInputItem {
  /// An item of [type].
  const OpenAiResponsesInputItem({
    required this.type,
    this.role,
    this.content,
    this.id,
    this.callId,
    this.name,
    this.arguments,
    this.output,
    this.extra = const {},
  });

  /// `message`, `function_call`, `function_call_output`, `reasoning`, ...
  final String type;

  /// A message's role: `system`, `developer`, `user` or `assistant`.
  final String? role;

  /// A message's text, or (in a user message) its
  /// [OpenAiResponsesContent] parts.
  final Object? content;

  /// The id of an item of the model's (`fc_...`).
  final String? id;

  /// A function call's id (`call_...`), which its output names.
  final String? callId;

  /// A function call's tool name.
  final String? name;

  /// A function call's arguments (JSON text).
  final String? arguments;

  /// A function call's output: text, or parts (`input_text`,
  /// `input_image`, `input_file`) for a result with files.
  final Object? output;

  /// The other properties of the item, written as they came.
  @JsonAnyGetter()
  final Map<String, Object?> extra;
}

/// A part of a message or of a reasoning item: `input_text`,
/// `input_image`, `output_text`, `refusal`, `summary_text`,
/// `reasoning_text`, or a kind this version does not know (its other
/// properties in [extra]).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
@JsonInclude(JsonInclusion.nonNull)
class OpenAiResponsesContent {
  /// A part of [type].
  const OpenAiResponsesContent({
    required this.type,
    this.text,
    this.refusal,
    this.imageUrl,
    this.detail,
    this.fileUrl,
    this.fileData,
    this.filename,
    this.extra = const {},
  });

  /// An `input_text` part.
  const OpenAiResponsesContent.inputText(String this.text)
    : type = 'input_text',
      refusal = null,
      imageUrl = null,
      detail = null,
      fileUrl = null,
      fileData = null,
      filename = null,
      extra = const {};

  /// An `input_image` part: an address or a `data:` URL, looked at in
  /// [detail].
  const OpenAiResponsesContent.inputImage(
    String this.imageUrl, {
    String this.detail = 'auto',
  }) : type = 'input_image',
       text = null,
       refusal = null,
       fileUrl = null,
       fileData = null,
       filename = null,
       extra = const {};

  /// An `input_file` part at [fileUrl].
  const OpenAiResponsesContent.inputFileUrl(String this.fileUrl)
    : type = 'input_file',
      text = null,
      refusal = null,
      imageUrl = null,
      detail = null,
      fileData = null,
      filename = null,
      extra = const {};

  /// An `input_file` part of [fileData] (a `data:` URL) named [filename].
  const OpenAiResponsesContent.inputFile(
    String this.fileData,
    String this.filename,
  ) : type = 'input_file',
      text = null,
      refusal = null,
      imageUrl = null,
      detail = null,
      fileUrl = null,
      extra = const {};

  /// The kind of part.
  final String type;

  /// The text of a text, summary or reasoning part.
  final String? text;

  /// A `refusal` part's refusal.
  final String? refusal;

  /// An `input_image` part's address or `data:` URL.
  final String? imageUrl;

  /// An `input_image` part's detail: `auto`, `low`, `high` or `original`.
  final String? detail;

  /// An `input_file` part's address.
  final String? fileUrl;

  /// An `input_file` part's content, a `data:` URL.
  final String? fileData;

  /// An `input_file` part's file name.
  final String? filename;

  /// The other properties of the part (an `output_text`'s annotations),
  /// as they came.
  @JsonAnyGetter()
  @JsonAnySetter()
  final Map<String, Object?> extra;
}

/// A function tool of the Responses API (its fields flat, not under a
/// `function`).
@Introspected()
class OpenAiResponsesTool {
  /// The function [name].
  const OpenAiResponsesTool({
    required this.name,
    required this.description,
    required this.parameters,
    this.strict = false,
    this.type = 'function',
  });

  /// `function`.
  final String type;

  /// The tool's name.
  final String name;

  /// What it does.
  final String description;

  /// The JSON Schema of the arguments.
  final Map<String, Object?> parameters;

  /// Whether the arguments must follow [parameters] exactly; the API
  /// requires the field.
  final bool strict;
}

/// How hard the model thinks, and whether it summarizes its reasoning.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiReasoning {
  /// The reasoning of [effort], summarized as [summary].
  const OpenAiReasoning({this.effort, this.summary});

  /// `none`, `minimal`, `low`, `medium`, `high`, `xhigh` or `max`.
  final String? effort;

  /// `auto`, `concise` or `detailed`; `null` for no summary.
  final String? summary;
}

/// The text of the answer: its format and its verbosity.
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiResponsesText {
  /// The text in [format], as long as [verbosity] says.
  const OpenAiResponsesText({this.format, this.verbosity});

  /// The format of the answer.
  final OpenAiResponsesFormat? format;

  /// `low`, `medium` or `high`.
  final String? verbosity;
}

/// The format of the answer: `text`, `json_object`, or `json_schema` with
/// its [name] and [schema].
@Introspected()
@JsonInclude(JsonInclusion.nonNull)
class OpenAiResponsesFormat {
  /// The format of [type].
  const OpenAiResponsesFormat({
    required this.type,
    this.name,
    this.schema,
    this.strict,
    this.description,
  });

  /// `text`, `json_object` or `json_schema`.
  final String type;

  /// A `json_schema` format's name.
  final String? name;

  /// A `json_schema` format's schema.
  final Map<String, Object?>? schema;

  /// Whether the answer must follow [schema] exactly.
  final bool? strict;

  /// What the format is for.
  final String? description;
}

/// An answer of the Responses API, or (in a stream event) its state.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiResponse {
  /// The answer [id] with its [output] items.
  const OpenAiResponse({
    this.id,
    this.model,
    this.status,
    this.output,
    this.usage,
    this.incompleteDetails,
    this.error,
  });

  /// The answer's id (`resp_...`).
  final String? id;

  /// The model that answered.
  final String? model;

  /// `completed`, `incomplete`, `failed`, `cancelled`, `in_progress` or
  /// `queued`.
  final String? status;

  /// The items of the answer; `null` when it has no `output`, which the
  /// chat model refuses.
  final List<OpenAiResponsesOutputItem>? output;

  /// The tokens used.
  final OpenAiResponsesUsage? usage;

  /// Why an `incomplete` answer stopped.
  final OpenAiIncompleteDetails? incompleteDetails;

  /// Why a `failed` answer failed, or the failure a successful answer
  /// carries in its place.
  final OpenAiError? error;
}

/// An item of an answer: a `message`, a `function_call`, a `reasoning`
/// item, or a kind this version does not know (its other properties in
/// [extra]).
@Introspected()
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiResponsesOutputItem {
  /// An item of [type].
  const OpenAiResponsesOutputItem({
    required this.type,
    this.id,
    this.status,
    this.role,
    this.content,
    this.summary,
    this.encryptedContent,
    this.callId,
    this.name,
    this.arguments,
    this.extra = const {},
  });

  /// The kind of item.
  final String type;

  /// The item's id (`msg_...`, `fc_...`, `rs_...`).
  final String? id;

  /// `in_progress`, `completed` or `incomplete`.
  final String? status;

  /// A message's role: `assistant`.
  final String? role;

  /// A message's text and refusal parts; a reasoning item's reasoning
  /// text.
  final List<OpenAiResponsesContent>? content;

  /// A reasoning item's summary parts.
  final List<OpenAiResponsesContent>? summary;

  /// A reasoning item's encrypted reasoning, sent back unchanged.
  final String? encryptedContent;

  /// A function call's id (`call_...`).
  final String? callId;

  /// A function call's tool name.
  final String? name;

  /// A function call's arguments (JSON text).
  final String? arguments;

  /// The other properties of the item, as they came.
  @JsonAnySetter()
  final Map<String, Object?> extra;
}

/// The tokens of a call. The input tokens include the cached ones.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiResponsesUsage {
  /// The usage of [inputTokens] and [outputTokens].
  const OpenAiResponsesUsage({
    this.inputTokens,
    this.outputTokens,
    this.totalTokens,
    this.inputTokensDetails,
    this.outputTokensDetails,
  });

  /// The input tokens, cached ones included.
  final int? inputTokens;

  /// The output tokens, reasoning included.
  final int? outputTokens;

  /// All tokens.
  final int? totalTokens;

  /// The input tokens read from and written to the cache.
  final OpenAiPromptTokensDetails? inputTokensDetails;

  /// The reasoning tokens of the answer.
  final OpenAiCompletionTokensDetails? outputTokensDetails;
}

/// Why an answer is incomplete.
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
class OpenAiIncompleteDetails {
  /// The details of [reason].
  const OpenAiIncompleteDetails({this.reason});

  /// `max_output_tokens`, `content_filter`, `max_messages`, ...
  final String? reason;
}

/// One server-sent event of a streamed answer: `response.created`,
/// `response.output_item.added`, `response.output_text.delta`,
/// `response.function_call_arguments.delta` and `.done`,
/// `response.output_item.done`, `response.completed`, `error`, ..., or a
/// kind this version does not know (ignored).
@Introspected()
@JsonIgnoreProperties(ignoreUnknown: true)
@JsonNaming(PropertyNamingStrategy.snakeCase)
class OpenAiResponsesStreamEvent {
  /// An event of [type].
  const OpenAiResponsesStreamEvent({
    required this.type,
    this.response,
    this.outputIndex,
    this.itemId,
    this.summaryIndex,
    this.item,
    this.delta,
    this.arguments,
    this.code,
    this.message,
  });

  /// The kind of event.
  final String type;

  /// The answer of a `response.*` event of its state.
  final OpenAiResponse? response;

  /// The position of the item an item event is about.
  final int? outputIndex;

  /// The id of the item a delta event is about.
  final String? itemId;

  /// The summary part a reasoning summary delta is about.
  final int? summaryIndex;

  /// The item of `response.output_item.added` and `.done`.
  final OpenAiResponsesOutputItem? item;

  /// A delta event's piece: text for the text, refusal, reasoning and
  /// arguments deltas.
  final Object? delta;

  /// `response.function_call_arguments.done`'s whole arguments.
  final String? arguments;

  /// An `error` event's code (`rate_limit_exceeded`, ...).
  final Object? code;

  /// An `error` event's message.
  final String? message;
}
