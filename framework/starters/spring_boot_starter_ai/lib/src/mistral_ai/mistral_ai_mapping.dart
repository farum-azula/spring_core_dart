import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show ObjectMapper;
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_chat_options.dart';
import 'package:spring_boot_starter_ai/src/mistral_ai/mistral_ai_messages.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show ResponseEntity;

/// The name of Mistral AI's data in an `OpaquePayload`.
const mistralAiProvider = 'mistral';

/// The name of the schema of `MistralAiChatOptions.outputSchema` (Spring
/// AI's).
const mistralAiOutputSchemaName = 'custom_schema';

/// The data that ends a streamed answer.
const mistralAiStreamDone = '[DONE]';

/// [messages] as Mistral AI's messages: the system messages in their
/// place, user text with its images and documents as chunks, the model's
/// text, its thinking (Mistral's own, with its signature) and its tool
/// calls, chunks of a kind this version does not know as they came, and
/// one message per tool result with the tool's name and the call's id.
/// Reasoning of another provider is not sent.
List<MistralAiMessage> mistralAiMessages(List<Message> messages) => [
  for (final message in messages)
    ...switch (message) {
      SystemMessage(:final text) => [
        if (text.isNotEmpty) MistralAiMessage(role: 'system', content: text),
      ],
      UserMessage() => [
        MistralAiMessage(role: 'user', content: _userContent(message)),
      ],
      AssistantMessage() => [?_assistantMessage(message)],
      ToolResponseMessage() => [
        for (final result in message.responses)
          MistralAiMessage(
            role: 'tool',
            content: result.result,
            name: result.name,
            toolCallId: result.id,
          ),
      ],
    },
];

Object _userContent(UserMessage message) {
  if (!message.parts.any((part) => part is MediaPart)) {
    return message.text;
  }
  return [
    for (final part in message.parts)
      ?switch (part) {
        TextPart(:final text) when text.isNotEmpty => {
          'type': 'text',
          'text': text,
        },
        MediaPart(:final media) => mistralAiMediaChunk(media),
        _ => null,
      },
  ];
}

/// The chunk of [media]: an `image_url` (its address, or its bytes as a
/// `data:` URL), or a `document_url` for another file at an address.
Map<String, Object?> mistralAiMediaChunk(Media media) {
  if (media.isImage) {
    final url = switch (media) {
      Media(:final bytes?) =>
        'data:${media.mimeType};base64,${base64Encode(bytes)}',
      Media(:final uri?) => '$uri',
      _ => throw ArgumentError.value(
        media,
        'media',
        'has neither bytes nor uri',
      ),
    };
    return {
      'type': 'image_url',
      'image_url': {'url': url},
    };
  }
  if (media.uri case final uri?) {
    return {
      'type': 'document_url',
      'document_url': '$uri',
      'document_name': ?media.name,
    };
  }
  throw ArgumentError.value(
    media,
    'media',
    'Mistral AI takes a document by its address, not its bytes',
  );
}

MistralAiMessage? _assistantMessage(AssistantMessage message) {
  final chunks = <Map<String, Object?>>[];
  var textOnly = true;
  for (final part in message.parts) {
    switch (part) {
      case TextPart(:final text) when text.isNotEmpty:
        chunks.add({'type': 'text', 'text': text});
      case ReasoningPart(
        :final text,
        payload: OpaquePayload(
          provider: mistralAiProvider,
          :final Map<String, Object?> value,
        ),
      ):
        textOnly = false;
        chunks.add({
          'type': 'thinking',
          'thinking': [
            if (text.isNotEmpty) {'type': 'text', 'text': text},
          ],
          'signature': ?value['signature'],
        });
      case UnknownPart(
        payload: OpaquePayload(
          provider: mistralAiProvider,
          :final Map<String, Object?> value,
        ),
      ):
        textOnly = false;
        chunks.add(value);
      default:
        break;
    }
  }
  final calls = message.toolCalls;
  final text = message.text;
  if (chunks.isEmpty && calls.isEmpty) {
    return null;
  }
  return MistralAiMessage(
    role: 'assistant',
    content: textOnly ? (text.isEmpty ? null : text) : chunks,
    toolCalls: calls.isEmpty
        ? null
        : [
            for (final call in calls)
              MistralAiToolCall(
                id: call.id,
                type: 'function',
                function: MistralAiFunctionCall(
                  name: call.name,
                  arguments: call.arguments,
                ),
              ),
          ],
  );
}

