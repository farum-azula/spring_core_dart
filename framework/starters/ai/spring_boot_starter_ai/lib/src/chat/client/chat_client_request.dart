import 'package:spring_boot_starter_ai/src/chat/model/chat_response.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/prompt.dart';

/// A call of a `ChatClient` on its way through the advisors: the [prompt]
/// for the model and a [context] the advisors share (the conversation id,
/// what a retrieval found, a flag for a later advisor).
///
/// It is immutable: an advisor that changes the prompt or the context
/// passes on a copy ([copyWith]).
///
/// Spring AI (Java): `ChatClientRequest` (`prompt()`, `context()`,
/// `mutate()`).
final class ChatClientRequest {
  /// The request of [prompt] with [context].
  ChatClientRequest(this.prompt, {Map<String, Object?> context = const {}})
    : context = Map.unmodifiable(context);

  /// What the model is asked.
  final Prompt prompt;

  /// The values the advisors share, by name.
  final Map<String, Object?> context;

  /// This request with [prompt] and/or [context] instead.
  ChatClientRequest copyWith({Prompt? prompt, Map<String, Object?>? context}) =>
      ChatClientRequest(
        prompt ?? this.prompt,
        context: context ?? this.context,
      );

  /// This request with [values] added to its context.
  ChatClientRequest withContext(Map<String, Object?> values) =>
      copyWith(context: {...context, ...values});

  @override
  String toString() => 'ChatClientRequest($prompt)';
}

/// The answer of a `ChatClient` call on its way back through the advisors:
/// the model's [chatResponse] (`null` when an advisor answered without the
/// model) and the shared [context].
///
/// Spring AI (Java): `ChatClientResponse` (`chatResponse()`, `context()`).
final class ChatClientResponse {
  /// The response [chatResponse] with [context].
  ChatClientResponse(
    this.chatResponse, {
    Map<String, Object?> context = const {},
  }) : context = Map.unmodifiable(context);

  /// The model's response, or `null`.
  final ChatResponse? chatResponse;

  /// The values the advisors share, by name.
  final Map<String, Object?> context;

  /// This response with [chatResponse] and/or [context] instead.
  ChatClientResponse copyWith({
    ChatResponse? chatResponse,
    Map<String, Object?>? context,
  }) => ChatClientResponse(
    chatResponse ?? this.chatResponse,
    context: context ?? this.context,
  );

  @override
  String toString() => 'ChatClientResponse($chatResponse)';
}
