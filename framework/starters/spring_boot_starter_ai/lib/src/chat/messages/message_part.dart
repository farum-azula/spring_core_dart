import 'package:spring_boot_starter_ai/src/chat/messages/media.dart';

/// One part of a message's content, in the order the model wrote it or the
/// application gave it: text, reasoning, a tool call, a tool's result, a
/// file, or a block of a kind this version does not know.
///
/// A message is a list of parts, so text and files can interleave
/// (`TextPart`, `MediaPart`, `TextPart`), and an answer keeps its
/// reasoning next to its text and its tool calls.
///
/// Spring AI (Java): `MessagePart` (2.1), in
/// `org.springframework.ai.chat.messages.part`.
sealed class MessagePart {
  const MessagePart();
}

/// Text.
final class TextPart extends MessagePart {
  /// The part holding [text].
  const TextPart(this.text);

  /// The text.
  final String text;

  @override
  String toString() => 'TextPart($text)';
}

/// What a model thought before it answered, when it shows it: Anthropic's
/// thinking, Gemini's thoughts, OpenAI's reasoning summary.
///
/// [payload] is what the provider needs back unchanged when the
/// conversation goes on (a signature, an encrypted block); it is never
/// shown and never edited.
final class ReasoningPart extends MessagePart {
  /// The reasoning [text], with the provider's [payload].
  const ReasoningPart(this.text, {this.payload});

  /// The reasoning as text; empty when the provider hides it.
  final String text;

  /// What the provider needs back unchanged, or `null`.
  final OpaquePayload? payload;

  @override
  String toString() => 'ReasoningPart($text)';
}

/// A call of a tool the model asked for: its [name] and its [arguments]
/// as JSON text.
///
/// While an answer streams, a call arrives in pieces: a [partial] part
/// holds the arguments so far and is not a call yet
/// (`AssistantMessage.toolCalls` leaves it out).
final class ToolCallPart extends MessagePart {
  /// The call [id] of the tool [name] with [arguments] (JSON).
  const ToolCallPart({
    required this.id,
    required this.name,
    required this.arguments,
    this.partial = false,
    this.index,
    this.payload,
  });

  /// The id of the call, which its result names.
  final String id;

  /// The tool's name.
  final String name;

  /// The arguments as JSON text, such as `{"isbn":"978-0"}`.
  final String arguments;

  /// Whether more of the call is still to come (a streamed delta).
  final bool partial;

  /// The call's position among the answer's calls, for the deltas of a
  /// stream; `null` when not known.
  final int? index;

  /// What the provider needs back unchanged with the call, or `null`
  /// (Gemini's thought signature).
  final OpaquePayload? payload;

  @override
  String toString() =>
      'ToolCallPart($name($arguments)${partial ? ', partial' : ''})';
}

/// The result of a tool call, sent back to the model: its [content],
/// text and files (a chart a tool drew, a page it fetched), or only its
/// [result] text.
///
/// ```dart
/// ToolResponseMessage weatherResults(
///   ToolCallPart forecastCall,
///   ToolCallPart radarCall,
///   List<int> radarMap,
/// ) => ToolResponseMessage([
///   ToolResultPart(
///     id: forecastCall.id,
///     name: forecastCall.name,
///     result: '{"rain": true}',
///   ),
///   ToolResultPart(
///     id: radarCall.id,
///     name: radarCall.name,
///     content: [
///       const TextPart('The radar map'),
///       MediaPart(Media.png(radarMap)),
///     ],
///   ),
/// ]);
/// ```
///
/// A provider whose API takes files in a tool result (Anthropic, OpenAI's
/// Responses API, Gemini's Interactions) sends them; the others send the
/// text.
///
/// Spring AI (Java): `ToolResultPart` (2.1: `id`, `name`,
/// `List<MessagePart> content`, `isError`, `payload`, `attributes`);
/// [result] is the joined text, as `toToolResponse()`'s.
final class ToolResultPart extends MessagePart {
  /// The result of the call [id] of the tool [name]: [content] when
  /// given (text and media parts), otherwise the text [result].
  const ToolResultPart({
    required this.id,
    required this.name,
    this._result = '',
    this._content,
    this.isError = false,
    this.payload,
    this.attributes = const {},
  });

  /// The id of the call it answers.
  final String id;

  /// The tool's name.
  final String name;

  final String _result;
  final List<MessagePart>? _content;

  /// The result's parts, in order: text, and files.
  List<MessagePart> get content =>
      List.unmodifiable(_content ?? [TextPart(_result)]);

  /// The text parts of [content] joined (usually JSON).
  String get result => switch (_content) {
    null => _result,
    final parts => [
      for (final part in parts)
        if (part is TextPart) part.text,
    ].join(),
  };

  /// The files of [content].
  List<Media> get media => List.unmodifiable([
    for (final part in _content ?? const <MessagePart>[])
      if (part is MediaPart) part.media,
  ]);

  /// Whether [content] holds a file.
  bool get hasMedia => _content?.any((part) => part is MediaPart) ?? false;

  /// Whether the tool failed and [result] says why.
  final bool isError;

  /// What the provider needs back unchanged with the result, or `null`.
  final OpaquePayload? payload;

  /// Values of the application about the result, never sent to the model.
  final Map<String, String> attributes;

  @override
  String toString() =>
      'ToolResultPart($name: $result${hasMedia ? ', $media' : ''})';
}

/// A file inside a message.
final class MediaPart extends MessagePart {
  /// The part holding [media].
  const MediaPart(this.media);

  /// The file.
  final Media media;

  @override
  String toString() => 'MediaPart($media)';
}

/// A block of a kind this version does not know (a provider's new block),
/// kept so that it goes back to the provider as it came.
final class UnknownPart extends MessagePart {
  /// A block of [type] with the provider's [payload].
  const UnknownPart(this.type, this.payload);

  /// The provider's name of the block's kind.
  final String type;

  /// The block as the provider wrote it.
  final OpaquePayload payload;

  @override
  String toString() => 'UnknownPart($type)';
}

/// Data of one provider that must go back to it unchanged when the
/// conversation goes on: a thinking signature, a redacted block, a block
/// of an unknown kind.
///
/// Spring AI (Java): `OpaquePayload`.
final class OpaquePayload {
  /// [value] (JSON values: maps, lists, strings, numbers) of [provider].
  const OpaquePayload(this.provider, this.value);

  /// The provider it belongs to, such as `anthropic`; another provider
  /// leaves it out.
  final String provider;

  /// The data, as JSON values.
  final Object? value;
}