/// [tools] as Mistral AI's tools, or `null` for none.
List<MistralAiTool>? mistralAiTools(List<ToolCallback> tools) => tools.isEmpty
    ? null
    : [
        for (final tool in tools)
          MistralAiTool(
            function: MistralAiFunction(
              name: tool.definition.name,
              description: tool.definition.description,
              parameters: tool.definition.inputSchema,
            ),
          ),
      ];

/// The format of the answer [options] ask for: the JSON of their
/// `outputSchema` (strict), else their `responseFormat`.
MistralAiResponseFormat? mistralAiResponseFormat(
  MistralAiChatOptions options,
) => switch (options.outputSchema) {
  final schema? => MistralAiResponseFormat.jsonSchema(
    MistralAiJsonSchema(
      name: mistralAiOutputSchemaName,
      schema: schema,
      strict: true,
    ),
  ),
  null => options.responseFormat,
};

/// The kind of end of [finishReason].
FinishReasonCategory mistralAiCategory(String? finishReason) =>
    switch (finishReason) {
      'stop' => FinishReasonCategory.completed,
      'length' || 'model_length' => FinishReasonCategory.truncated,
      'tool_calls' => FinishReasonCategory.toolCall,
      null => FinishReasonCategory.unspecified,
      _ => FinishReasonCategory.other,
    };

/// [usage] as the starter counts it: the prompt tokens include the cached
/// ones.
Usage mistralAiUsage(MistralAiUsage? usage) => usage == null
    ? Usage.empty
    : Usage(
        promptTokens: usage.promptTokens ?? 0,
        completionTokens: usage.completionTokens ?? 0,
        totalTokens: usage.totalTokens,
        cacheReadInputTokens: usage.promptTokensDetails?.cachedTokens,
        nativeUsage: usage,
      );

/// The text of a `thinking` chunk: its `text` chunks joined.
String mistralAiThinkingText(Map<Object?, Object?> chunk) => [
  for (final inner in chunk['thinking'] as List? ?? const [])
    if (inner case {'type': 'text', 'text': final String text}) text,
].join();

/// The part of [chunk], one chunk of an answer's content: text, Mistral's
/// thinking (its signature kept), or a chunk of another kind as it came.
MessagePart? mistralAiPart(Object? chunk) {
  if (chunk is! Map<Object?, Object?>) {
    return null;
  }
  return switch (chunk['type']) {
    'text' => switch (chunk['text']) {
      final String text when text.isNotEmpty => TextPart(text),
      _ => null,
    },
    'thinking' => ReasoningPart(
      mistralAiThinkingText(chunk),
      payload: OpaquePayload(mistralAiProvider, {
        'signature': ?chunk['signature'],
      }),
    ),
    final String type => UnknownPart(
      type,
      OpaquePayload(mistralAiProvider, chunk.cast<String, Object?>()),
    ),
    _ => null,
  };
}

/// The arguments of [function] as JSON text.
String mistralAiArguments(MistralAiFunctionCall? function) =>
    switch (function?.arguments) {
      final String text => text,
      null => '',
      final other => jsonEncode(other),
    };

