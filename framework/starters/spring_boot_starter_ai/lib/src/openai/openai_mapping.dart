import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show ObjectMapper;
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_chat_options.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show ResponseEntity;

/// The name of OpenAI's data in an `OpaquePayload`.
const openAiProvider = 'openai';

/// The name of the schema of `OpenAiChatOptions.outputSchema` (Spring
/// AI's).
const openAiOutputSchemaName = 'custom_schema';

/// The data that ends a streamed answer of Chat Completions.
const openAiStreamDone = '[DONE]';

/// The key of the id of a generation's spoken answer, in its metadata.
///
/// Spring AI (Java): the `audioId` metadata of `OpenAiChatModel`.
const openAiAudioIdKey = 'audioId';

/// The key of when OpenAI forgets a generation's spoken answer (seconds
/// since the epoch), in its metadata.
///
/// Spring AI (Java): the `audioExpiresAt` metadata of `OpenAiChatModel`.
const openAiAudioExpiresAtKey = 'audioExpiresAt';

/// The key of a generation's log probabilities (the choice's `logprobs`,
/// as they came), in its metadata.
const openAiLogprobsKey = 'logprobs';

/// [messages] as Chat Completions messages: the system messages in their
/// place with [systemRole] (`system` by default), the tool results one
/// message per call. An earlier answer's reasoning goes back as its
/// `reasoning_content` with [replayReasoningContent], unless another
/// provider signed some of it; blocks of other providers and the model's
/// audio are not sent.
///
/// Spring AI (Java): `OpenAiChatModel.toMessageParams`.
List<OpenAiMessage> openAiMessages(
  List<Message> messages, {
  String? systemRole,
  bool replayReasoningContent = false,
}) => [
  for (final message in messages)
    ...switch (message) {
      SystemMessage(:final text) => [
        if (text.isNotEmpty)
          OpenAiMessage(role: systemRole ?? 'system', content: text),
      ],
      UserMessage() => [
        OpenAiMessage(role: 'user', content: _userContent(message)),
      ],
      AssistantMessage() => [
        ?_assistantMessage(message, replayReasoningContent),
      ],
      ToolResponseMessage() => [
        for (final result in message.responses)
          OpenAiMessage(
            role: 'tool',
            toolCallId: result.id,
            content: result.result,
          ),
      ],
    },
];

// A message without media as its text; else its parts in order (empty
// text left out).
Object _userContent(UserMessage message) {
  if (!message.parts.any((part) => part is MediaPart)) {
    return message.text;
  }
  return [
    for (final part in message.parts)
      ?switch (part) {
        TextPart(:final text) when text.isNotEmpty => OpenAiContentPart.text(
          text,
        ),
        MediaPart(:final media) => openAiContentPart(media),
        _ => null,
      },
  ];
}

/// [media] of a user message as a content part: an image as an
/// `image_url` (its address, or its bytes as a `data:` URL); audio as
/// `input_audio` (its bytes in base64, `mp3` for an MP3 type, else `wav`;
/// audio by its address is an [ArgumentError]); a PDF as a `file` (its
/// bytes as a `data:` URL, or its address, with its name); anything else
/// as a text part holding its `data:` URL or address.
///
/// Spring AI (Java): `OpenAiChatModel.toContentPart`.
OpenAiContentPart openAiContentPart(Media media) {
  final type = media.mimeType.toLowerCase();
  if (media.isImage) {
    return OpenAiContentPart.image(OpenAiImageUrl(url: openAiImageUrl(media)));
  }
  if (type.startsWith('audio/')) {
    final bytes =
        media.bytes ??
        (throw ArgumentError.value(
          media,
          'media',
          'Chat Completions takes the bytes of audio, not its address',
        ));
    return OpenAiContentPart.audio(
      OpenAiInputAudio(
        data: base64Encode(bytes),
        format: type.contains('mp3') || type == 'audio/mpeg' ? 'mp3' : 'wav',
      ),
    );
  }
  if (type == 'application/pdf') {
    return OpenAiContentPart.file(
      OpenAiFile(fileData: _dataOf(media), filename: openAiFilename(media)),
    );
  }
  return OpenAiContentPart.text(_dataOf(media));
}

