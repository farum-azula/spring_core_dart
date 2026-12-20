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
[example/](example/example.dart), its Mini App in
[example/telegram_notes_app](../../../example/telegram_notes_app). Telegram
Serverless comes in the next phase.

## Install

Not on pub.dev yet; take it from the repository, with the messaging base
its handlers are built on,
[`spring_messaging_core`](https://github.com/farum-azula/spring_core_dart/tree/main/framework/core/spring_messaging_core),
which is not on pub.dev either (the starter asks for it by version, so
the override gives the repository's):

```yaml
dependencies:
  spring_boot_starter_telegram:
    git:
      url: https://github.com/farum-azula/spring_core_dart.git
      path: framework/starters/spring_boot_starter_telegram

dependency_overrides:
  spring_messaging_core:
    git:
      url: https://github.com/farum-azula/spring_core_dart.git
      path: framework/core/spring_messaging_core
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
| `@UpdateMapping()` of a `MediaGroup` | an album: its photos, collected and handled once |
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
`Authentication`. A non-nullable `@AuthenticationPrincipal()` or
`Authentication` parameter of an anonymous update (a channel post) cannot
take the `null` Spring passes: the update is denied (logged at info, the
alert of a press), as by a failed `from:`, and with a principal of another
type too; a nullable parameter gets `null` and the handler decides. In a
Mini App's controller the same parameter is a `401`.

**Replies:** a `String` (a message to the chat, or a press's answer), a
`FormattedText` (the same, with its formatting as entities:
`FormattedText('Saved ')..bold(note)`; `Html.escape` and
`MarkdownV2.escape` for a parse mode), a `Stream` of replies (sent as
they come),
`CallbackAnswer`, `Reply` (replying to the message), `EditMessage` (the
pressed message), `Ephemeral` (to a press: a message only the presser
sees), `InlineQueryAnswer`, `PreCheckoutAnswer`, `ShippingAnswer`, any
Bot API method value (`SendPhoto`, `SendInvoice`, ...) or a list of
them; `void` sends nothing. A press nobody answered is answered empty.
`@MessageExceptionHandler` methods (in the controller, then in
`@BotControllerAdvice` beans) answer a handler's exception the same way.

**Sending a result on:** with `@SendTo` (on a handler or the
`@BotController`), the result goes to its destinations instead of the
chat, through the application's `GenericMessagingTemplate` bean: to a
plain `@MessageMapping` of the application, or another protocol's
handler ([`spring_messaging_core`](https://github.com/farum-azula/spring_core_dart/tree/main/framework/core/spring_messaging_core)).
An `async*` handler's elements go one by one, as they come.

```dart
@CommandMapping('/note')
@SendTo(['notes/added'])
String note(@Payload() String text) => text;
```

Each step is a chain of beans: `MessageArgumentResolver`,
`MessageReturnValueHandler`, `MessageHandlerInterceptor` (around a call),
`UpdateInterceptor` (around an update, its routing included),
`RouteConditionFactory` (a filter), `MessageRouteCompiler` (a kind of
route).

## Inline mode, payments, ephemeral replies, albums

```dart
@BotController()
class NoteSearch {
  // `@bot milk` in any chat.
  @InlineQueryMapping()
  InlineQueryAnswer find(InlineQuery query) => InlineQueryAnswer([
    for (final note in notes.matching(query.query))
      InlineQueryResultArticle(
        id: '${note.id}',
        title: note.text,
        inputMessageContent: InputTextMessageContent(messageText: note.text),
      ),
  ], personal: true);
}

@BotController()
class Donations {
  // Telegram Stars: currency XTR, no payment provider.
  @CommandMapping('/donate', chats: [ChatType.private])
  SendInvoice donate(Chat chat) => SendInvoice(
    chatId: chat.id,
    title: 'Donation',
    description: 'Five stars',
    payload: 'donation',
    currency: 'XTR',
    prices: [const LabeledPrice(label: 'Donation', amount: 5)],
  );

  // Telegram waits 10 s; an answer after 8 s is warned about.
  @UpdateMapping()
  PreCheckoutAnswer check(PreCheckoutQuery query) =>
      const PreCheckoutAnswer.ok();

  @UpdateMapping()
  String paid(SuccessfulPayment payment) => 'Thank you!';
}

// In a @BotController: a reply only the presser sees, an album at once.
@CallbackMapping('peek:{id}')
Ephemeral peek(@DestinationVariable() int id) => Ephemeral('Note #$id');

@UpdateMapping()
String album(MediaGroup album) => 'Saved ${album.messages.length} photos';
```

The same as functions:

```dart
BotRouter()
  ..inlineQuery((context) => InlineQueryAnswer(results(context.text)))
  ..on((PreCheckoutQuery query, BotContext context) =>
      const PreCheckoutAnswer.ok())
  ..callback('peek:{id}', (context) => Ephemeral('Note ${context.variable('id')}'))
  ..on((MediaGroup album, BotContext context) => 'Saved an album');
```

A filter on chats over updates that come from no chat (pre-checkout and
inline queries, ...) fails the build and the start: it would never hold.
The parts of an album are collected while a `MediaGroup` route exists,
until none came for `spring.telegram.bot.media-group-window` (500 ms),
in memory; the album keeps its chat's place, and one no route takes goes
as its messages. `CommandMapping(ephemeral: true)` marks a command
`is_ephemeral` in the menu.

## Languages, the profile, the settings

`BotMessages` reads the application's messages
(`lib/resources/messages*.properties`) in the sender's language
(`BotContext.language`):

```dart
@CommandMapping('/start', description: '{commands.start}')
String start() => messages.get('start.greeting');
```

```yaml
spring:
  telegram:
    bot:
      languages: [de, pt-br]   # the menu and the profile in these too
      profile:
        name: Notes
        description: '{bot.description}'   # a key: set per language
      settings:                # setMySettings, applied when one is set
        supports-inline-queries: true
        inline-query-placeholder: Search your notes
```

The profile's texts are set where they differ from Telegram's; one over
Telegram's limit, or a key without a message, stops the start.

## Rate limits

`@RateLimiter` (the web starter's, from `spring_boot_dart`) on a handler
or its controller, or `rateLimit:` on a `BotRouter` route:

```dart
@CommandMapping('/export')
@RateLimiter('2/1m')                     // each sender, twice a minute
String export() => reports.export();

@BotController(chats: [ChatType.group])
@RateLimiter('30/1m', key: 'chat')       // a whole group together
class Polls { ... }

router.command('/ping', (_) => 'pong', rateLimit: const RateLimiter('5/1m'));
```

Keys: `user` (the default), `chat`, `#{...}` (SpEL over the sender's
authentication), or a `BotRateLimitKeyResolver` bean's. A press past a
limit gets an alert, a message a reply: "Too many requests: try again in
N s" (`telegram.bot.rate-limited` in the messages). The buckets live in
the application's `RateLimitStore`, else in memory.

### Compiled expressions

The build compiles `from:` of `@BotController` and of the mapping
annotations, and the `#{...}` key of `@RateLimiter`, to Dart: each update
runs a function instead of interpreting the text. A misspelled name fails
the build, every expression's in one report (`@CommandMapping on
Admin.ban: the from expression 'isAuthenticatd()' is invalid ... did you
mean 'isAuthenticated'?`), and a handler's arguments are no variables of
them. The run time interprets the text when the compiled form throws, or
gives no `bool` (`from:`) or a `Future` (the key), and the interpreter's
answer is final; the names of the application's
`EvaluationContextExtension` beans (`isChatAdmin()`) are interpreted.

A `BotRouter` route takes the compiled forms in `expressions:`, as the
build gives them to an annotated handler:

```dart
import 'package:spring_boot_starter_telegram/spring_boot_starter_telegram.dart';

@Configuration()
class AdminRoutes {
  @Bean()
  BotRouter adminRouter() => BotRouter()
    ..command(
      '/purge',
      (_) => 'Purged',
      from: "hasRole('ADMIN')",
      rateLimit: const RateLimiter('1/1m', key: '#{authentication.name}'),
      expressions: [
        CompiledExpression(
          CommandMapping,
          'from',
          "hasRole('ADMIN')",
          (input) =>
              (input.root! as MethodSecurityExpressionRoot).hasRole('ADMIN'),
        ),
        CompiledExpression(
          RateLimiter,
          'key',
          'authentication.name',
          (input) => (input.root! as MethodSecurityExpressionRoot)
              .authentication
              ?.name,
        ),
      ],
    );
}
```

`spring.expression.compiler.mode: off` in the application's
configuration leaves every expression interpreted;
`spring.telegram.bot.rate-limit.enabled: false` leaves the keys out of
the build.

## Observations and health

The updates (`telegram.bot.updates`: kind, outcome, the handler's time)
and the Bot API calls (`telegram.bot.api.calls`: method, error) are
observations in the application's `ObservationRegistry`, recorded only
when it has a handler. With `spring_boot_starter_actuator`, the health
endpoint has `telegram`: `UP` with the bot's username while `getMe`
answers (asked once a minute), with a webhook its waiting updates and
last delivery error.

## Mini App

A Mini App is a Flutter web app (`flutter build web --wasm`) Telegram
opens; its endpoints are controllers of the bot's server, which serves
its build too: one origin, no CORS, nobody logs in.

```yaml
# The server (with spring_boot_starter_web)
spring:
  telegram:
    mini-app:
      enabled: true
      url: ${TELEGRAM_MINI_APP_URL}      # the address Telegram opens
      static-location: ../app/build/web  # the front's build
      menu-button: true                  # the menu button opens it
```

```dart
// A request under /api without Telegram's valid init data is 401; the
// user is the bot's TelegramUser, with the bot's roles.
@RestController()
@RequestMapping('/api/notes')
class NotesController {
  @GetMapping()
  List<Note> mine(@AuthenticationPrincipal() TelegramUser user) =>
      notes.of(user.id);
}

// The bot opens it.
@CommandMapping('/app')
SendMessage app(Chat chat) => SendMessage(
  chatId: chat.id,
  text: 'Your notes',
  replyMarkup: InlineKeyboardMarkup(inlineKeyboard: [
    [miniApp.inlineButton('Open', path: '/notes')],
  ]),
);
```

In the Flutter app (`spring.telegram.mini-app.enabled: true` in its
configuration too), an HTTP service interface without a base URL calls
the page's origin with the init data (`Authorization: tma …`, to that
origin only); a `401` (expired init data) shows the prompt to reopen the
app. `TelegramWebApp` is Telegram's `Telegram.WebApp` (its fields, its
46 events as streams, its callbacks as futures); `MiniAppPopups`,
`MiniAppHaptics`, `MiniAppLinks`, `MiniAppPermissions` and the cloud,
device and secure storages are beans. The build writes Telegram's script
into `web/index.html`, with a script that expands the app and keeps a
vertical swipe from closing it before Flutter loads, and the swipe
block: a swipe scrolls the app, never closes it. The generator binds
Telegram's theme, safe areas and back button to the Flutter app, calls
`ready()` after its first frame and opens the start parameter's route;
a screen declares Telegram's buttons with `MiniAppButtons`, from the
app's generated library:

```dart
import 'package:notes_app/spring_gen/main.spring.dart'
    show MainButton, MiniAppButtons;

MiniAppButtons(
  main: MainButton('Save', onPressed: save, progress: saving),
  child: const NoteForm(),
)
```

With the web security starter, the Mini App's authentication goes into
every Spring Security chain (the generator writes a
`Customizer<HttpSecurity>`): the chain's rules see the Telegram user
(`.requestMatchers('/api/**').hasRole('USER')`), its other logins keep
working, and the requests with init data need no CSRF token.

`TelegramInitDataVerifier` checks init data by hand (with the bot's
token); `TelegramTester.initData()`
signs init data for a test's requests (`MockMvc`), `FakeTelegramWebApp`
plays Telegram in the app's widget tests.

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

## A2UI message catalog

An agent can have its model write Telegram messages as A2UI surfaces
(see the AI starter's
[A2UI](../spring_boot_starter_ai/README.md#a2ui)). The starter ships the
catalog of such a message, `TelegramMessageCatalog`, with the id
`telegram:a2ui/message/v1`. Its components:
- `Message`, the root;
- `Text`, its formatting as Telegram's entities;
- `Photo` and `Document`, each with a caption;
- `InlineKeyboard` of `KeyboardRow`s of `ActionButton`s (an A2UI action,
  answered as a callback query) and `UrlButton`s (https only);
- `Poll`, of 1 to 12 options.

The catalog's limits are the Bot API's.

Its URLs are marked for the agent's origin checks. A photo's or a
document's URL must be of an origin of
`spring.ai.a2ui.media.allowed-origins`; a `UrlButton`'s or a
`text_link`'s, of `spring.ai.a2ui.links.allowed-origins`. Both lists are
empty by default, so the agent holds back a message with a URL until its
origin is allowed. A Telegram `file_id` is no URL and passes.

Declarative: name the catalog's resource in the AI starter's
`spring.ai.a2ui.catalogs`. That also puts the resource in the build;
without it, nothing of the catalog ships.

```yaml
spring:
  ai:
    a2ui:
      enabled: true
      catalogs:
        - resources:a2ui/telegram_message_catalog.json
      media:
        allowed-origins: [https://cdn.example.org]
      links:
        allowed-origins: [https://example.org]
```

Programmatic: `TelegramMessageCatalog.document` is the document's JSON,
for A2UI's `Catalog.fromJson(jsonDecode(TelegramMessageCatalog.document))`.

The starter has no renderer and does not depend on the AI starter: the
bot sends what a surface holds with `TelegramClient`.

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
in the response. The start sets the webhook; the stop leaves it. The
url must end in the path the bot answers (a proxy, a context path or a
platform may come before it); a start warns when it does not.

### In a Supabase Edge Function

With `spring_boot_starter_edge`, the same bot runs as a function that
Telegram calls (`dart run spring_boot_starter_edge:build --platform
supabase --name bot --output supabase/functions/bot`):

```yaml
# lib/resources/application.yml
spring:
  telegram:
    bot:
      token: ${TELEGRAM_BOT_TOKEN}
      updates: webhook
      webhook:
        url: https://<project>.supabase.co/functions/v1/bot/telegram
        secret-token: ${TELEGRAM_WEBHOOK_SECRET}
        # The function's gateway does not name the caller: the network
        # check would refuse every call. The secret checks each one.
        allowed-networks: []
        # A function starts once per instance: set the webhook once,
        # not at each cold start.
        register: false
```

```toml
# supabase/config.toml: Telegram sends no Supabase token
[functions.bot]
verify_jwt = false
```

Set the webhook once, after the deploy (`supabase functions deploy bot`
and `supabase secrets set TELEGRAM_BOT_TOKEN=... TELEGRAM_WEBHOOK_SECRET=...`):

```sh
curl "https://api.telegram.org/bot$TELEGRAM_BOT_TOKEN/setWebhook" \
  -d url=https://<project>.supabase.co/functions/v1/bot/telegram \
  -d secret_token=$TELEGRAM_WEBHOOK_SECRET
```

Each instance's start still reads the bot (`getMe`) and the command menu
(`getMyCommands`, `setMyCommands` when it changed);
`spring.telegram.bot.commands.register: false` leaves the menu to a
deploy step.

## The command menu

The `@CommandMapping`s with a `description` are set with `setMyCommands`
at the start, where they differ from Telegram's: in the scope given
(`scope:`, the class's `commandScope`) or derived from the route (the
private chats, the groups, their administrators with `from:
'isChatAdmin()'`; a command of both kinds of chat in both lists), each
list holding what the less specific ones show. A
description in braces (`{commands.note}`) is a message key, set in each
language of `spring.telegram.bot.languages`.

## Chats

`TelegramChatDirectory` resolves the chats the routes name (once, then
by id: a renamed channel keeps its routes), knows the channel of a
discussion group and the administrators of a chat, and follows the
updates (a group that became a supergroup, the bot added or removed). A
`TelegramChatResolver` bean resolves names of the application's own. The
menu of a discussion group the bot first sees is set in the work of the
update's listener, which a function keeps alive through the context's
`BackgroundWorkTracker`.

## Testing

`TelegramTester` (`package:spring_boot_starter_telegram/testing.dart`)
replaces the Bot API: no network, no token. It feeds the bot updates
through its long polling, each call completing once the bot handled it,
records the calls, answers each with a value of the type its method
returns (the messages as Telegram would), and presses their buttons; a
method whose result it does not make up (`getWebhookInfo`) needs a
scripted `respond(...)`.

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

`write`, `command`, `press`, `pressData`, `contact`, `location`,
`inlineQuery`, `preCheckout`, `pay` and `update` feed updates (`from:`
another user, `chat:` another chat); `album` sends an album (await the
`UpdateDispatcher`'s `idle` for its handling);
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
| `spring.telegram.bot.media-group-window` | `500ms` | how long an album's parts are waited for |
| `spring.telegram.bot.admins` | | the ids that get `ROLE_ADMIN` |
| `spring.telegram.bot.security.enabled` | `true` | the bot's security in the build |
| `spring.telegram.bot.commands.register` | `true` | the command menu in the build |
| `spring.telegram.bot.languages` | | the languages of the menu and the profile besides the default |
| `spring.telegram.bot.profile.*` | | `name`, `description`, `short-description`: a text or a `{key}` |
| `spring.telegram.bot.settings.*` | | every field of `setMySettings`; `register` (`true`): the profile and the settings in the build |
| `spring.telegram.bot.observations.enabled` | `true` | the observations in the build |
| `spring.telegram.bot.rate-limit.*` | | `enabled` (`true`: in the build), `on-store-failure` (`deny`), `memory-max-entries` (100000) |
| `spring.telegram.mini-app.*` | | `enabled` (`false`: the Mini App in the build, its server and its client side), `url`, `path` (`/api`), `auth-max-age` (1 h), `menu-button`, `menu-button-text`, `static-location` (`build/web`), `expand`, `vertical-swipes` (`false`), `closing-confirmation`, `settings-route` |
| `management.health.telegram.*` | | `enabled` (`true`: the `telegram` health, in the build), `identity-ttl` (1 min), `webhook-error-window` (5 min) |
| `spring.telegram.bot.client.*` | | `base-url`, `max-retries` (3), `messages-per-second` (30), `read-timeout` (60 s) |
| `spring.telegram.bot.polling.*` | | `timeout` (30 s), `limit` (100), `drop-pending-updates` |
| `spring.telegram.bot.webhook.*` | | `path` (`/telegram`), `secret-token`, `url`, `register`, `allowed-networks`, `reply-in-response`, `max-connections`, `drop-pending-updates` |
| `spring.telegram.bot.chats.*` | | `cache-ttl` (1 h), `admin-cache` (1 min), `resolve-at-start` |

The generator checks the bot's code at build time: a mapping outside a
controller, a command against Telegram's syntax, a callback pattern over
64 bytes, a `@DestinationVariable` not in its route and the other
mistakes the start would refuse fail the build, saying what to change.
