import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart' show ObjectMapper;
import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/tool_call_arguments.dart';
import 'package:spring_boot_starter_ai/src/chat/model/cancellable_streams.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/model/successful_answer.dart';
import 'package:spring_boot_starter_ai/src/ollama/ollama_messages.dart';
import 'package:spring_boot_starter_ai/src/retry/ai_exceptions.dart';
import 'package:spring_boot_starter_ai/src/tool/tool_callback.dart';
import 'package:spring_boot_starter_restclient/spring_boot_starter_restclient.dart'
    show ResponseEntity;

/// [messages] as Ollama's messages: the system messages in their place,
/// user text with its images (base64), the model's text, its thinking
/// (the reasoning parts without a provider's payload, joined by a line
/// break, as Ollama has one `thinking` field) and its tool calls, and one
/// message per tool result with the tool's name and the call's id.
List<OllamaMessage> ollamaMessages(List<Message> messages) => [
  for (final message in messages)
    ...switch (message) {
      SystemMessage(:final text) => [
        OllamaMessage(role: 'system', content: text),
      ],
      UserMessage() => [
        OllamaMessage(
          role: 'user',
          content: message.text,
          images: message.media.isEmpty
              ? null
              : [for (final media in message.media) ollamaImage(media)],
        ),
      ],
      AssistantMessage() => [_assistantMessage(message)],
      ToolResponseMessage() => [
        for (final result in message.responses)
          OllamaMessage(
            role: 'tool',
            content: result.result,
            toolName: result.name,
            toolCallId: result.id.isEmpty ? null : result.id,
          ),
      ],
    },
];

/// The image [media] as Ollama takes it: its bytes in base64. Ollama
/// fetches no address and reads no other file.
String ollamaImage(Media media) {
  if (!media.isImage) {
    throw ArgumentError.value(
      media,
      'media',
      'Ollama takes images in a message, not ${media.mimeType}',
    );
  }
  if (media.bytes case final bytes?) {
    return base64Encode(bytes);
  }
  throw ArgumentError.value(
    media,
    'media',
    'Ollama takes the bytes of an image, not its address',
  );
}

OllamaMessage _assistantMessage(AssistantMessage message) {
  final thinking = [
    for (final part in message.parts)
      if (part
          case ReasoningPart(
            :final text,
            payload: null,
          )
          when text.isNotEmpty)
        text,
  ].join('\n');
  final calls = message.toolCalls;
  return OllamaMessage(
    role: 'assistant',
    content: message.text,
    thinking: thinking.isEmpty ? null : thinking,
    toolCalls: calls.isEmpty
        ? null
        : [
            for (final call in calls)
              OllamaToolCall(
                id: call.id.isEmpty ? null : call.id,
                function: OllamaToolCallFunction(
                  name: call.name,
                  arguments: toolCallArgumentsObject(call.arguments),
                ),
              ),
          ],
  );
}

/// [tools] as Ollama's tools, or `null` for none.
List<OllamaTool>? ollamaTools(List<ToolCallback> tools) => tools.isEmpty
    ? null
    : [
        for (final tool in tools)
          OllamaTool(
            function: OllamaFunction(
              name: tool.definition.name,
              description: tool.definition.description,
              parameters: tool.definition.inputSchema,
            ),
          ),
      ];

/// The kind of end of [doneReason]: `stop` is a tool call when the
/// answer has calls (Ollama has no reason of its own for it).
FinishReasonCategory ollamaCategory(
  String? doneReason, {
  required bool hasToolCalls,
}) => switch (doneReason) {
  null || '' => FinishReasonCategory.unspecified,
  'stop' when hasToolCalls => FinishReasonCategory.toolCall,
  'stop' => FinishReasonCategory.completed,
  'length' => FinishReasonCategory.truncated,
  _ => FinishReasonCategory.other,
};

/// The usage of [response]: the prompt's tokens (the cached ones among
/// them) and the answer's.
Usage ollamaUsage(OllamaChatResponse response) =>
    response.promptEvalCount == null && response.evalCount == null
    ? Usage.empty
    : Usage(
        promptTokens: response.promptEvalCount ?? 0,
        completionTokens: response.evalCount ?? 0,
        cacheReadInputTokens: response.promptEvalCachedCount,
        nativeUsage: response,
      );

/// The times Ollama counts of [response], as Spring AI names them in the
/// response's metadata: `created-at` and the `*-duration`s.
Map<String, Object?> ollamaMetadataValues(OllamaChatResponse response) {
  Duration? of(int? nanoseconds) =>
      nanoseconds == null ? null : Duration(microseconds: nanoseconds ~/ 1000);
  return {
    'created-at': ?response.createdAt,
    'total-duration': ?of(response.totalDuration),
    'load-duration': ?of(response.loadDuration),
    'prompt-eval-duration': ?of(response.promptEvalDuration),
    'eval-duration': ?of(response.evalDuration),
  };
}