// The bytes of [media] as a `data:` URL, else its address.
String _dataOf(Media media) => switch (media) {
  Media(:final bytes?) =>
    'data:${media.mimeType};base64,${base64Encode(bytes)}',
  Media(:final uri?) => '$uri',
  _ => throw ArgumentError.value(media, 'media', 'has neither bytes nor uri'),
};

/// The address of the image [media]: its URI, or its bytes as a `data:`
/// URL.
String openAiImageUrl(Media media) {
  if (!media.isImage) {
    throw ArgumentError.value(
      media,
      'media',
      'OpenAI takes images in a message, not ${media.mimeType}',
    );
  }
  return _dataOf(media);
}

/// The name a file of [media] is sent with: its name with the extension
/// of its type, or `file.<subtype>`.
String openAiFilename(Media media) {
  final extension = '.${media.mimeType.split('/').last.split(';').first}';
  final name = media.name;
  if (name == null || name.trim().isEmpty) {
    return 'file$extension';
  }
  return name.endsWith(extension) ? name : '$name$extension';
}

OpenAiMessage? _assistantMessage(
  AssistantMessage message,
  bool replayReasoningContent,
) {
  final text = message.text;
  final calls = message.toolCalls;
  final reasoning = replayReasoningContent ? _replayedReasoning(message) : null;
  if (text.isEmpty && calls.isEmpty && reasoning == null) {
    return null;
  }
  return OpenAiMessage(
    role: 'assistant',
    content: text.isEmpty ? null : text,
    toolCalls: calls.isEmpty
        ? null
        : [
            for (final call in calls)
              OpenAiToolCall(
                id: call.id,
                type: 'function',
                function: OpenAiFunctionCall(
                  name: call.name,
                  arguments: call.arguments,
                ),
              ),
          ],
    reasoningContent: reasoning,
  );
}

// The reasoning of [message] joined, or `null` for none, for blank
// reasoning and for reasoning another provider signed (only valid with
// its payload, which Chat Completions has no field for).
String? _replayedReasoning(AssistantMessage message) {
  final parts = message.parts.whereType<ReasoningPart>().toList();
  if (parts.any((part) => part.payload != null)) {
    return null;
  }
  final reasoning = parts.map((part) => part.text).join();
  return reasoning.trim().isEmpty ? null : reasoning;
}

/// [tools] as Chat Completions tools, or `null` for none: not strict
/// (Spring AI's default), or with [strict] each schema made strict as
/// OpenAI's strict mode demands ([openAiStrictToolSchema]).
///
/// Spring AI (Java): `OpenAiChatModel.getChatCompletionTools`.
List<OpenAiTool>? openAiTools(
  List<ToolCallback> tools, {
  bool strict = false,
}) => tools.isEmpty
    ? null
    : [
        for (final tool in tools)
          OpenAiTool(
            function: OpenAiFunction(
              name: tool.definition.name,
              description: tool.definition.description,
              parameters: strict
                  ? openAiStrictToolSchema(tool.definition.inputSchema)
                  : tool.definition.inputSchema,
              strict: strict,
            ),
          ),
      ];

/// A copy of the tool schema [schema] that OpenAI's strict mode takes:
/// every object with properties closed (`additionalProperties: false`
/// unless it says otherwise) and all of its properties required, each one
/// not required before taking `null` too (its `type` widened, else its
/// `anyOf` or `$ref` joined with `{"type": "null"}`); nested objects,
/// array items and `$defs` alike.
///
/// Spring AI (Java): `OpenAiChatModel.applyStrictModeRequirements`.
Map<String, Object?> openAiStrictToolSchema(Map<String, Object?> schema) {
  final copy = _deepCopy(schema)! as Map<String, Object?>;
  _strict(copy);
  return copy;
}

