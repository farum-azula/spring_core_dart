import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/model/message_aggregator.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';

/// A chat model: answers a [Prompt], whole ([call]) or as it is written
/// ([stream]).
///
/// A model does not run tools (Spring AI 2.x): when it asks for tool
/// calls, its answer holds them (`ChatResponse.hasToolCalls`) and the
/// `ToolCallingAdvisor` of the `ChatClient` runs them and asks again.
///
/// Each provider has one (`AnthropicChatModel`, `OpenAiChatModel`, ...);
/// an application's own model (a local engine, its own backend) is a bean
/// of this type too, and everything built on models works with it.
///
/// Spring AI (Java): `ChatModel` and `StreamingChatModel`.
abstract interface class ChatModel {
  /// The model's whole answer to [prompt].
  Future<ChatResponse> call(Prompt prompt);

  /// The model's answer to [prompt] as it is written: each response holds
  /// what is new (a delta of text, reasoning, a tool call), the last one
  /// why it ended and the usage.
  Stream<ChatResponse> stream(Prompt prompt);

  /// The options a prompt's own options are merged over.
  ChatOptions get defaultOptions;
}

/// A [ChatModel] written as a stream only: [call] is its stream gathered
/// into one response ([MessageAggregator]).
///
/// For a model whose engine only streams (most local engines).
///
/// ```dart
/// // Answers with the user's words, one response per word.
/// class EchoChatModel with StreamAggregatingChatModel implements ChatModel {
///   @override
///   Stream<ChatResponse> stream(Prompt prompt) async* {
///     final words = (prompt.userMessage?.text ?? '').split(' ');
///     for (final word in words) {
///       yield ChatResponse([Generation(AssistantMessage.text('$word '))]);
///     }
///     yield ChatResponse([
///       Generation(
///         AssistantMessage.text(''),
///         metadata: const ChatGenerationMetadata(finishReason: 'stop'),
///       ),
///     ]);
///   }
///
///   @override
///   ChatOptions get defaultOptions => const ChatOptions();
/// }
/// ```
mixin StreamAggregatingChatModel implements ChatModel {
  @override
  Future<ChatResponse> call(Prompt prompt) =>
      MessageAggregator.aggregate(stream(prompt));
}
