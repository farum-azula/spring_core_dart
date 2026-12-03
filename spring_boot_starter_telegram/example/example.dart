// A notes bot: /note adds a note, /list shows them with buttons to mark
// one done or delete it, the reply keyboard's Help button explains, a
// shared contact is noted, and /stats answers the admins only
// (spring.telegram.bot.admins). The same routes as functions sit beside
// it: /ping and a shared location, in a BotRouter. Long polling against
// Telegram's test environment, so no public address is needed:
//
//   TELEGRAM_BOT_TOKEN=<the test bot's token> dart run example/example.dart
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';

import 'spring_gen/example.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);

/// A note of a user.
final class Note {
  Note(this.id, this.text);

  final int id;
  final String text;
  bool done = false;
}

/// The notes of every user, in memory.
@Service()
class Notes {
  final _byUser = <int, List<Note>>{};
  var _next = 1;

  List<Note> of(int user) => _byUser[user] ??= [];

  Note add(int user, String text) {
    final note = Note(_next++, text);
    of(user).add(note);
    return note;
  }

  Note? find(int user, int id) =>
      of(user).where((note) => note.id == id).firstOrNull;

  int get count => _byUser.values.fold(0, (sum, list) => sum + list.length);
}

/// The bot's handlers; every press's data starts with `notes:`.
@BotController(chats: [ChatType.private], callbackPrefix: 'notes')
class NotesBot {
  NotesBot(this.notes);

  final Notes notes;

  static const _keyboard = ReplyKeyboardMarkup(
    keyboard: [
      [KeyboardButton(text: 'Help')],
      [KeyboardButton(text: 'Share my contact', requestContact: true)],
    ],
    resizeKeyboard: true,
  );

  @CommandMapping('/start', description: 'Start')
  SendMessage start(Chat chat) => SendMessage(
    chatId: chat.id,
    text: 'Send /note <text> to add a note, /list to see them.',
    replyMarkup: _keyboard,
  );

  @CommandMapping('/note', description: 'Add a note')
  String note(
    @Payload() String text,
    @AuthenticationPrincipal() TelegramUser user,
  ) {
    if (text.isEmpty) {
      return 'Write the note after the command: /note milk';
    }
    final note = notes.add(user.id, text);
    return 'Saved #${note.id}: ${note.text}';
  }

  @CommandMapping('/list', description: 'Your notes')
  SendMessage list(Chat chat, User user) {
    final mine = notes.of(user.id);
    return SendMessage(
      chatId: chat.id,
      text: mine.isEmpty ? 'No notes yet.' : 'Your notes:',
      replyMarkup: InlineKeyboardMarkup(
        inlineKeyboard: [
          for (final note in mine)
            [
              InlineKeyboardButton(
                text: '${note.done ? '✓' : '○'} ${note.text}',
                callbackData: 'notes:done:${note.id}',
              ),
              InlineKeyboardButton(
                text: 'Delete',
                callbackData: 'notes:delete:${note.id}',
              ),
            ],
        ],
      ),
    );
  }

  // callback_data is the user's input: the note is looked up among the
  // presser's own, never by its id alone.
  @CallbackMapping('done:{id}')
  CallbackAnswer done(@DestinationVariable() int id, User user) {
    final note = notes.find(user.id, id);
    if (note == null) {
      return const CallbackAnswer('Not your note', true);
    }
    note.done = !note.done;
    return CallbackAnswer(note.done ? 'Done' : 'Not done');
  }

  @CallbackMapping('delete:{id}')
  EditMessage delete(@DestinationVariable() int id, User user) {
    notes.of(user.id).removeWhere((note) => note.id == id);
    return const EditMessage('Deleted. Send /list to see the rest.');
  }

  // For the ids of spring.telegram.bot.admins only; for anyone else the
  // command is not this route's, and nothing answers.
  @CommandMapping(
    '/stats',
    description: 'How many notes',
    from: "hasRole('ADMIN')",
    menu: false,
  )
  String stats() => '${notes.count} notes';

  @TextMapping('Help')
  String help() => '/note <text> adds a note, /list shows them.';

  @UpdateMapping()
  String contact(Contact contact) =>
      'Noted the contact of ${contact.firstName}';
}

/// Routes registered as functions: the imperative form of a
/// `@BotController`, going the same way (filters, menu, replies).
@Configuration()
class PingRoutes {
  @Bean()
  BotRouter pingRouter() => BotRouter()
    ..command(
      '/ping',
      (context) => 'pong, ${context.from?.firstName}',
      description: 'Is the bot there?',
      chats: [ChatType.private],
    )
    ..on(
      (Location location, BotContext context) =>
          'You are at ${location.latitude}, ${location.longitude}',
      chats: [ChatType.private],
    );
}