Object? _deepCopy(Object? value) => switch (value) {
  final Map<Object?, Object?> map => <String, Object?>{
    for (final MapEntry(:key, :value) in map.entries) '$key': _deepCopy(value),
  },
  final List<Object?> list => [for (final item in list) _deepCopy(item)],
  _ => value,
};

void _strict(Map<String, Object?> schema) {
  if (schema[r'$defs'] case final Map<String, Object?> defs) {
    for (final definition in defs.values) {
      if (definition is Map<String, Object?>) {
        _strict(definition);
      }
    }
  }
  final properties = schema['properties'];
  if (properties is! Map<String, Object?>) {
    return;
  }
  schema.putIfAbsent('additionalProperties', () => false);
  if (properties.isEmpty) {
    return;
  }
  final required = switch (schema['required']) {
    final List<Object?> names => names,
    _ => const <Object?>[],
  };
  for (final property in properties.values) {
    if (property is Map<String, Object?>) {
      _strict(property);
      if (property['items'] case final Map<String, Object?> items) {
        _strict(items);
      }
    }
  }
  for (final MapEntry(:key, :value) in properties.entries) {
    if (!required.contains(key) && value is Map<String, Object?>) {
      _nullable(value);
    }
  }
  schema['required'] = properties.keys.toList();
}

void _nullable(Map<String, Object?> schema) {
  const nullType = {'type': 'null'};
  switch (schema['type']) {
    case final String type:
      if (type != 'null') {
        schema['type'] = [type, 'null'];
      }
      return;
    case final List<Object?> types:
      if (!types.contains('null')) {
        schema['type'] = [...types, 'null'];
      }
      return;
  }
  if (schema['anyOf'] case final List<Object?> anyOf) {
    final hasNull = anyOf.any(
      (branch) =>
          branch is Map && branch.length == 1 && branch['type'] == 'null',
    );
    if (!hasNull) {
      schema['anyOf'] = [...anyOf, nullType];
    }
    return;
  }
  if (schema.containsKey(r'$ref')) {
    final reference = {...schema};
    final description = reference.remove('description');
    schema.clear();
    if (description != null) {
      schema['description'] = description;
    }
    schema['anyOf'] = [reference, nullType];
  }
}

/// [choice] as the request's `tool_choice`: `auto`, `none` and `required`
/// as they are; a function, as JSON text or a map
/// (`{"type": "function", "function": {"name": ...}}`, or the Responses
/// API's `{"type": "function", "name": ...}`), in Chat Completions' form;
/// `{"type": "auto"}` (`none`, `required`) as its type. Anything else is
/// an [ArgumentError].
///
/// Spring AI (Java): `OpenAiChatModel.toolChoice` and `parseToolChoice`.
Object? openAiToolChoice(Object? choice) {
  if (choice == null) {
    return null;
  }
  if (choice case 'auto' || 'none' || 'required') {
    return choice;
  }
  final Object? decoded;
  try {
    decoded = choice is String ? jsonDecode(choice) : choice;
  } on FormatException catch (error) {
    throw ArgumentError.value(choice, 'toolChoice', 'is not JSON: $error');
  }
  switch (decoded) {
    case {'type': final String type}
        when type == 'auto' || type == 'none' || type == 'required':
      return type;
    case {'type': 'function', 'function': {'name': final String name}} ||
        {'type': 'function', 'name': final String name}:
      return {
        'type': 'function',
        'function': {'name': name},
      };
  }
  throw ArgumentError.value(
    choice,
    'toolChoice',
    'is not auto, none, required or a function',
  );
}

/// The format of the answer [options] ask for: the JSON of their
/// `outputSchema`, else their `responseFormat`.
OpenAiResponseFormat? openAiResponseFormat(OpenAiChatOptions options) =>
    openAiFormatOf(options.outputSchema, options.responseFormat);

/// The format of an answer of [outputSchema] (its JSON schema, strict
/// when closed), else [responseFormat].
OpenAiResponseFormat? openAiFormatOf(
  Map<String, Object?>? outputSchema,
  OpenAiResponseFormat? responseFormat,
) => switch (outputSchema) {
  final schema? => OpenAiResponseFormat.jsonSchema(
    OpenAiJsonSchema(
      name: openAiOutputSchemaName,
      schema: schema,
      strict: openAiStrictSchema(schema),
    ),
  ),
  null => responseFormat,
};