/// The parts of [message]: its thinking, its text and its calls (each
/// whole, at [firstIndex] on when given).
List<MessagePart> ollamaParts(OllamaMessage? message, {int? firstIndex}) {
  if (message == null) {
    return const [];
  }
  final calls = message.toolCalls ?? const <OllamaToolCall>[];
  return [
    if (message.thinking case final thinking? when thinking.isNotEmpty)
      ReasoningPart(thinking),
    if (message.content case final content? when content.isNotEmpty)
      TextPart(content),
    for (final (offset, call) in calls.indexed)
      ToolCallPart(
        id: call.id ?? '',
        name: call.function.name,
        arguments: jsonEncode(call.function.arguments),
        index: firstIndex == null ? null : firstIndex + offset,
      ),
  ];
}

/// The answer of [entity], a successful answer of `/api/chat`: an
/// `error` it carries fails the call as a streamed line's does
/// ([ollamaException]); an answer without `message` is a
/// [NonTransientAiException] that names the call, the status, the content
/// type and the size, never the body.
OllamaChatResponse ollamaChat(ResponseEntity<OllamaChatResponse> entity) {
  final answer = SuccessfulAnswer('The Ollama chat', entity);
  final response = answer.body;
  if (response.error case final error?) {
    throw ollamaException(error);
  }
  if (response.message == null) {
    throw answer.lacking('message');
  }
  return response;
}

/// The failure an [error] of Ollama in a successful answer (a whole one,
/// or a line of a stream, when the status can no longer say it) is: a
/// [TransientAiException], as Ollama's status for it would have been
/// `500`.
TransientAiException ollamaException(String error) =>
    TransientAiException('Ollama: $error');

/// [response] as a chat response.
ChatResponse ollamaResponse(OllamaChatResponse response) {
  final parts = ollamaParts(response.message);
  return ChatResponse(
    [
      Generation(
        AssistantMessage(parts),
        metadata: ChatGenerationMetadata(
          finishReason: response.doneReason,
          category: ollamaCategory(
            response.doneReason,
            hasToolCalls: parts.any((part) => part is ToolCallPart),
          ),
        ),
      ),
    ],
    metadata: ChatResponseMetadata(
      model: response.model,
      usage: ollamaUsage(response),
      values: ollamaMetadataValues(response),
    ),
  );
}

/// The bytes of a streamed answer (newline-delimited JSON, each line read
/// with the application's `ObjectMapper`) as chat responses, each with
/// what is new: the thinking and the text as they come, each tool call
/// whole (Ollama sends no pieces of one) with its place among the
/// stream's calls, and with the last line the reason and the usage.
///
/// A line of an `error` (a failure after the answer began, when the
/// status can no longer say it) fails the stream with a
/// `TransientAiException`, as Ollama's status for it would have been
/// `500`.
final class OllamaStreamDecoder
    extends StreamTransformerBase<List<int>, ChatResponse> {
  /// The decoder reading each line with [mapper].
  const OllamaStreamDecoder(this.mapper);

  /// What reads the lines.
  final ObjectMapper mapper;

  /// A cancel of the result reaches [stream] at once.
  @override
  Stream<ChatResponse> bind(Stream<List<int>> stream) =>
      decodeCancellable(stream, _decode);

  Stream<ChatResponse> _decode(Stream<List<int>> stream) async* {
    var calls = 0;
    final lines = stream
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    await for (final line in lines) {
      if (line.trim().isEmpty) {
        continue;
      }
      final chunk = mapper.readValue<OllamaChatResponse>(line);
      if (chunk.error case final error?) {
        throw ollamaException(error);
      }
      final parts = ollamaParts(chunk.message, firstIndex: calls);
      calls += parts.whereType<ToolCallPart>().length;
      final done = chunk.done ?? false;
      if (parts.isEmpty && !done) {
        continue;
      }
      yield ChatResponse(
        [
          Generation(
            AssistantMessage(parts),
            metadata: done
                ? ChatGenerationMetadata(
                    finishReason: chunk.doneReason,
                    category: ollamaCategory(
                      chunk.doneReason,
                      hasToolCalls: calls > 0,
                    ),
                  )
                : ChatGenerationMetadata.empty,
          ),
        ],
        metadata: ChatResponseMetadata(
          model: chunk.model,
          usage: done ? ollamaUsage(chunk) : Usage.empty,
          values: done ? ollamaMetadataValues(chunk) : const {},
        ),
      );
    }
  }
}
