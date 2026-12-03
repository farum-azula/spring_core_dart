# spring_boot_starter_telegram

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

Telegram bots for
[`spring_boot_dart`](https://pub.dev/packages/spring_boot_dart)
applications: commands, buttons and every update of the Bot API, the
handlers written as Spring's message mappings (`@CommandMapping` is to a
bot what `@GetMapping` is to a web controller), on long polling or a
webhook, with Spring Security's checks on the sender.

What Telegram's bots can do, read from Telegram's documentation, the
specification and the architecture of the starter are in
[docs/](docs/README.md); a notes bot is in
[example/](example/example.dart). Mini Apps and Telegram Serverless come
in the next phases.

## Install

Not on pub.dev yet; take it from the repository:

```yaml
dependencies:
  spring_boot_starter_telegram:
    git:
      url: https://github.com/farum-azula/spring_core_dart.git
      path: spring_boot_starter_telegram
```

The bot's token, from BotFather, comes from the environment, never from
a file of the repository:

```yaml
# lib/resources/application.yml
spring:
  telegram:
    bot:
      token: ${TELEGRAM_BOT_TOKEN}
      environment: test        # Telegram's test environment; production by default
```

The bot's code is server code (`ModulePlatform.server`): a Flutter app or
a browser build never carries it, so the token's code cannot leak.

## A bot

```dart
@SpringBootApplication()
void main(List<String> args) => runApplication(args);

@BotController(chats: [ChatType.private], callbackPrefix: 'notes')
class NotesBot {
  NotesBot(this.notes);

  final Notes notes;

  @CommandMapping('/note', description: 'Add a note')
  String note(
    @Payload() String text,
    @AuthenticationPrincipal() TelegramUser user,
  ) => 'Saved #${notes.add(user.id, text).id}: $text';

  @CommandMapping('/list', description: 'Your notes')
  SendMessage list(Chat chat, User user) => SendMessage(
    chatId: chat.id,
    text: 'Your notes:',
    replyMarkup: InlineKeyboardMarkup(
      inlineKeyboard: [
        for (final note in notes.of(user.id))
          [
            InlineKeyboardButton(
              text: note.text,
              callbackData: 'notes:done:${note.id}',
            ),
          ],
      ],
    ),
  );

  // callback_data is the user's input: the note is looked up among the
  // presser's own.
  @CallbackMapping('done:{id}')
  CallbackAnswer done(@DestinationVariable() int id, User user) =>
      notes.find(user.id, id) == null
      ? const CallbackAnswer('Not your note', true)
      : const CallbackAnswer('Done');

  @TextMapping('Help')
  String help() => '/note <text> adds a note, /list shows them.';

  @UpdateMapping()
  String contact(Contact contact) => 'Noted ${contact.firstName}';
}
```

