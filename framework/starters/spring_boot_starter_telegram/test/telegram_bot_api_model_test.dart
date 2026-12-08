// The generated Bot API model reads the JSON Telegram sends and writes
// the JSON it expects: unions chosen by their discriminator (or by the
// fields they require), unknown kinds kept, absent fields left out.
import 'package:spring_boot_starter_telegram/spring_gen/telegram_bot_api/telegram_bot_api.dart';
import 'package:test/test.dart';

const Map<String, Object?> _user = {
  'id': 7,
  'is_bot': false,
  'first_name': 'Ada',
};
const Map<String, Object?> _chat = {
  'id': 7,
  'type': 'private',
  'first_name': 'Ada',
};

void main() {
  test('a message update, read and written back', () {
    const json = {
      'update_id': 1001,
      'message': {
        'message_id': 5,
        'date': 1764633600,
        'chat': _chat,
        'from': _user,
        'text': '/note milk',
        'entities': [
          {'type': 'bot_command', 'offset': 0, 'length': 5},
        ],
      },
    };
    final update = Update.fromJson(json);
    final message = update.message!;
    expect(update.updateId, 1001);
    expect(message.chat.id, 7);
    expect(message.from!.firstName, 'Ada');
    expect(message.entities!.single.type, 'bot_command');
    expect(update.callbackQuery, isNull);
    expect(update.toJson(), json);
    expect(update.json, same(json));
  });

  test('an update of a kind newer than the model keeps its JSON', () {
    const json = {
      'update_id': 1002,
      'future_kind': {'id': 1},
    };
    final update = Update.fromJson(json);
    expect(update.message, isNull);
    expect(update.json['future_kind'], {'id': 1});
  });

  test('a callback on a message too old to read: InaccessibleMessage', () {
    final query = CallbackQuery.fromJson(const {
      'id': 'q1',
      'from': _user,
      'chat_instance': '-42',
      'data': 'delete:3',
      'message': {'chat': _chat, 'message_id': 9, 'date': 0},
    });
    expect(query.message, isA<InaccessibleMessage>());
    final fresh = CallbackQuery.fromJson(const {
      'id': 'q2',
      'from': _user,
      'chat_instance': '-42',
      'message': {'chat': _chat, 'message_id': 9, 'date': 1764633600},
    });
    expect(fresh.message, isA<Message>());
  });

  test('a union by its discriminator, an unknown member kept', () {
    final owner = ChatMember.fromJson(const {
      'status': 'creator',
      'user': _user,
      'is_anonymous': false,
    });
    expect(owner, isA<ChatMemberOwner>());
    expect(owner.status, 'creator');
    expect(owner.toJson()['status'], 'creator');
    const future = {'status': 'guest', 'user': _user};
    final unknown = ChatMember.fromJson(future);
    expect(unknown, isA<UnknownChatMember>());
    expect(unknown.status, 'guest');
    expect(unknown.toJson(), future);
  });

  test('members sharing a discriminator value: by the fields they need', () {
    const photo = InlineQueryResultPhoto(
      id: '1',
      photoUrl: 'https://example.com/a.jpg',
      thumbnailUrl: 'https://example.com/a-small.jpg',
    );
    const cached = InlineQueryResultCachedPhoto(id: '2', photoFileId: 'F');
    expect(photo.toJson()['type'], 'photo');
    expect(cached.toJson()['type'], 'photo');
    expect(
      InlineQueryResult.fromJson(photo.toJson()),
      isA<InlineQueryResultPhoto>(),
    );
    expect(
      InlineQueryResult.fromJson(cached.toJson()),
      isA<InlineQueryResultCachedPhoto>(),
    );
  });

  test('a call: its name, its JSON without absent parameters', () {
    const call = SendMessage(
      chatId: 7,
      text: 'Saved',
      replyMarkup: InlineKeyboardMarkup(
        inlineKeyboard: [
          [InlineKeyboardButton(text: 'Delete', callbackData: 'delete:3')],
        ],
      ),
    );
    expect(call.methodName, 'sendMessage');
    expect(call.parameters(), {
      'chat_id': 7,
      'text': 'Saved',
      'reply_markup': {
        'inline_keyboard': [
          [
            {'text': 'Delete', 'callback_data': 'delete:3'},
          ],
        ],
      },
    });
    final sent = call.readResult(const {
      'message_id': 6,
      'date': 1764633601,
      'chat': _chat,
      'text': 'Saved',
    });
    expect(sent.messageId, 6);
  });

  test('a call returning a message or True', () {
    const edit = EditMessageText(text: 'Done', inlineMessageId: 'i1');
    expect(edit.readResult(true), isNull);
    final edited = edit.readResult(const {
      'message_id': 6,
      'date': 1764633601,
      'chat': _chat,
      'text': 'Done',
    });
    expect(edited!.text, 'Done');
  });

  test('the version the model is written from', () {
    expect(telegramBotApiVersion, '10.5');
  });
}
