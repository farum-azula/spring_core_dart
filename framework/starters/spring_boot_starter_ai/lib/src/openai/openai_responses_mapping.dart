import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show ObjectMapper;
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_mapping.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_responses_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_responses_options.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show ResponseEntity;

/// The first system message's text, the request's `instructions`
/// (`null` without one), and [messages] as the input items of the
/// Responses API: each later system message as a `developer` message,
/// the user's text, images and files, the model's text (a message),
/// function calls and the items it gave back unchanged (its reasoning
/// with the encrypted content, a hosted tool's call), and the tools'
/// outputs.
///
/// Spring AI (Java): `ResponsesItemMapper.toInput`.
(String? instructions, List<OpenAiResponsesInputItem> items) openAiInput(
  List<Message> messages,
) {
  String? instructions;
  var first = true;
  final items = <OpenAiResponsesInputItem>[];
  for (final message in messages) {
    switch (message) {
      case SystemMessage(:final text):
        if (first) {
          first = false;
          instructions = text;
        } else if (text.trim().isNotEmpty) {
          items.add(
            OpenAiResponsesInputItem(
              type: 'message',
              role: 'developer',
              content: text,
            ),
          );
        }
      case UserMessage():
        items.add(
          OpenAiResponsesInputItem(
            type: 'message',
            role: 'user',
            content: _userContent(message),
          ),
        );
      case AssistantMessage():
        items.addAll(_assistantItems(message));
      case ToolResponseMessage():
        for (final result in message.responses) {
          items.add(
            OpenAiResponsesInputItem(
              type: 'function_call_output',
              callId: result.id,
              output: result.hasMedia
                  ? _toolOutputContent(result)
                  : result.result,
            ),
          );
        }
    }
  }
  return (instructions, items);
}

// A message of only text as its text; else each part in order: text,
// an image, a file (a PDF, ...) by its address or as a `data:` URL. Audio
// is refused: the Responses API takes none.
Object _userContent(UserMessage message) {
  if (message.parts.every((part) => part is TextPart)) {
    return message.text;
  }
  return [
    for (final part in message.parts)
      ?switch (part) {
        TextPart(:final text) when text.isNotEmpty =>
          OpenAiResponsesContent.inputText(text),
        MediaPart(:final media) => _inputContent(media),
        _ => null,
      },
  ];
}

// A result with files as the function_call_output's parts, in order:
// its text, its images and files.
List<OpenAiResponsesContent> _toolOutputContent(ToolResultPart result) => [
  for (final part in result.content)
    ?switch (part) {
      TextPart(:final text) when text.isNotEmpty =>
        OpenAiResponsesContent.inputText(text),
      MediaPart(:final media) => _inputContent(media),
      _ => null,
    },
];

OpenAiResponsesContent _inputContent(Media media) {
  if (media.isImage) {
    return OpenAiResponsesContent.inputImage(openAiImageUrl(media));
  }
  if (media.mimeType.startsWith('audio/')) {
    throw ArgumentError.value(
      media,
      'media',
      'The Responses API takes no audio: use the Chat Completions API '
          '(spring.ai.openai.chat.api: chat-completions)',
    );
  }
  return switch (media) {
    Media(:final uri?) when uri.isScheme('http') || uri.isScheme('https') =>
      OpenAiResponsesContent.inputFileUrl('$uri'),
    Media(:final bytes?) => OpenAiResponsesContent.inputFile(
      'data:${media.mimeType};base64,${base64Encode(bytes)}',
      openAiFilename(media),
    ),
    Media(:final uri?) => OpenAiResponsesContent.inputFile(
      '$uri',
      openAiFilename(media),
    ),
    _ => throw ArgumentError.value(media, 'media', 'has neither bytes nor uri'),
  };
}

// The model's parts in order: consecutive text as one message, each call,
// reasoning and hosted item as its own item.
List<OpenAiResponsesInputItem> _assistantItems(AssistantMessage message) {
  final items = <OpenAiResponsesInputItem>[];
  final text = StringBuffer();
  void flushText() {
    if (text.toString().trim().isNotEmpty) {
      items.add(
        OpenAiResponsesInputItem(
          type: 'message',
          role: 'assistant',
          content: text.toString(),
        ),
      );
    }
    text.clear();
  }

  for (final part in message.parts) {
    if (part is TextPart) {
      text.write(part.text);
      continue;
    }
    if (part is ToolResultPart) {
      throw ArgumentError.value(
        message,
        'message',
        'has a tool result: it belongs in a tool response message',
      );
    }
    final item = switch (part) {
      ToolCallPart(partial: false) => OpenAiResponsesInputItem(
        type: 'function_call',
        id: switch (part.payload) {
          OpaquePayload(
            provider: openAiProvider,
            value: {'id': final String id},
          ) =>
            id,
          _ => null,
        },
        callId: part.id,
        name: part.name,
        arguments: part.arguments,
      ),
      ReasoningPart(
        payload: OpaquePayload(
          provider: openAiProvider,
          :final Map<String, Object?> value,
        ),
      ) ||
      UnknownPart(
        payload: OpaquePayload(
          provider: openAiProvider,
          :final Map<String, Object?> value,
        ),
      ) => _rawItem(value),
      // Reasoning of another provider, files: not sent to OpenAI.
      _ => null,
    };
    if (item != null) {
      flushText();
      items.add(item);
    }
  }
  flushText();
  return items;
}

