import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';
import 'package:spring_boot_starter_ai/src/chat/messages/message_part.dart';

/// Who a message is from.
///
/// Spring AI (Java): `MessageType`.
enum MessageType {
  /// The person, or the application on their behalf.
  user,

  /// The model.
  assistant,

  /// Instructions for the whole conversation.
  system,

  /// The results of tool calls.
  tool,
}

/// One message of a conversation: its [messageType] and its content as
/// ordered [parts].
///
/// ```dart
/// final prompt = Prompt([
///   SystemMessage('You recommend books.'),
///   UserMessage('Something for a rainy evening'),
/// ]);
/// ```
///
/// Spring AI (Java): `Message`, with `getText()`, `getMessageType()`,
/// `getMetadata()` and, since 2.1, `getParts()`.
sealed class Message {
  const Message(this.parts, this.metadata);

  /// Who the message is from.
  MessageType get messageType;

  /// The content, in order.
  final List<MessagePart> parts;

  /// Values about the message for the application (an id, a time), never
  /// sent to the model.
  final Map<String, Object?> metadata;

  /// The text parts joined, without separators.
  String get text => [
    for (final part in parts)
      if (part is TextPart) part.text,
  ].join();

  /// The files of the message.
  List<Media> get media => List.unmodifiable([
    for (final part in parts)
      if (part is MediaPart) part.media,
  ]);
}

/// Instructions that hold for the whole conversation.
final class SystemMessage extends Message {
  /// A system message of [text].
  SystemMessage(String text, {Map<String, Object?> metadata = const {}})
    : super(List.unmodifiable([TextPart(text)]), metadata);

  @override
  MessageType get messageType => MessageType.system;

  /// This message with another [text] and/or [metadata].
  ///
  /// Spring AI (Java): `SystemMessage.mutate()`.
  SystemMessage copyWith({String? text, Map<String, Object?>? metadata}) =>
      SystemMessage(text ?? this.text, metadata: metadata ?? this.metadata);

  @override
  String toString() => 'SystemMessage($text)';
}

/// What the user says, with files when the model takes them.
///
/// ```dart
/// UserMessage coverQuestion(List<int> cover) =>
///     UserMessage('What is on this cover?', media: [Media.png(cover)]);
///
/// // Text and files in an order of their own.
/// UserMessage comparison(Media first, Media second) => UserMessage.parts([
///   const TextPart('Compare'),
///   MediaPart(first),
///   const TextPart('with'),
///   MediaPart(second),
/// ]);
/// ```
final class UserMessage extends Message {
  /// The message [text], followed by [media].
  UserMessage(
    String text, {
    List<Media> media = const [],
    Map<String, Object?> metadata = const {},
  }) : super(
         List.unmodifiable([
           TextPart(text),
           for (final m in media) MediaPart(m),
         ]),
         metadata,
       );

  /// The message of [parts], in their order: text and files only.
  UserMessage.parts(
    List<MessagePart> parts, {
    Map<String, Object?> metadata = const {},
  }) : super(List.unmodifiable(_userParts(parts)), metadata);

  static List<MessagePart> _userParts(List<MessagePart> parts) {
    for (final part in parts) {
      if (part is! TextPart && part is! MediaPart) {
        throw ArgumentError.value(
          part,
          'parts',
          'a user message holds text and files only',
        );
      }
    }
    return parts;
  }

  @override
  MessageType get messageType => MessageType.user;

  /// This message with another [text] (its files after it), [media]
  /// and/or [metadata].
  ///
  /// Spring AI (Java): `UserMessage.mutate()`.
  UserMessage copyWith({
    String? text,
    List<Media>? media,
    Map<String, Object?>? metadata,
  }) => UserMessage(
    text ?? this.text,
    media: media ?? this.media,
    metadata: metadata ?? this.metadata,
  );

  @override
  String toString() => 'UserMessage($text${media.isEmpty ? '' : ', $media'})';
}

/// The model's message: text, reasoning, tool calls, files, in the order
/// it wrote them.
final class AssistantMessage extends Message {
  /// The message of [parts].
  AssistantMessage(
    List<MessagePart> parts, {
    Map<String, Object?> metadata = const {},
  }) : super(List.unmodifiable(parts), metadata);

  /// A message of only [text].
  AssistantMessage.text(String text, {Map<String, Object?> metadata = const {}})
    : this([TextPart(text)], metadata: metadata);

  /// The [metadata] key (`true`) of a message whose earlier history
  /// changed after the model wrote it: a session's compaction replaced or
  /// left out what came before it, or a window of the history cut it. A
  /// provider whose reasoning is bound to the history before it
  /// (Anthropic's thinking blocks, refused with a 400 once that history
  /// changed) sends the message without that reasoning; the others send it
  /// as it is.
  static const historyChangedKey = 'historyChanged';

  /// Whether the history before it changed after the model wrote it
  /// ([historyChangedKey]).
  bool get historyChanged => metadata[historyChangedKey] == true;

  /// This message with [historyChangedKey] set.
  AssistantMessage withHistoryChanged() => historyChanged
      ? this
      : AssistantMessage(
          parts,
          metadata: {...metadata, historyChangedKey: true},
        );

  @override
  MessageType get messageType => MessageType.assistant;

  /// The tool calls the model asked for, without the partial ones of a
  /// stream.
  List<ToolCallPart> get toolCalls => List.unmodifiable([
    for (final part in parts)
      if (part is ToolCallPart && !part.partial) part,
  ]);

  /// Whether the model asked for at least one tool call.
  bool get hasToolCalls => toolCalls.isNotEmpty;

  /// The reasoning parts joined; empty when the model showed none.
  ///
  /// Spring AI (Java): `getReasoning()`.
  String get reasoning => [
    for (final part in parts)
      if (part is ReasoningPart) part.text,
  ].join();

  @override
  String toString() =>
      'AssistantMessage($text${hasToolCalls ? ', $toolCalls' : ''})';
}

/// The results of the tool calls of the model's last message.
final class ToolResponseMessage extends Message {
  /// The message of [responses], one per call.
  ToolResponseMessage(
    List<ToolResultPart> responses, {
    Map<String, Object?> metadata = const {},
  }) : super(List.unmodifiable(responses), metadata);

  @override
  MessageType get messageType => MessageType.tool;

  /// The results, one per call.
  List<ToolResultPart> get responses =>
      List.unmodifiable(parts.whereType<ToolResultPart>());

  @override
  String toString() => 'ToolResponseMessage($responses)';
}
