import 'package:spring_boot_starter_ai/src/chat/client/advisor/advisor.dart';
import 'package:spring_boot_starter_ai/src/chat/client/chat_client_request.dart';
import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/model/guardrail_refusal.dart';

/// Answers [failureResponse] instead of the model when the prompt holds
/// one of [sensitiveWords] (case ignored): the model is not called.
///
/// ```dart
/// Future<String?> answer(ChatClient chat, String question) => chat
///     .prompt(question)
///     .advisors([
///       const SafeGuardAdvisor(['password', 'card number']),
///     ])
///     .call()
///     .content();
/// ```
///
/// A question naming a card number gets [defaultFailureResponse] back,
/// marked as a guard's refusal (`GuardrailRefusal`).
///
/// Spring AI (Java): `SafeGuardAdvisor` (its failure response, order 0,
/// a `GuardrailRefusal` answer).
final class SafeGuardAdvisor implements CallAdvisor, StreamAdvisor {
  /// The advisor of [sensitiveWords].
  const SafeGuardAdvisor(
    this.sensitiveWords, {
    this.failureResponse = defaultFailureResponse,
    this.order = 0,
  });

  /// Spring AI's answer.
  static const defaultFailureResponse =
      "I'm unable to respond to that due to sensitive content. Could we "
      'rephrase or discuss something else?';

  /// The words that stop a prompt.
  final List<String> sensitiveWords;

  /// The answer instead.
  final String failureResponse;

  @override
  final int order;

  @override
  String get name => 'SafeGuardAdvisor';

  @override
  Future<ChatClientResponse> adviseCall(
    ChatClientRequest request,
    CallAdvisorChain chain,
  ) async =>
      _isSensitive(request) ? _refusal(request) : await chain.nextCall(request);

  @override
  Stream<ChatClientResponse> adviseStream(
    ChatClientRequest request,
    StreamAdvisorChain chain,
  ) => _isSensitive(request)
      ? Stream.value(_refusal(request))
      : chain.nextStream(request);

  ChatClientResponse _refusal(ChatClientRequest request) => ChatClientResponse(
    ChatResponse([GuardrailRefusal.generation(failureResponse)]),
    context: request.context,
  );

  bool _isSensitive(ChatClientRequest request) {
    if (sensitiveWords.isEmpty) {
      return false;
    }
    final contents = [
      for (final message in request.prompt.messages) message.text,
    ].join().toLowerCase();
    return sensitiveWords.any((w) => contents.contains(w.toLowerCase()));
  }
}