OpenAiResponsesInputItem _rawItem(Map<String, Object?> value) =>
    OpenAiResponsesInputItem(
      type: value['type']! as String,
      extra: {
        for (final MapEntry(:key, value: v) in value.entries)
          if (key != 'type') key: v,
      },
    );

/// The item as its JSON properties, for an item that goes back as it came
/// (reasoning, a hosted tool's call).
Map<String, Object?> _rawOf(OpenAiResponsesOutputItem item) => {
  'type': item.type,
  'id': ?item.id,
  'status': ?item.status,
  'role': ?item.role,
  if (item.content case final content?)
    'content': [for (final part in content) _rawPart(part)],
  // The API requires a reasoning item's summary, empty or not.
  if (item.summary != null || item.type == 'reasoning')
    'summary': [
      for (final part in item.summary ?? const <OpenAiResponsesContent>[])
        _rawPart(part),
    ],
  'encrypted_content': ?item.encryptedContent,
  'call_id': ?item.callId,
  'name': ?item.name,
  'arguments': ?item.arguments,
  ...item.extra,
};

Map<String, Object?> _rawPart(OpenAiResponsesContent part) => {
  'type': part.type,
  'text': ?part.text,
  'refusal': ?part.refusal,
  'image_url': ?part.imageUrl,
  'detail': ?part.detail,
  ...part.extra,
};

/// [tools] as the Responses API's function tools, [strict] or not (sent
/// as `false` unless `true`; strict, each schema made as strict mode
/// demands, [openAiStrictToolSchema], as for Chat Completions), then the
/// JSON of [hosted]; `null` for none.
///
/// Spring AI (Java): `ResponsesRequestBuilder.tools`.
List<Object>? openAiResponsesTools(
  List<ToolCallback> tools, {
  bool? strict,
  List<HostedTool>? hosted,
}) {
  final all = <Object>[
    for (final tool in tools)
      OpenAiResponsesTool(
        name: tool.definition.name,
        description: tool.definition.description,
        parameters: strict ?? false
            ? openAiStrictToolSchema(tool.definition.inputSchema)
            : tool.definition.inputSchema,
        strict: strict ?? false,
      ),
    for (final tool in hosted ?? const <HostedTool>[]) tool.toJson(),
  ];
  return all.isEmpty ? null : all;
}

/// [choice] as the request's `tool_choice`: `auto`, `none` and `required`
/// as they are; a function (`{"type": "function", "name": ...}`, or its
/// Chat Completions form with a `function`) or a hosted tool
/// (`{"type": "web_search"}`), as JSON text or a map. Anything else is an
/// [ArgumentError].
///
/// Spring AI (Java): `ResponsesRequestBuilder.applyToolChoice`.
Object? openAiResponsesToolChoice(Object? choice) {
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
  if (decoded case {'type': final String type}) {
    if (type != 'function') {
      return {'type': type};
    }
    final name = switch (decoded) {
      {'name': final String name} => name,
      {'function': {'name': final String name}} => name,
      _ => null,
    };
    if (name != null) {
      return {'type': 'function', 'name': name};
    }
  }
  throw ArgumentError.value(
    choice,
    'toolChoice',
    'is not auto, none, required, a function or a hosted tool',
  );
}

/// The text of the answer [options] ask for: its format (the JSON of
/// their `outputSchema`, else their `responseFormat`) and its verbosity;
/// `null` for neither.
OpenAiResponsesText? openAiResponsesText(OpenAiResponsesChatOptions options) {
  final format = openAiFormatOf(options.outputSchema, options.responseFormat);
  if (format == null && options.verbosity == null) {
    return null;
  }
  return OpenAiResponsesText(
    verbosity: options.verbosity,
    format: format == null
        ? null
        : OpenAiResponsesFormat(
            type: format.type,
            name: format.jsonSchema?.name,
            schema: format.jsonSchema?.schema,
            strict: format.jsonSchema?.strict,
            description: format.jsonSchema?.description,
          ),
  );
}