/// Whether OpenAI's strict mode takes [schema]: every object in it closed
/// (`additionalProperties: false`) with all of its properties required.
/// A schema that is not is sent as not strict, which OpenAI takes.
bool openAiStrictSchema(Object? schema) => switch (schema) {
  final Map<Object?, Object?> map =>
    _closedObject(map) && map.values.every(openAiStrictSchema),
  final List<Object?> list => list.every(openAiStrictSchema),
  _ => true,
};

bool _closedObject(Map<Object?, Object?> schema) {
  final type = schema['type'];
  final isObject =
      type == 'object' || (type is List && type.contains('object'));
  if (!isObject) {
    return true;
  }
  final properties = schema['properties'];
  final required = schema['required'];
  return schema['additionalProperties'] == false &&
      (properties is! Map ||
          properties.keys.every(
            (name) => required is List && required.contains(name),
          ));
}

/// The kind of end of a Chat Completions [finishReason].
FinishReasonCategory openAiCategory(String? finishReason) =>
    switch (finishReason) {
      'stop' => FinishReasonCategory.completed,
      'length' => FinishReasonCategory.truncated,
      'tool_calls' || 'function_call' => FinishReasonCategory.toolCall,
      'content_filter' => FinishReasonCategory.filtered,
      null => FinishReasonCategory.unspecified,
      _ => FinishReasonCategory.other,
    };

/// [usage] as the starter counts it: the prompt tokens include the cached
/// ones, as OpenAI counts them; the cached ones are OpenAI's
/// `prompt_tokens_details.cached_tokens`, else DeepSeek's
/// `prompt_cache_hit_tokens`.
Usage openAiUsage(OpenAiUsage? usage) => usage == null
    ? Usage.empty
    : Usage(
        promptTokens: usage.promptTokens ?? 0,
        completionTokens: usage.completionTokens ?? 0,
        totalTokens: usage.totalTokens,
        cacheReadInputTokens:
            usage.promptTokensDetails?.cachedTokens ??
            usage.promptCacheHitTokens,
        cacheWriteInputTokens: usage.promptTokensDetails?.cacheWriteTokens,
        nativeUsage: usage,
      );

/// [completion] as a chat response, a generation per choice, with the
/// [rateLimit] of its headers. A refusal is the text of a generation of
/// the kind `filtered`. With [audioFormat] (the request asked for audio),
/// a spoken answer is a `MediaPart` of that format holding the audio's id,
/// its transcript the text when there is no other, its id and expiry in
/// the generation's metadata.
///
/// Spring AI (Java): `OpenAiChatModel.toChatResponse`.
ChatResponse openAiResponse(
  OpenAiChatCompletion completion, {
  AiRateLimit rateLimit = AiRateLimit.empty,
  OpenAiAudioFormat? audioFormat,
}) => ChatResponse(
  [
    for (final choice in completion.choices ?? const <OpenAiChoice>[])
      _generation(
        choice.message,
        choice.finishReason,
        logprobs: choice.logprobs,
        audioFormat: audioFormat,
      ),
  ],
  metadata: ChatResponseMetadata(
    id: completion.id,
    model: completion.model,
    usage: openAiUsage(completion.usage),
    rateLimit: rateLimit,
  ),
);

