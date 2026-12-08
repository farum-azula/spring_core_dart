import 'package:spring_boot_starter_ai/src/chat/messages/message.dart';
import 'package:spring_boot_starter_ai/src/chat/prompt/chat_options.dart';

/// What a chat model is asked: the [messages] of the conversation and the
/// [options] of the call.
///
/// The [options] replace the model's defaults where they set a value
/// (`ChatOptions.mergedWith`).
///
/// ```dart
/// Future<ChatResponse> recommend(ChatModel chatModel) => chatModel.call(
///   Prompt([
///     SystemMessage('You recommend books.'),
///     UserMessage('Something for a rainy evening'),
///   ]),
/// );
/// ```
///
/// Spring AI (Java): `Prompt`.
final class Prompt {
  /// The prompt of [messages] with [options].
  Prompt(List<Message> messages, {this.options})
    : messages = List.unmodifiable(messages);

  /// A prompt of one user message of [text].
  Prompt.text(String text, {ChatOptions? options})
    : this([UserMessage(text)], options: options);

  /// The conversation, oldest first.
  final List<Message> messages;

  /// The options of the call, or `null` for the model's defaults.
  final ChatOptions? options;

  /// The system messages.
  List<SystemMessage> get systemMessages =>
      List.unmodifiable(messages.whereType<SystemMessage>());

  /// The user messages.
  List<UserMessage> get userMessages =>
      List.unmodifiable(messages.whereType<UserMessage>());

  /// The last user message, or `null` when there is none.
  UserMessage? get userMessage => userMessages.lastOrNull;

  /// The first system message, or `null` when there is none.
  SystemMessage? get systemMessage => systemMessages.firstOrNull;

  /// The last user or tool message: what the model answers now.
  Message? get lastUserOrToolResponseMessage => messages.lastWhereOrNull(
    (m) => m is UserMessage || m is ToolResponseMessage,
  );

  /// This prompt with other [messages] and/or [options].
  ///
  /// Spring AI (Java): `mutate()`.
  Prompt copyWith({List<Message>? messages, ChatOptions? options}) =>
      Prompt(messages ?? this.messages, options: options ?? this.options);

  /// This prompt with its first system message changed by [augment] (one
  /// made of an empty one put first when there is none).
  ///
  /// ```dart
  /// Prompt briefly(Prompt prompt) => prompt.augmentSystemMessage(
  ///   (system) => system.copyWith(text: '${system.text}\nBe brief.'),
  /// );
  /// ```
  ///
  /// Spring AI (Java): `augmentSystemMessage(Function)`, and
  /// `augmentSystemMessage(String text)` as
  /// `(system) => system.copyWith(text: text)`.
  Prompt augmentSystemMessage(
    SystemMessage Function(SystemMessage system) augment,
  ) {
    final copy = [...messages];
    final at = copy.indexWhere((message) => message is SystemMessage);
    if (at < 0) {
      copy.insert(0, augment(SystemMessage('')));
    } else {
      copy[at] = augment(copy[at] as SystemMessage);
    }
    return Prompt(copy, options: options);
  }

  /// This prompt with its last user message changed by [augment] (one made
  /// of an empty one added at the end when there is none; none for a
  /// prompt of no messages).
  ///
  /// Spring AI (Java): `augmentUserMessage(Function)`, and
  /// `augmentUserMessage(String text)` as
  /// `(user) => user.copyWith(text: text)`.
  Prompt augmentUserMessage(UserMessage Function(UserMessage user) augment) {
    if (messages.isEmpty) {
      return this;
    }
    final copy = [...messages];
    final at = copy.lastIndexWhere((message) => message is UserMessage);
    if (at < 0) {
      copy.add(augment(UserMessage('')));
    } else {
      copy[at] = augment(copy[at] as UserMessage);
    }
    return Prompt(copy, options: options);
  }

  @override
  String toString() =>
      'Prompt($messages${options == null ? '' : ', $options'})';
}

extension on List<Message> {
  Message? lastWhereOrNull(bool Function(Message message) test) {
    for (var i = length - 1; i >= 0; i--) {
      if (test(this[i])) {
        return this[i];
      }
    }
    return null;
  }
}