/// The parts of an answer's [item]: a message's text (a refusal as text),
/// a function call, the reasoning (its summary as text, the item kept to
/// go back unchanged), or an item of another kind kept as an
/// `UnknownPart`.
List<MessagePart> openAiResponsesParts(OpenAiResponsesOutputItem item) =>
    switch (item.type) {
      'message' => [
        for (final part in item.content ?? const <OpenAiResponsesContent>[])
          if (part.text ?? part.refusal case final text?) TextPart(text),
      ],
      'function_call' => [_wholeCall(item)],
      'reasoning' => [
        ReasoningPart(
          _reasoningText(item),
          payload: OpaquePayload(openAiProvider, _rawOf(item)),
        ),
      ],
      final type => [
        UnknownPart(type, OpaquePayload(openAiProvider, _rawOf(item))),
      ],
    };

ToolCallPart _wholeCall(OpenAiResponsesOutputItem item, {int? index}) =>
    ToolCallPart(
      id: item.callId ?? '',
      name: item.name ?? '',
      arguments: item.arguments ?? '',
      index: index,
      payload: item.id == null
          ? null
          : OpaquePayload(openAiProvider, {'id': item.id}),
    );

String _reasoningText(OpenAiResponsesOutputItem item) {
  final summary = [
    for (final part in item.summary ?? const <OpenAiResponsesContent>[])
      ?part.text,
  ];
  if (summary.isNotEmpty) {
    return summary.join('\n\n');
  }
  return [
    for (final part in item.content ?? const <OpenAiResponsesContent>[])
      ?part.text,
  ].join();
}

bool _refused(OpenAiResponsesOutputItem item) =>
    item.content?.any((part) => part.type == 'refusal') ?? false;

/// Why [response] ended: its status (an incomplete answer's reason), of
/// the kind `toolCall` when it [called] a function and `filtered` when it
/// [refused].
ChatGenerationMetadata openAiResponsesEnd(
  OpenAiResponse response, {
  required bool called,
  required bool refused,
}) {
  final reason = response.incompleteDetails?.reason;
  return ChatGenerationMetadata(
    finishReason: reason ?? response.status,
    category: switch (response.status) {
      _ when refused => FinishReasonCategory.filtered,
      'completed' when called => FinishReasonCategory.toolCall,
      'completed' => FinishReasonCategory.completed,
      'incomplete' => switch (reason) {
        'max_output_tokens' => FinishReasonCategory.truncated,
        'content_filter' => FinishReasonCategory.filtered,
        _ => FinishReasonCategory.other,
      },
      null => FinishReasonCategory.unspecified,
      _ => FinishReasonCategory.other,
    },
  );
}

/// [usage] as the starter counts it: the input tokens include the cached
/// ones, as OpenAI counts them.
Usage openAiResponsesUsage(OpenAiResponsesUsage? usage) => usage == null
    ? Usage.empty
    : Usage(
        promptTokens: usage.inputTokens ?? 0,
        completionTokens: usage.outputTokens ?? 0,
        totalTokens: usage.totalTokens,
        cacheReadInputTokens: usage.inputTokensDetails?.cachedTokens,
        cacheWriteInputTokens: usage.inputTokensDetails?.cacheWriteTokens,
        nativeUsage: usage,
      );

/// The answer of [entity], a successful answer of the Responses API: a
/// `failed` one, or one that carries an `error`, throws its error
/// ([openAiException]); one without `output` is a
/// [NonTransientAiException] that names the call, the status, the content
/// type and the size, never the body. Output that is there and empty is
/// the model's to read.
///
/// Spring AI (Java): `OpenAiResponsesChatModel.call` (a `failed` answer is
/// its `OpenAiResponsesException`), whose SDK refuses an answer without
/// `output`.
OpenAiResponse openAiResponsesAnswer(ResponseEntity<OpenAiResponse> entity) {
  final answer = SuccessfulAnswer('The OpenAI response', entity);
  final response = answer.body;
  if (response.error != null || response.status == 'failed') {
    throw openAiException(response.error);
  }
  if (response.output == null) {
    throw answer.lacking('output');
  }
  return response;
}

/// [response] as a chat response: one generation of its output items.
///
/// Spring AI (Java): `ResponsesItemMapper.toGeneration`.
ChatResponse openAiResponsesResponse(OpenAiResponse response) {
  final output = response.output ?? const <OpenAiResponsesOutputItem>[];
  return ChatResponse(
    [
      Generation(
        AssistantMessage([
          for (final item in output) ...openAiResponsesParts(item),
        ]),
        metadata: openAiResponsesEnd(
          response,
          called: output.any((item) => item.type == 'function_call'),
          refused: output.any(_refused),
        ),
      ),
    ],
    metadata: ChatResponseMetadata(
      id: response.id,
      model: response.model,
      usage: openAiResponsesUsage(response.usage),
    ),
  );
}