/// The completion of [entity], a successful answer of the chat API: an
/// error the answer carries fails the call ([mistralAiException]); an
/// answer without `choices` is a [NonTransientAiException] that names the
/// call, the status, the content type and the size, never the body.
/// Choices that are there and empty are the model's to read.
MistralAiChatCompletion mistralAiCompletion(
  ResponseEntity<MistralAiChatCompletion> entity,
) {
  final answer = SuccessfulAnswer('The Mistral AI chat completion', entity);
  final completion = answer.body;
  if (completion.error case final error?) {
    throw mistralAiException(error);
  }
  if (completion.choices == null) {
    throw answer.lacking('choices');
  }
  return completion;
}

/// The failure an [error] in a successful answer or a streamed chunk is:
/// a [NonTransientAiException] of its code (or type) and message.
NonTransientAiException mistralAiException(MistralAiError error) =>
    NonTransientAiException(
      '${error.code ?? error.type ?? 'error'}: '
      '${error.message ?? 'no message'}',
      cause: error,
    );

/// [completion] as a chat response, a generation per choice.
ChatResponse mistralAiResponse(MistralAiChatCompletion completion) =>
    ChatResponse(
      [
        for (final choice in completion.choices ?? const <MistralAiChoice>[])
          Generation(
            AssistantMessage([
              ...switch (choice.message?.content) {
                final String text when text.isNotEmpty => [TextPart(text)],
                final List<Object?> chunks => [
                  for (final chunk in chunks) ?mistralAiPart(chunk),
                ],
                _ => const <MessagePart>[],
              },
              for (final call
                  in choice.message?.toolCalls ?? const <MistralAiToolCall>[])
                ToolCallPart(
                  id: call.id ?? '',
                  name: call.function?.name ?? '',
                  arguments: mistralAiArguments(call.function),
                ),
            ]),
            metadata: ChatGenerationMetadata(
              finishReason: choice.finishReason,
              category: mistralAiCategory(choice.finishReason),
            ),
          ),
      ],
      metadata: ChatResponseMetadata(
        id: completion.id,
        model: completion.model,
        usage: mistralAiUsage(completion.usage),
        values: {'created': ?completion.created},
      ),
    );