Generation _generation(
  OpenAiMessage message,
  String? finishReason, {
  Object? logprobs,
  OpenAiAudioFormat? audioFormat,
}) {
  final reasoning = message.reasoningContent ?? message.reasoning ?? '';
  final audio = switch (message.audio) {
    final audio? when audioFormat != null && _hasText(audio.data) => audio,
    _ => null,
  };
  var text = _textOf(message.content);
  if (audio != null && text.trim().isEmpty) {
    text = audio.transcript ?? '';
  }
  final refusal = message.refusal ?? '';
  return Generation(
    AssistantMessage([
      if (reasoning.isNotEmpty) ReasoningPart(reasoning),
      if (text.isNotEmpty)
        TextPart(text)
      else if (refusal.isNotEmpty)
        TextPart(refusal),
      for (final call in message.toolCalls ?? const <OpenAiToolCall>[])
        ToolCallPart(
          id: call.id ?? '',
          name: call.function?.name ?? '',
          arguments: call.function?.arguments ?? '',
        ),
      if (audio != null)
        MediaPart(
          Media.bytes(
            'audio/${audioFormat!.name}',
            base64Decode(audio.data!),
            id: audio.id,
          ),
        ),
    ]),
    metadata: ChatGenerationMetadata(
      finishReason: finishReason,
      category: refusal.isNotEmpty
          ? FinishReasonCategory.filtered
          : openAiCategory(finishReason),
      values: {
        if (audio != null) ...{
          openAiAudioIdKey: audio.id,
          openAiAudioExpiresAtKey: audio.expiresAt,
        },
        openAiLogprobsKey: ?logprobs,
      },
    ),
  );
}

bool _hasText(String? text) => text != null && text.trim().isNotEmpty;

// The text of an answer's content: text, or (on some compatible servers)
// text parts.
String _textOf(Object? content) => switch (content) {
  final String text => text,
  final List<Object?> parts => [
    for (final part in parts)
      if (part case {'text': final String text}) text,
  ].join(),
  _ => '',
};

/// The completion of [entity], a successful answer of [call] (such as
/// `The OpenAI chat completion`): an error the answer carries fails the
/// call as a stream's does ([openAiException]); an answer without
/// `choices` is a [NonTransientAiException] that names the call, the
/// status, the content type and the size, never the body. Choices that
/// are there and empty are the model's to read.
///
/// Spring AI (Java): `OpenAiChatModel.call`, whose SDK refuses an answer
/// without `choices`.
OpenAiChatCompletion openAiCompletion(
  ResponseEntity<OpenAiChatCompletion> entity, {
  String call = 'The OpenAI chat completion',
}) {
  final answer = SuccessfulAnswer(call, entity);
  final completion = answer.body;
  if (completion.error case final error?) {
    throw openAiException(error);
  }
  if (completion.choices == null) {
    throw answer.lacking('choices');
  }
  return completion;
}

/// The failure an [error] of the API (in a successful answer or a
/// stream) is: worth another try for a server error or a rate limit.
Exception openAiException(OpenAiError? error) {
  final kind = error?.code ?? error?.type;
  final text = '${kind ?? 'error'}: ${error?.message ?? 'no message'}';
  return switch (kind) {
    'server_error' ||
    'rate_limit_exceeded' ||
    'service_unavailable' => TransientAiException(text, cause: error),
    _ => NonTransientAiException(text, cause: error),
  };
}

