import 'package:ai_chat/src/messages/message_author.dart';
import 'package:material_ui/material_ui.dart';

/// One message: the user's on the right, the model's on the left, the
/// app's own notes small in the middle. Both modes draw their texts with
/// it.
class MessageBubble extends StatelessWidget {
  /// The bubble of [text] by [author].
  const MessageBubble(this.text, {required this.author, super.key});

  /// What it says; empty while the model's answer has not begun.
  final String text;

  /// Who it is from.
  final MessageAuthor author;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (author == MessageAuthor.app) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.outline, fontSize: 12),
        ),
      );
    }
    final mine = author == MessageAuthor.user;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? colors.primaryContainer : colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
        ),
        child: SelectableText(text.trim().isEmpty ? '…' : text.trim()),
      ),
    );
  }
}