/// The events of a streamed answer (each a chunk's JSON, read with the
/// application's `ObjectMapper`, until `[DONE]`) as chat responses, each
/// with what is new: the thinking and the text as they come (a thinking
/// block closed by a part with Mistral's payload, its signature when it
/// has one), a tool call's arguments in pieces and then whole when the
/// answer ends, the reason to end, and the usage of the last chunk. A
/// chunk's `error` fails the stream ([mistralAiException]).
final class MistralAiStreamDecoder
    extends StreamTransformerBase<String, ChatResponse> {
  /// The decoder reading each chunk with [mapper].
  const MistralAiStreamDecoder(this.mapper);

  /// What reads the chunks.
  final ObjectMapper mapper;

  /// A cancel of the result reaches [stream] at once.
  @override
  Stream<ChatResponse> bind(Stream<String> stream) =>
      decodeCancellable(stream, _decode);

  Stream<ChatResponse> _decode(Stream<String> stream) async* {
    String? id;
    String? model;
    var thinking = false;
    final calls = <int, _Call>{};

    ChatResponse response(
      List<MessagePart> parts, {
      ChatGenerationMetadata metadata = ChatGenerationMetadata.empty,
      Usage usage = Usage.empty,
    }) => ChatResponse(
      [Generation(AssistantMessage(parts), metadata: metadata)],
      metadata: ChatResponseMetadata(id: id, model: model, usage: usage),
    );

    ChatResponse? closeThinking([Object? signature]) {
      if (!thinking && signature == null) {
        return null;
      }
      thinking = false;
      return response([
        ReasoningPart(
          '',
          payload: OpaquePayload(mistralAiProvider, {
            'signature': ?signature,
          }),
        ),
      ]);
    }

    ChatResponse? wholeCalls() {
      if (calls.isEmpty) {
        return null;
      }
      final whole = [
        for (final MapEntry(key: index, value: call) in calls.entries)
          ToolCallPart(
            id: call.id ?? '',
            name: call.name ?? '',
            arguments: call.arguments.toString(),
            index: index,
          ),
      ];
      calls.clear();
      return response(whole);
    }

    await for (final data in stream) {
      final text = data.trim();
      if (text == mistralAiStreamDone) {
        break;
      }
      if (text.isEmpty) {
        continue;
      }
      final chunk = mapper.readValue<MistralAiChatCompletionChunk>(text);
      if (chunk.error case final error?) {
        throw mistralAiException(error);
      }
      id ??= chunk.id;
      model ??= chunk.model;
      if (chunk.choices.firstOrNull case final choice?) {
        final delta = choice.delta;
        final content = delta?.content;
        final pieces = switch (content) {
          final String text => [
            if (text.isNotEmpty) {'type': 'text', 'text': text},
          ],
          final List<Object?> chunks => chunks,
          _ => const <Object?>[],
        };
        for (final piece in pieces) {
          if (piece
              case {'type': 'thinking'} && final Map<Object?, Object?> t) {
            thinking = true;
            final reasoning = mistralAiThinkingText(t);
            if (reasoning.isNotEmpty) {
              yield response([ReasoningPart(reasoning)]);
            }
            if (t['signature'] case final signature?) {
              yield closeThinking(signature)!;
            }
            continue;
          }
          if (closeThinking() case final closed?) {
            yield closed;
          }
          if (piece case {'type': 'text', 'text': final String text}) {
            if (text.isNotEmpty) {
              yield response([TextPart(text)]);
            }
          } else if (mistralAiPart(piece) case final part?) {
            yield response([part]);
          }
        }
        for (final piece in delta?.toolCalls ?? const <MistralAiToolCall>[]) {
          if (closeThinking() case final closed?) {
            yield closed;
          }
          final index = _indexOf(piece, calls);
          final call = calls.putIfAbsent(index, _Call.new);
          if (piece.id case final callId? when callId.isNotEmpty) {
            call.id ??= callId;
          }
          if (piece.function?.name case final name? when name.isNotEmpty) {
            call.name ??= name;
          }
          final arguments = mistralAiArguments(piece.function);
          call.arguments.write(arguments);
          yield response([
            ToolCallPart(
              id: call.id ?? '',
              name: call.name ?? '',
              arguments: arguments,
              partial: true,
              index: index,
            ),
          ]);
        }
        if (choice.finishReason case final reason?) {
          if (closeThinking() case final closed?) {
            yield closed;
          }
          if (wholeCalls() case final whole?) {
            yield whole;
          }
          yield response(
            const [],
            metadata: ChatGenerationMetadata(
              finishReason: reason,
              category: mistralAiCategory(reason),
            ),
          );
        }
      }
      if (chunk.usage case final usage?) {
        yield response(const [], usage: mistralAiUsage(usage));
      }
    }
    if (closeThinking() case final closed?) {
      yield closed;
    }
    if (wholeCalls() case final whole?) {
      yield whole;
    }
  }

  // The call a piece belongs to: the call of its id; a new call for a new
  // id, at its index when that is free (Mistral's index defaults to 0, so
  // two calls may share it); without an id, the call at its index, else
  // the last.
  static int _indexOf(MistralAiToolCall piece, Map<int, _Call> calls) {
    final id = piece.id;
    final index = piece.index;
    if (id == null || id.isEmpty) {
      return index ?? (calls.isEmpty ? 0 : calls.keys.last);
    }
    for (final MapEntry(:key, :value) in calls.entries) {
      if (value.id == id) {
        return key;
      }
    }
    if (calls.isEmpty) {
      return index ?? 0;
    }
    if (index != null && calls[index]?.id == null) {
      return index;
    }
    return calls.keys.reduce((a, b) => a > b ? a : b) + 1;
  }
}

final class _Call {
  String? id;
  String? name;
  final StringBuffer arguments = StringBuffer();
}