/// The events of a streamed Chat Completions answer (each a chunk's JSON,
/// read with the application's `ObjectMapper`, until `[DONE]`) as chat
/// responses, each with what is new: the text and reasoning as they come,
/// a tool call's arguments in pieces and then whole when its answer ends,
/// the reason to end, and the usage of the last chunk. Each answer (`n`
/// of them) is the generation at its index.
final class OpenAiStreamDecoder
    extends StreamTransformerBase<String, ChatResponse> {
  /// The decoder reading each chunk with [mapper].
  const OpenAiStreamDecoder(this.mapper);

  /// What reads the chunks.
  final ObjectMapper mapper;

  /// A cancel of the result reaches [stream] at once.
  @override
  Stream<ChatResponse> bind(Stream<String> stream) =>
      decodeCancellable(stream, _decode);

  Stream<ChatResponse> _decode(Stream<String> stream) async* {
    String? id;
    String? model;
    final choices = <int, _Choice>{};

    // A response of the answer [index]: the generations before it empty.
    ChatResponse response(
      int index,
      List<MessagePart> parts, {
      ChatGenerationMetadata metadata = ChatGenerationMetadata.empty,
      Usage usage = Usage.empty,
    }) => ChatResponse(
      [
        for (var i = 0; i < index; i++) Generation(AssistantMessage(const [])),
        Generation(AssistantMessage(parts), metadata: metadata),
      ],
      metadata: ChatResponseMetadata(id: id, model: model, usage: usage),
    );

    ChatResponse? wholeCalls(int index) {
      final calls = choices[index]?.calls;
      if (calls == null || calls.isEmpty) {
        return null;
      }
      final whole = [
        for (final MapEntry(key: position, value: call) in calls.entries)
          ToolCallPart(
            id: call.id ?? '',
            name: call.name ?? '',
            arguments: call.arguments.toString(),
            index: position,
          ),
      ];
      calls.clear();
      return response(index, whole);
    }

    await for (final data in stream) {
      final text = data.trim();
      if (text == openAiStreamDone) {
        break;
      }
      if (text.isEmpty) {
        continue;
      }
      final chunk = mapper.readValue<OpenAiChatCompletionChunk>(text);
      if (chunk.error case final error?) {
        throw openAiException(error);
      }
      id ??= chunk.id;
      model ??= chunk.model;
      for (final choice in chunk.choices) {
        final index = choice.index ?? 0;
        final state = choices.putIfAbsent(index, _Choice.new);
        if (choice.delta case final delta?) {
          final reasoning = delta.reasoningContent ?? delta.reasoning ?? '';
          if (reasoning.isNotEmpty) {
            yield response(index, [ReasoningPart(reasoning)]);
          }
          if (delta.content case final content? when content.isNotEmpty) {
            yield response(index, [TextPart(content)]);
          }
          if (delta.refusal case final refusal? when refusal.isNotEmpty) {
            state.refused = true;
            yield response(index, [TextPart(refusal)]);
          }
          for (final piece in delta.toolCalls ?? const <OpenAiToolCall>[]) {
            final position = _indexOf(piece, state.calls);
            final call = state.calls.putIfAbsent(position, _Call.new);
            if (piece.id case final callId? when callId.isNotEmpty) {
              call.id ??= callId;
            }
            if (piece.function?.name case final name? when name.isNotEmpty) {
              call.name ??= name;
            }
            final arguments = piece.function?.arguments ?? '';
            call.arguments.write(arguments);
            yield response(index, [
              ToolCallPart(
                id: call.id ?? '',
                name: call.name ?? '',
                arguments: arguments,
                partial: true,
                index: position,
              ),
            ]);
          }
        }
        if (choice.finishReason case final reason?) {
          if (wholeCalls(index) case final whole?) {
            yield whole;
          }
          yield response(
            index,
            const [],
            metadata: ChatGenerationMetadata(
              finishReason: reason,
              category: state.refused
                  ? FinishReasonCategory.filtered
                  : openAiCategory(reason),
            ),
          );
        }
      }
      if (chunk.usage case final usage?) {
        yield response(0, const [], usage: openAiUsage(usage));
      }
    }
    // A stream that ended without a reason still gives its calls whole.
    for (final index in choices.keys.toList()) {
      if (wholeCalls(index) case final whole?) {
        yield whole;
      }
    }
  }

  // The call a piece belongs to: its index; without one (some compatible
  // servers), the call of its id, a new call for a new id, else the last.
  static int _indexOf(OpenAiToolCall piece, Map<int, _Call> calls) {
    if (piece.index case final index?) {
      return index;
    }
    final id = piece.id;
    if (id == null || id.isEmpty) {
      return calls.isEmpty ? 0 : calls.keys.last;
    }
    for (final MapEntry(:key, :value) in calls.entries) {
      if (value.id == id) {
        return key;
      }
    }
    return calls.isEmpty ? 0 : calls.keys.reduce((a, b) => a > b ? a : b) + 1;
  }
}

// What a stream knows of one answer: whether it is a refusal, its calls.
final class _Choice {
  bool refused = false;
  final Map<int, _Call> calls = {};
}

final class _Call {
  String? id;
  String? name;
  final StringBuffer arguments = StringBuffer();
}
