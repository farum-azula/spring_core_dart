import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_chat_model.dart';
import 'package:spring_boot_starter_ai/src/deepseek/deepseek_messages.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_mapping.dart';
import 'package:spring_boot_starter_ai/src/openai/openai_messages.dart';

/// Whether [messages] end with a prefix to complete.
bool deepSeekIsPrefix(List<Message> messages) => switch (messages.lastOrNull) {
  AssistantMessage(:final metadata) =>
    metadata[DeepSeekChatModel.prefixMetadataKey] == true,
  _ => false,
};

/// [messages] as DeepSeek's messages: the system messages in their place,
/// user text with its images (an address, or the bytes as a `data:` URL),
/// the model's text, its reasoning (`reasoning_content`, which DeepSeek
/// needs back after a tool call) and its tool calls, and one message per
/// tool result. Reasoning with another provider's payload is not sent;
/// the last message is a prefix when [deepSeekIsPrefix].
List<DeepSeekMessage> deepSeekMessages(List<Message> messages) {
  final prefix = deepSeekIsPrefix(messages);
  return [
    for (final (index, message) in messages.indexed)
      ...switch (message) {
        SystemMessage(:final text) => [
          if (text.isNotEmpty) DeepSeekMessage(role: 'system', content: text),
        ],
        UserMessage() => [
          DeepSeekMessage(role: 'user', content: _userContent(message)),
        ],
        AssistantMessage() => [
          ?_assistantMessage(
            message,
            prefix: prefix && index == messages.length - 1,
          ),
        ],
        ToolResponseMessage() => [
          for (final result in message.responses)
            DeepSeekMessage(
              role: 'tool',
              content: result.result,
              toolCallId: result.id,
            ),
        ],
      },
  ];
}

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
        MediaPart(:final media) => {
          'type': 'image_url',
          'image_url': {'url': openAiImageUrl(media)},
        },
        _ => null,
      },
  ];
}

DeepSeekMessage? _assistantMessage(
  AssistantMessage message, {
  required bool prefix,
}) {
  final reasoning = [
    for (final part in message.parts)
      if (part case ReasoningPart(:final text, payload: null)) text,
  ].join();
  final text = message.text;
  final calls = message.toolCalls;
  if (text.isEmpty && calls.isEmpty && reasoning.isEmpty && !prefix) {
    return null;
  }
  return DeepSeekMessage(
    role: 'assistant',
    content: text,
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
    prefix: prefix ? true : null,
    reasoningContent: reasoning.isEmpty ? null : reasoning,
  );
}
