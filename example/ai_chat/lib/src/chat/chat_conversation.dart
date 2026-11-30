import 'package:ai_chat/src/chat/chat_message.dart';
import 'package:ai_chat/src/chat/chat_service.dart';
import 'package:ai_chat/src/messages/message_author.dart';
import 'package:ai_chat/src/settings/chat_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:spring_boot_starter_flutter_ai/spring_boot_starter_flutter_ai.dart';

/// The plain chat on screen: its messages, and whether an answer is
/// coming. Each conversation is one session of the `SessionService`, so
/// the model remembers the earlier turns; a new conversation is a new
/// session.
///
/// It extends `ChangeNotifier` because it notifies in the middle of a
/// turn itself: the question at once, then each piece of the answer.
/// `@NotifyListeners()` does the rest, after every public method (and
/// once the Future of `send` completes), with no call written for it.
@Component()
@NotifyListeners()
class ChatConversation extends ChangeNotifier {
  /// The conversation of [_chat] with the user's [_settings].
  ChatConversation(this._chat, this._settings, this._sessions);

  final ChatService _chat;
  final ChatSettings _settings;
  final SessionService _sessions;
  final _messages = <ChatMessage>[];
  var _session = 1;
  var _busy = false;

  /// The messages, oldest first.
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  /// Whether an answer is coming.
  bool get busy => _busy;

  /// Asks the model [text] with the settings as they are now; its answer
  /// grows in the last message, streamed or whole as the settings say.
  Future<void> send(String text) async {
    final answer = ChatMessage(MessageAuthor.model, '');
    _messages.addAll([ChatMessage(MessageAuthor.user, text), answer]);
    _busy = true;
    notifyListeners();
    try {
      if (_settings.streaming) {
        final pieces = _chat.stream(
          text,
          sessionId: _sessionId,
          settings: _settings,
        );
        await for (final piece in pieces) {
          answer.text += piece;
          notifyListeners();
        }
      } else {
        answer.text =
            await _chat.call(
              text,
              sessionId: _sessionId,
              settings: _settings,
            ) ??
            '';
      }
    } on Object catch (error) {
      _messages.add(
        ChatMessage(MessageAuthor.app, 'The request failed: $error'),
      );
    } finally {
      _busy = false;
    }
  }

  /// Forgets the conversation (its session too) and starts a new one.
  Future<void> clear() async {
    await _sessions.delete(_sessionId);
    _session++;
    _messages.clear();
  }

  String get _sessionId => 'chat-$_session';
}
