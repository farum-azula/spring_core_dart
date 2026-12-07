// Albums (BOT-16): the parts of one media_group_id collected by the
// dispatcher for the window and handled once by a MediaGroup route, the
// album holding its chat's place, each part's future done once it is
// collected, an album no route takes going as its messages, no
// collecting without a MediaGroup route, and the album handled apart
// from the webhook request of its first part.
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';
import 'package:test/test.dart';

import 'support/fake_telegram.dart';

const _window = Duration(milliseconds: 30);

Update _part(
  int updateId,
  int messageId, {
  String group = 'g1',
  String? caption,
  String chatType = 'private',
  int chatId = 7,
}) => Update.fromJson({
  'update_id': updateId,
  'message': {
    'message_id': messageId,
    'date': 0,
    'chat': {'id': chatId, 'type': chatType},
    'from': {'id': 7, 'is_bot': false, 'first_name': 'Ada'},
    'media_group_id': group,
    'caption': ?caption,
    'photo': [
      {
        'file_id': 'f$messageId',
        'file_unique_id': 'u$messageId',
        'width': 1,
        'height': 1,
      },
    ],
  },
});

void main() {
  late FakeTelegram telegram;

  UpdateDispatcher dispatcher(List<BotRouter> routers) {
    telegram = FakeTelegram();
    return UpdateDispatcher(
      TelegramMessageHandler(
        beanFactory: DefaultListableBeanFactory(),
        client: TelegramClient(telegram),
        routers: routers,
      )..afterPropertiesSet(),
      mediaGroupWindow: _window,
    );
  }

  List<Object?> texts() => [
    for (final call in telegram.callsOf('sendMessage')) call['text'],
  ];

  test("one album, handled once; it holds its chat's place", () async {
    final updates = dispatcher([
      BotRouter()
        ..on(
          (MediaGroup album, BotContext context) =>
              'Saved ${album.messages.map((m) => m.messageId).join(',')}: '
              '${album.caption} (first ${context.message?.messageId})',
        )
        ..text('after', (_) => 'after'),
    ]);
    await updates.dispatch(_part(1, 12));
    await updates.dispatch(_part(2, 10, caption: 'Trip'));
    final after = updates.dispatch(message('after', updateId: 3));
    await updates.dispatch(_part(4, 11));
    expect(telegram.methods, isEmpty);
    await after;
    expect(texts(), ['Saved 10,11,12: Trip (first 10)', 'after']);
  });

  test('two albums of one chat, and parts after the window', () async {
    final updates = dispatcher([
      BotRouter()..on(
        (MediaGroup album, BotContext context) =>
            '${album.id}: ${album.messages.length}',
      ),
    ]);
    await updates.dispatch(_part(1, 1));
    await updates.dispatch(_part(2, 2, group: 'g2'));
    await updates.dispatch(_part(3, 3));
    await updates.idle;
    await updates.dispatch(_part(4, 4));
    await updates.idle;
    expect(texts(), ['g1: 2', 'g2: 1', 'g1: 1']);
  });

  test('an album no route takes goes as its messages', () async {
    final updates = dispatcher([
      BotRouter()
        ..on(
          (MediaGroup album, BotContext context) => 'album',
          chats: [ChatType.private],
        )
        ..on(
          (List<PhotoSize> photo, BotContext context) =>
              'photo ${context.message?.messageId}',
        )
        ..fallback((_) => 'fallback'),
    ]);
    await updates.dispatch(_part(1, 1, chatType: 'group', chatId: -5));
    await updates.dispatch(_part(2, 2, chatType: 'group', chatId: -5));
    await updates.idle;
    expect(texts(), ['photo 1', 'photo 2']);
  });

  test('without a MediaGroup route nothing is collected', () async {
    final updates = dispatcher([
      BotRouter()..on(
        (List<PhotoSize> photo, BotContext context) =>
            'photo ${context.message?.messageId}',
      ),
    ]);
    await updates.dispatch(_part(1, 1));
    expect(texts(), ['photo 1']);
    await updates.dispatch(_part(2, 2));
    expect(texts(), ['photo 1', 'photo 2']);
  });

  test('apart from the webhook request of its first part', () async {
    final replies = <WebhookReply?>[];
    final updates = dispatcher([
      BotRouter()..on((MediaGroup album, BotContext context) {
        replies.add(WebhookReply.current);
        return 'album';
      }),
    ]);
    final reply = WebhookReply();
    await reply.run(() => updates.dispatch(_part(1, 1)));
    await updates.idle;
    expect(replies, [null]);
    expect(reply.body, isNull);
    expect(texts(), ['album']);
  });
}
