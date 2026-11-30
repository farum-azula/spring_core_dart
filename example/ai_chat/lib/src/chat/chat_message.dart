import 'package:ai_chat/src/messages/message_author.dart';

/// One message of the plain chat. The model's [text] grows while its
/// answer streams in.
class ChatMessage {
  /// The message of [author] with [text].
  ChatMessage(this.author, this.text);

  /// Who it is from.
  final MessageAuthor author;

  /// What it says so far.
  String text;
}
