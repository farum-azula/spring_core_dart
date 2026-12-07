import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';

/// An answer a guard gave instead of the model (`SafeGuardAdvisor`): its
/// generation has the finish reason [finishReason] and the category
/// `filtered`.
///
/// Spring AI (Java): `GuardrailRefusal` (2.1: `FINISH_REASON`,
/// `generation`, `isRefusal`, `text`).
abstract final class GuardrailRefusal {
  /// The finish reason of a guard's answer.
  static const finishReason = 'guardrailRefusal';

  /// A guard's answer saying [text].
  static Generation generation(String text) => Generation(
    AssistantMessage.text(text),
    metadata: const ChatGenerationMetadata(
      finishReason: finishReason,
      category: FinishReasonCategory.filtered,
    ),
  );

  /// Whether [response] is a guard's answer.
  static bool isRefusal(ChatResponse? response) =>
      response != null && response.results.any(isRefusalGeneration);

  /// Whether [generation] is a guard's answer.
  static bool isRefusalGeneration(Generation? generation) =>
      generation?.metadata.finishReason?.toLowerCase() ==
      finishReason.toLowerCase();

  /// The text of [response]'s refusal, or `null` when it is none.
  static String? text(ChatResponse? response) {
    for (final generation in response?.results ?? const <Generation>[]) {
      if (isRefusalGeneration(generation)) {
        return generation.output.text;
      }
    }
    return null;
  }
}