The same bot as functions, a `BotRouter` bean (`RouterFunctions` to the
controller's `@GetMapping`): each method makes the mapping the
annotation is, and both go the same way (filters, security, menu,
replies, checks).

```dart
@Configuration()
class NotesRoutes {
  @Bean()
  BotRouter notesRouter(Notes notes) => BotRouter()
    ..command(
      '/note',
      (context) =>
          'Saved #${notes.add(context.from!.id, context.text!).id}: ${context.text}',
      description: 'Add a note',
      chats: [ChatType.private],
    )
    ..callback(
      'notes:done:{id}',
      (context) =>
          notes.find(context.from!.id, int.parse(context.variable('id')!)) ==
              null
          ? const CallbackAnswer('Not your note', true)
          : const CallbackAnswer('Done'),
      chats: [ChatType.private],
    )
    ..text('Help', (_) => '/note <text> adds a note, /list shows them.')
    ..on((Contact contact, BotContext context) => 'Noted ${contact.firstName}');
}
```

A function takes the update's `BotContext` (`text`: a command's rest, a
press's data; `variable('id')`; the chat, the sender, the client) and
returns what a method returns; its result type chooses the reply at the
start. Both forms live in one bot: the example has a `@BotController`
and a `BotRouter`.

`dart run` it: the bot asks Telegram who it is (a wrong token stops the
start), sets its command menu and receives updates by long polling, no
public address needed.

## Routes

| Mapping | Takes |
|---|---|
| `@CommandMapping('/note')` | a message starting with the command (`/note@this_bot` too; another bot's command is left alone); the rest of the text is the `@Payload()`; a deep link is `/start <parameter>` |
| `@CallbackMapping('delete:{id}')` | a press of an inline button whose `callback_data` matches (after the class's `callbackPrefix`); `{name}`, `{name:regex}`, `*` at the end |
| `@TextMapping('Help')`, `TextMapping.matching('...')` | a message whose whole text is the value (a reply keyboard's button) or matches |
| `@UpdateMapping()` | an update by its handler's parameter: a kind's payload (`PollAnswer`, `ChatMemberUpdated`, ...) or a message's content (`Contact`, `Location`, `List<PhotoSize>`, ...); `fallback: true` takes what nothing else did |
| `@ChannelPostMapping(channels: ['@news'])` | a post (or, with `edited: true`, an edited post) of a channel the bot administers |
| `@CallbackMapping.game('tetris')` | the press of a game's button |
| `@InlineQueryMapping(query: 'find {term}')` | an inline query (`@bot find cats` in any chat); without `query:`, any |
| `@WidgetQueryMapping(data: 'vote:{option}')` | a query of an HTML widget of the bot's messages |

`BotRouter`'s `command`, `callback`, `game`, `text`/`textMatching`,
`inlineQuery`, `widgetQuery`, `on`, `channelPost` and `fallback` register
the same routes. Commands come
first, then presses, texts, updates by type and channel posts, the
fallback last; the more specific route first; a message is asked of the
routes of its kind of update only. Two handlers of one route stop the
build and the start.

**Filters**, on a mapping or on its `@BotController` (the method narrows
the class): `chats` (`ChatType.private`, `group`, `discussion`: a
channel's comments), `channels` (by id, `@username` or `${...}`; for
comments, the discussion groups of those channels), `from` (SpEL on the
sender: `hasRole('ADMIN')`, `isChatAdmin()`), `topic` (a forum topic).

**Arguments:** `Update`, `BotContext`, `TelegramClient`, `Chat`, `User`,
`Message`, an update kind's payload, a message's content, `@Payload()`
(converted, checked with `@Valid()`), `@DestinationVariable()`,
`@Header()`, `@Headers()`, `@LinkedChannel() Chat` (in comments, the
channel), `@AuthenticationPrincipal()`, `@CurrentSecurityContext()`,
`Authentication`.

**Replies:** a `String` (a message to the chat, or a press's answer), a
`FormattedText` (the same, with its formatting as entities:
`FormattedText('Saved ')..bold(note)`; `Html.escape` and
`MarkdownV2.escape` for a parse mode), a `Stream` of replies (sent as
they come),
`CallbackAnswer`, `Reply` (replying to the message), `EditMessage` (the
pressed message), any Bot API method value (`SendPhoto`, ...) or a list of
them; `void` sends nothing. A press nobody answered is answered empty.
`@MessageExceptionHandler` methods (in the controller, then in
`@BotControllerAdvice` beans) answer a handler's exception the same way.

Each step is a chain of beans: `MessageArgumentResolver`,
`MessageReturnValueHandler`, `MessageHandlerInterceptor` (around a call),
`UpdateInterceptor` (around an update, its routing included),
`RouteConditionFactory` (a filter), `MessageRouteCompiler` (a kind of
route).

## The Bot API

`TelegramClient` has every method of the Bot API 10.5
(`client.sendMessage(chatId: 7, text: 'Hi')`), `execute` for a method
value, `call` for a method newer than the model and `download` for a
file. The model is Dart classes with `fromJson`/`toJson` (no reflection;
WebAssembly and JavaScript safe), unions as sealed classes. A refusal is
a `TelegramApiException`, or the subtype a `TelegramErrorClassifier`
picks (`TelegramRetryAfterException`, waited out and repeated;
`TelegramChatMigratedException`, `TelegramForbiddenException`, ...).
Messages are spaced out (30 a second, `client.messages-per-second`). The
token shows in the RestClient's debug log only.

## Security

Each update runs with a `TelegramAuthentication` of its sender
(`ROLE_USER`; `ROLE_ADMIN` for `spring.telegram.bot.admins`; more from
`TelegramAuthoritiesMapper` beans; a `TelegramAuthenticationConverter`
bean may load the user itself), in its own zone; a channel post runs
anonymous.

```dart
// For anyone else, not this route: the update goes to the others.
@CommandMapping('/stats', from: "hasRole('ADMIN')", menu: false)
String stats() => '${notes.count} notes';

// The chat's administrators only.
@CommandMapping('/ban', chats: [ChatType.group], from: 'isChatAdmin()')
String ban(Message message) => 'Banned';
```

`@PreAuthorize` on handlers works too; a denied press gets an "Access
denied" alert. The current sender is also the `telegramUser` bean of the
`telegramUpdate` scope, behind a proxy, so a singleton injects it in its
constructor. `spring.telegram.bot.security.enabled: false` leaves all of
it out of the build (a `from:` then fails the build).

## Webhook

```yaml
spring:
  telegram:
    bot:
      updates: webhook
      webhook:
        url: https://bot.example.com/telegram
        secret-token: ${TELEGRAM_WEBHOOK_SECRET}
```

With `spring_boot_starter_web` among the application's dependencies (the
build fails without it), Telegram posts to `/telegram`: calls from
outside Telegram's networks are `403`, without the secret `401`; the
update is answered `200` once handled, with the last call of the answer
in the response. The start sets the webhook; the stop leaves it.

## The command menu

The `@CommandMapping`s with a `description` are set with `setMyCommands`
at the start, where they differ from Telegram's: in the scope given
(`scope:`, the class's `commandScope`) or derived from the route (the
private chats, the groups, their administrators with `from:
'isChatAdmin()'`), each list holding what the less specific ones show. A
description in braces (`{commands.note}`) is a message key, set in each
language of `commands.languages`.

## Chats

`TelegramChatDirectory` resolves the chats the routes name (once, then
by id: a renamed channel keeps its routes), knows the channel of a
discussion group and the administrators of a chat, and follows the
updates (a group that became a supergroup, the bot added or removed). A
`TelegramChatResolver` bean resolves names of the application's own.

## Testing

`TelegramTester` (`package:spring_boot_starter_telegram/testing.dart`)
replaces the Bot API: no network, no token. It feeds the bot updates
through its long polling, each call completing once the bot handled it,
records the calls, answers the messages as Telegram would, and presses
their buttons.

```dart
import 'package:spring_boot_starter_telegram/testing.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

void main() {
  final telegram = TelegramTester();
  springBootTest(
    springApplication,
    overrides: [BeanOverride<BotApiTransport>(telegram)],
  );

  test('a note, then Done', () async {
    await telegram.command('/note milk');
    expect(telegram.lastMessage?.text, 'Saved #1: milk');
    await telegram.command('/list');
    await telegram.press('milk');
    expect(telegram.callbackAnswer?.text, 'Done');
  });
}
```

```dart
@SpringBootTest()
class NotesBotTest {
  @TestBean(type: BotApiTransport)
  final telegram = TelegramTester();

  @Test()
  Future<void> note() async {
    await telegram.command('/note tea');
    expect(telegram.lastMessage?.text, endsWith(': tea'));
  }
}

void main() => runSpringTests();
```

`write`, `command`, `press`, `pressData`, `contact`, `location` and
`update` feed updates (`from:` another user, `chat:` another chat);
`calls`, `callsOf`, `messages`, `lastMessage`, `texts`, `callbackAnswer`
and `edits` read what the bot did; `respond` and `fail` script
Telegram's answers.

## Properties

| Key | Default | |
|---|---|---|
| `spring.telegram.bot.enabled` | `true` | `false` leaves the starter out of the build |
| `spring.telegram.bot.token` | | required, from the environment |
| `spring.telegram.bot.environment` | `production` | `test`: Telegram's test environment |
| `spring.telegram.bot.hosting` | `self` | `telegram` (Telegram Serverless) comes in phase 4 |
| `spring.telegram.bot.updates` | `polling` | `webhook`; the other way is not in the build |
| `spring.telegram.bot.ordering` | `per-chat` | one chat's updates in order; `none` |
| `spring.telegram.bot.concurrency` | `64` | the most updates handled at once |
| `spring.telegram.bot.admins` | | the ids that get `ROLE_ADMIN` |
| `spring.telegram.bot.security.enabled` | `true` | the bot's security in the build |
| `spring.telegram.bot.commands.register` | `true` | the command menu in the build |
| `spring.telegram.bot.commands.languages` | | the menu's languages besides the default |
| `spring.telegram.bot.client.*` | | `base-url`, `max-retries` (3), `messages-per-second` (30), `read-timeout` (60 s) |
| `spring.telegram.bot.polling.*` | | `timeout` (30 s), `limit` (100), `drop-pending-updates` |
| `spring.telegram.bot.webhook.*` | | `path` (`/telegram`), `secret-token`, `url`, `register`, `allowed-networks`, `reply-in-response`, `max-connections`, `drop-pending-updates` |
| `spring.telegram.bot.chats.*` | | `cache-ttl` (1 h), `admin-cache` (1 min), `resolve-at-start` |

The generator checks the bot's code at build time: a mapping outside a
controller, a command against Telegram's syntax, a callback pattern over
64 bytes, a `@DestinationVariable` not in its route and the other
mistakes the start would refuse fail the build, saying what to change.
