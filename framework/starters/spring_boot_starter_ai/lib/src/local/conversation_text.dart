import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';

/// A [Prompt] written for an engine that takes one text and, apart, the
/// system's instructions: an operating system's model called once per
/// answer, most model files. A `LocalChatModel` gets the whole
/// conversation in `generate(prompt)` (the system text, the earlier turns
/// a chat memory or an A2UI conversation adds, the model's own answers,
/// the errors it is asked to correct); such an engine has no history of
/// its own, so the adapter hands it the conversation as one text, not the
/// last user message alone.
///
/// [instructionsOf] is the system text. [textOf] is the rest in order: a
/// prompt of one user message is that message's text, as it was; with
/// earlier turns, each message on its own, the model's answers after
/// [previousAnswer] and the tools' results after [toolResults]:
///
/// ```text
/// Write a short poem about the sea.
///
/// Your previous answer:
/// The sea is wide
///
/// Make it rhyme.
/// ```
///
/// ```dart
/// @override
/// Stream<ChatResponse> generate(Prompt prompt) async* {
///   const conversation = ConversationText();
///   final answer = await _engine.generateText(
///     prompt: conversation.textOf(prompt),
///     instructions: conversation.instructionsOf(prompt),
///   );
///   yield ChatResponse([Generation(AssistantMessage.text(answer))]);
/// }
/// ```
///
/// An engine that keeps a session of turns itself, or takes the messages
/// with their roles, needs none of it: it reads `prompt.messages`.
///
/// Spring AI has no counterpart: its models take the messages.
final class ConversationText {
  /// The writing of a conversation: the model's answers after
  /// [previousAnswer], the tools' results after [toolResults], [separator]
  /// between two messages.
  const ConversationText({
    this.previousAnswer = 'Your previous answer:',
    this.toolResults = 'The tools answered:',
    this.separator = '\n\n',
  });

  /// The line before each of the model's earlier answers.
  final String previousAnswer;

  /// The line before the results of the model's tool calls, each then a
  /// line `name: result`.
  final String toolResults;

  /// What goes between two messages, and between two system texts.
  final String separator;

  /// The system text of [prompt]: its system messages in order, joined by
  /// [separator]; `null` when it has none (or only empty ones).
  String? instructionsOf(Prompt prompt) {
    final texts = [
      for (final message in prompt.systemMessages)
        if (message.text.isNotEmpty) message.text,
    ];
    return texts.isEmpty ? null : texts.join(separator);
  }

  /// The conversation of [prompt] but its system text, as one text: one
  /// user message alone is its text; otherwise every message in order, a
  /// user's as written, the model's after [previousAnswer], the tools'
  /// results after [toolResults]; a message with no text (a model's tool
  /// calls alone) is left out.
  String textOf(Prompt prompt) {
    final turns = [
      for (final message in prompt.messages)
        if (message is! SystemMessage) message,
    ];
    if (turns case [UserMessage(:final text)]) {
      return text;
    }
    return [for (final message in turns) ?_written(message)].join(separator);
  }

  String? _written(Message message) => switch (message) {
    UserMessage(:final text) => text.isEmpty ? null : text,
    AssistantMessage(:final text) =>
      text.isEmpty ? null : '$previousAnswer\n$text',
    ToolResponseMessage(:final responses) =>
      responses.isEmpty
          ? null
          : [
              toolResults,
              for (final response in responses)
                '${response.name}: ${response.result}',
            ].join('\n'),
    SystemMessage() => null,
  };
}
