import 'package:material_ui/material_ui.dart';

/// The field the user writes in, and its send button. Enter sends too;
/// both are off while [enabled] is false (an answer is coming).
class MessageInput extends StatefulWidget {
  /// The field that hands each text to [onSend].
  const MessageInput({required this.onSend, this.enabled = true, super.key});

  /// Gets the text written, once per message.
  final void Function(String text) onSend;

  /// Whether a message can be sent now.
  final bool enabled;

  @override
  State<MessageInput> createState() => _MessageInputState();
}

class _MessageInputState extends State<MessageInput> {
  final _text = TextEditingController();

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty || !widget.enabled) {
      return;
    }
    _text.clear();
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('message'),
            controller: _text,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Message',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _send(),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: 'Send',
          onPressed: widget.enabled ? _send : null,
          icon: const Icon(Icons.send),
        ),
      ],
    ),
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }
}
