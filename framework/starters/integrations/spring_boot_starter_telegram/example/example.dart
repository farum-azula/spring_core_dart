// A notes bot: /note adds a note (ten a minute for each user), /list
// shows them with buttons to mark one done, peek at it (a reply only the
// presser sees) or delete it, the reply keyboard's Help button explains,
// a shared contact is noted, an album of photos is saved at once, and
// /stats answers the admins only (spring.telegram.bot.admins). `@bot
// milk` in any chat finds the sender's notes (inline mode), and /donate
// sends an invoice in Telegram Stars; /app opens the notes Mini App
// (example/telegram_notes_app), whose endpoints are this server's
// (/api/notes, the same notes). The answers are messages
// (lib/resources/messages.properties), read in the sender's language
// once a messages_<language>.properties is there.
// The same routes as functions sit beside it: /ping and a shared
// location, in a BotRouter. Long polling against Telegram's test
// environment, so no public address is needed:
//
//   TELEGRAM_BOT_TOKEN=<the test bot's token> dart run example/example.dart
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';

import 'notes.dart';
import 'spring_gen/example.spring.dart';

@SpringBootApplication()
void main(List<String> args) => runApplication(args);

/// The bot's handlers; every press's data starts with `notes:`.
@BotController(chats: [ChatType.private], callbackPrefix: 'notes')
class NotesBot {
  NotesBot(this.notes, this.messages, this.miniApp);

  final Notes notes;

  final BotMessages messages;

  final TelegramMiniApp miniApp;

  static const _keyboard = ReplyKeyboardMarkup(
    keyboard: [
      [KeyboardButton(text: 'Help')],
      [KeyboardButton(text: 'Share my contact', requestContact: true)],
    ],
    resizeKeyboard: true,
  );

  @CommandMapping('/start', description: '{commands.start}')
  SendMessage start(Chat chat) => SendMessage(
    chatId: chat.id,
    text: messages.get('start.greeting'),
    replyMarkup: _keyboard,
  );

  // The Mini App (example/telegram_notes_app), at
  // spring.telegram.mini-app.url.
  @CommandMapping('/app', description: '{commands.app}')
  SendMessage app(Chat chat) => SendMessage(
    chatId: chat.id,
    text: miniApp.url == null
        ? messages.get('app.unset')
        : messages.get('app.open'),
    replyMarkup: miniApp.url == null
        ? null
        : InlineKeyboardMarkup(
            inlineKeyboard: [
              [miniApp.inlineButton(messages.get('app.button'))],
            ],
          ),
  );

  @CommandMapping('/note', description: '{commands.note}')
  @RateLimiter('10/1m')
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
                text: 'Peek',
                callbackData: 'notes:peek:${note.id}',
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

  // Shown to the presser only, in place of nothing in the chat.
  @CallbackMapping('peek:{id}')
  Ephemeral peek(@DestinationVariable() int id, User user) =>
      Ephemeral(switch (notes.find(user.id, id)) {
        final note? => 'Note #${note.id}: ${note.text}',
        null => 'Not your note',
      });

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

  // The photos of one album come as one update each; they are collected
  // (spring.telegram.bot.media-group-window) and handled here once.
  @UpdateMapping()
  String album(MediaGroup album, User user) {
    final note = notes.add(
      user.id,
      album.caption ?? 'An album of ${album.messages.length} photos',
    );
    return messages.get('album.saved', args: [album.messages.length, note.id]);
  }
}

/// Inline mode: `@bot milk` in any chat lists the sender's notes that
/// have the text; choosing one sends it there.
@BotController()
class NoteSearch {
  NoteSearch(this.notes);

  final Notes notes;

  @InlineQueryMapping()
  InlineQueryAnswer find(InlineQuery query) => InlineQueryAnswer(
    [
      for (final note in notes.of(query.from.id))
        if (note.text.contains(query.query))
          InlineQueryResultArticle(
            id: '${note.id}',
            title: note.text,
            inputMessageContent: InputTextMessageContent(
              messageText: note.text,
            ),
          ),
    ],
    cacheTime: 0,
    personal: true,
  );
}

/// /donate: an invoice in Telegram Stars (no payment provider), the
/// pre-checkout query answered (it comes from no chat, so the class has
/// no filter on chats), the payment thanked for.
@BotController()
class Donations {
  Donations(this.messages);

  final BotMessages messages;

  static const _payload = 'donation';

  @CommandMapping(
    '/donate',
    description: '{commands.donate}',
    chats: [ChatType.private],
  )
  SendInvoice donate(Chat chat) => SendInvoice(
    chatId: chat.id,
    title: messages.get('donation.title'),
    description: messages.get('donation.description'),
    payload: _payload,
    currency: 'XTR',
    prices: [LabeledPrice(label: messages.get('donation.title'), amount: 5)],
  );

  // Telegram waits 10 s for this answer; a slower one is warned about.
  @UpdateMapping()
  PreCheckoutAnswer check(PreCheckoutQuery query) =>
      query.invoicePayload == _payload
      ? const PreCheckoutAnswer.ok()
      : PreCheckoutAnswer.error(messages.get('donation.unknown'));

  @UpdateMapping()
  String paid(SuccessfulPayment payment) =>
      messages.get('donation.thanks', args: [payment.totalAmount]);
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