/// The events of a streamed Responses answer (each an event's JSON, read
/// with the application's `ObjectMapper`) as chat responses, each with
/// what is new: the text and the reasoning summary as they come, a
/// function call's arguments in pieces and then whole, each reasoning
/// item whole (to go back unchanged), and at the end the reason and the
/// usage. An `error` or `response.failed` event fails the stream.
final class OpenAiResponsesStreamDecoder
    extends StreamTransformerBase<String, ChatResponse> {
  /// The decoder reading each event with [mapper].
  const OpenAiResponsesStreamDecoder(this.mapper);

  /// What reads the events.
  final ObjectMapper mapper;

  /// A cancel of the result reaches [stream] at once.
  @override
  Stream<ChatResponse> bind(Stream<String> stream) =>
      decodeCancellable(stream, _decode);

  Stream<ChatResponse> _decode(Stream<String> stream) async* {
    String? id;
    String? model;
    var called = false;
    var refused = false;
    final calls = <int, OpenAiResponsesOutputItem>{};
    final summaries = <String, int>{};

    ChatResponse parts(List<MessagePart> parts) => ChatResponse(
      [Generation(AssistantMessage(parts))],
      metadata: ChatResponseMetadata(id: id, model: model),
    );

    await for (final data in stream) {
      final text = data.trim();
      if (text == openAiStreamDone) {
        break;
      }
      if (text.isEmpty) {
        continue;
      }
      final event = mapper.readValue<OpenAiResponsesStreamEvent>(text);
      final index = event.outputIndex ?? 0;
      final delta = event.delta is String ? event.delta! as String : '';
      switch (event.type) {
        case 'response.created' || 'response.in_progress':
          id ??= event.response?.id;
          model ??= event.response?.model;
        case 'response.output_item.added'
            when event.item?.type == 'function_call':
          final item = event.item!;
          calls[index] = item;
          yield parts([
            ToolCallPart(
              id: item.callId ?? '',
              name: item.name ?? '',
              arguments: item.arguments ?? '',
              partial: true,
              index: index,
            ),
          ]);
        case 'response.output_text.delta' when delta.isNotEmpty:
          yield parts([TextPart(delta)]);
        case 'response.refusal.delta' when delta.isNotEmpty:
          refused = true;
          yield parts([TextPart(delta)]);
        case 'response.reasoning_summary_text.delta' ||
                'response.reasoning_text.delta'
            when delta.isNotEmpty:
          final item = event.itemId ?? '';
          final summary = event.summaryIndex ?? 0;
          final next =
              summaries.containsKey(item) && summaries[item] != summary;
          summaries[item] = summary;
          yield parts([ReasoningPart(next ? '\n\n$delta' : delta)]);
        case 'response.function_call_arguments.delta':
          final call = calls[index];
          yield parts([
            ToolCallPart(
              id: call?.callId ?? '',
              name: call?.name ?? '',
              arguments: delta,
              partial: true,
              index: index,
            ),
          ]);
        case 'response.function_call_arguments.done':
          if (calls.remove(index) case final call?) {
            called = true;
            yield parts([
              _wholeCall(
                OpenAiResponsesOutputItem(
                  type: 'function_call',
                  id: call.id ?? event.itemId,
                  callId: call.callId,
                  name: call.name,
                  arguments: event.arguments,
                ),
                index: index,
              ),
            ]);
          }
        case 'response.output_item.done':
          final item = event.item;
          switch (item?.type) {
            case null || 'message':
              break;
            case 'function_call':
              // A server that sent no `function_call_arguments.done`.
              if (calls.remove(index) != null) {
                called = true;
                yield parts([_wholeCall(item!, index: index)]);
              }
            case 'reasoning':
              yield parts([
                ReasoningPart(
                  summaries.containsKey(item!.id ?? '')
                      ? ''
                      : _reasoningText(item),
                  payload: OpaquePayload(openAiProvider, _rawOf(item)),
                ),
              ]);
            default:
              yield parts(openAiResponsesParts(item!));
          }
        case 'response.completed' || 'response.incomplete':
          final response = event.response ?? const OpenAiResponse();
          yield ChatResponse(
            [
              Generation(
                AssistantMessage(const []),
                metadata: openAiResponsesEnd(
                  response,
                  called: called,
                  refused: refused,
                ),
              ),
            ],
            metadata: ChatResponseMetadata(
              id: id ?? response.id,
              model: model ?? response.model,
              usage: openAiResponsesUsage(response.usage),
            ),
          );
        case 'response.failed':
          throw openAiException(event.response?.error);
        case 'error':
          throw openAiException(
            OpenAiError(code: event.code, message: event.message),
          );
      }
    }
  }
}
