# The design of the starter

What the owner decided, and the reasoning, as of 2 December 2026. The
requirements built from it are the [specification](spec.md); Telegram's
facts are in the other pages of this folder.

## Decided (the owner, 2 December 2026)

- **A package of the repository, not on pub.dev:** a git dependency,
  as `spring_search_dart`, in the family's version.
- **Two hostings, one application:** `spring.telegram.bot.hosting` is
  `telegram` (Telegram Serverless) or `self`; `telegram` was decided as
  the default, `self` is the default until Serverless is done.
  - `telegram`: the build writes `tgcloud/` (the handlers, the
    application's bundle, `tgcloud.jsonc`); the Bot API goes through the
    platform's `api`, HTTP through its `fetch`, data through its `db`; no
    token.
  - `self`: the VM, AOT or WebAssembly; `token` required; `updates:
    polling` (default, no public address) or `webhook` (with a
    `secret-token`, or the start stops).
  - What one hosting does not use is left out of its build.
- **WebAssembly first:** Telegram Serverless has no WebAssembly, so only
  that build is JavaScript; everything else stays WebAssembly first.
- **The bot first, Mini Apps later.** The Mini App's front is Flutter
  web (`--wasm`) in `static/`; its endpoints are in the same server
  bundle as the bot.
- **One starter for both.** The bot's modules are
  `ModulePlatform.server` (never in an app or a browser), the Mini App
  client's `ModulePlatform.web`; the few lines that need Flutter are
  written by the generator into the Flutter application's generated code,
  so the starter stays pure Dart and the Flutter starter knows nothing of
  Telegram.
- **No project layout is prescribed:** bot and Mini App live where the
  application keeps them; only the bot's code must import no Flutter.
- **The default hosting is `self` until Telegram Serverless is done**
  (no access yet); then `telegram`, as decided first.
- **Init data is valid for 1 hour** by default.
- **Tests start self-hosted** (no Serverless access yet): long polling
  and a bot of the test environment.
- **The message-mapping base lives in the Telegram starter** (the
  annotations `@MessageMapping`, `@Payload`, `@DestinationVariable`,
  `@Header`, `@MessageExceptionHandler`, and the engine that finds and
  calls the annotated methods); decided on 3 December 2026 that it stays
  there and is shaped for the bot, not kept for another protocol.
- **`@BotController` extends `Controller`,** as `@RestController` does:
  the stereotype stays, and it marks the class's methods as bot handlers
  whose return values are replies.
- **A swipe never closes the Mini App,** fixed in the starter and on by
  default, not left to each application (the documentation site and
  another app of the family had the bug): APP-16.
- **No third-party Telegram library:** the starter reads and writes the
  Bot API itself.

## Decided (the owner, 3 December 2026)

- **One server for the bot and its Mini App:** the bot is a server
  already, so the same process serves the bot (polling or webhook), the
  Mini App's endpoints and the Mini App's Flutter build as static
  resources, on one port and one origin. No CORS, no base URL for the
  app's client: it calls the origin of its own page. A front hosted
  elsewhere stays possible, but is not the main path.
- **One project as the main example:** one package with the server's
  entry (`bin/main.dart`) and the Flutter app's (`lib/main.dart`), the
  code split into the bot's, the app's and the shared folders, each entry
  with its own `@ComponentScan` root; a workspace with a shared package
  works the same. What both sides share is any pure Dart: data classes,
  enums, validation constraints, HTTP service interfaces, constants,
  rules.
- **`TelegramUser` is a bean of the update's or the request's scope:**
  a singleton (a controller, a service) gets the current user through a
  `@Lookup` method, an `ObjectProvider<TelegramUser>` or a scoped proxy
  injected like any bean, as Spring does with request-scoped beans; a
  bot handler may also take it as a parameter. Setter injection does not
  help: it runs once, as the constructor does.
- **Routes by an update's type are `@UpdateMapping`** (`update:`,
  `fallback:`), the bot's own kind of `@MessageMapping`, as
  `@CommandMapping` is.
- **`@BotController` attributes** (3 December 2026): `name`, `chats`
  (`private`, `group`, `discussion`), `channels` (ids, `@username`s,
  placeholders), `from`, `callbackPrefix`, `commandScope`; a method
  narrows them. `@ChannelPostMapping` for a channel's posts,
  `@LinkedChannel` for the channel of a discussion group. Chats are
  resolved by a chain and kept current by an observer of the updates;
  every behaviour is a chain, an observer or an advisor, never a branch
  over kinds.
- **The Mini App's URL is always set** (`spring.telegram.mini-app.url`,
  from an environment variable): deriving the server's public address
  (from the webhook's URL, the local network) is too much for now; to
  think over later.

```yaml
spring.telegram.bot:
  hosting: self            # self (default for now) | telegram
  # with hosting: self only
  token: ${TELEGRAM_BOT_TOKEN}
  updates: polling         # polling (default) | webhook
  webhook:
    path: /telegram
    secret-token: ${TELEGRAM_WEBHOOK_SECRET}
```

## Proposed architecture

```
update source ─► decoding ─► dispatcher ─► arguments ─► handler ─► return value ─► TelegramClient
polling/webhook   Update      destination   resolver     @Command…    handler        RestClient
(Serverless)                  + type        chain        @Callback…   chain
                                                         errors ─► @MessageExceptionHandler
```

1. **The Bot API model, the starter's own.** A tool under `tool/` reads
   the official page into a schema snapshot (`telegram_bot_api_10.5.json`, kept in
   the repository) and writes plain Dart classes with `fromJson`/`toJson`
   on `dart:convert`: fast, WebAssembly and JavaScript safe, no
   reflection. Unknown fields of newer versions are skipped; an unknown
   update kind arrives as a raw `Update`. Ids fit in 52 bits.
2. **`TelegramClient`** on an HTTP service interface (`@HttpExchange`): JSON and multipart;
   `InputFile` as a `file_id`, a URL or bytes (`attach://`). `ok: false`
   is a `TelegramApiException` (`error_code`, `description`,
   `parameters`), with subtypes: `retry_after` (waited and retried through
   resilience), a migrated chat, a message too old to edit, a message not
   modified. A limiter for outgoing messages (30 a second).
3. **Update sources.** Long polling: `getUpdates` with the offset
   confirmed after processing, `timeout`, `allowed_updates`. Webhook: a
   web starter endpoint, the secret header compared in constant time,
   Telegram's subnets optionally, `200` at once, a handler's answer in the
   webhook's response when it can. The start sets or deletes the webhook;
   `allowed_updates` is what the generator finds handled.
4. **The dispatcher on spring-messaging:** `@MessageMapping` and its
   composed annotations, as `@GetMapping` is `@RequestMapping`'s:
   - `@CommandMapping('/note', description:, scope:, ephemeral:)`: the
     leading `bot_command` entity, `@this_bot` stripped, commands for
     other bots in groups ignored; the rest is the `@Payload`; a deep link
     is `/start` with its parameter.
   - `@CallbackMapping('delete:{id}')` on `callback_data`;
     `game_short_name` routed apart.
   - `@TextMapping('Help')`: the reply keyboard's text buttons.
   - `@InlineQueryMapping`, `@WidgetQueryMapping`.
   - `@MessageMapping()` without a destination routes by the parameter's
     type (`Contact`, `UsersShared`, `PollAnswer`, `PreCheckoutQuery`, …);
     `update:` picks one of the seven kinds of `Message` update.
   - The generator finds the handlers as it finds web controllers: no
     reflection, unused ones tree-shaken.
5. **Arguments**, a chain of resolvers: `Update`, `Message`,
   `CallbackQuery`, `Chat`, `@AuthenticationPrincipal TelegramUser`,
   `@DestinationVariable`, `@Payload` (ConversionService, `@Valid`),
   `Locale` from `language_code` (MessageSource), `TelegramClient`.
6. **Return values**, a chain of handlers: `String` (a message to the
   chat; for a press, `answerCallbackQuery`'s text), any Bot API method or
   a list of them, `CallbackAnswer`, `EditMessage` (by `chat_id` and
   `message_id` or `inline_message_id`, as `callback_query_mode` gives),
   `Ephemeral`, `InlineQueryAnswer`, `PreCheckoutAnswer`,
   `ShippingAnswer`, `void`.
7. **Around every handler:** `answerCallbackQuery` when the handler did
   not answer; warnings near the 10-second pre-checkout and 15-second
   ephemeral limits; `@MessageExceptionHandler` in the controller and in
   `@ControllerAdvice`; interceptors (logs, actuator metrics, per-user
   rate limits); one chat in order, chats in parallel; the command menu
   from the annotations (languages through MessageSource, scopes).
8. **Security:** `from` is the principal (`@PreAuthorize`, roles and
   admins from properties, chat admins checked with a cache).
   `callback_data` and text are untrusted: the documentation shows the
   owner check. Options: signed callback data (a short HMAC within 64
   bytes), a store for data longer than 64 bytes. Our own escaping for
   MarkdownV2 and HTML and an entity builder (UTF-16 offsets, as Dart's
   strings).
9. **Tests:** a `TelegramTester` replacing the Bot API over HTTP and
   feeding updates; both styles.

Not in the first core: conversation state (multi-step dialogs), Mini
Apps. The rest of the API is there from the start, as the client is
generated whole.

## A sketch of the API

```dart
@BotController()
class NotesBot {
  NotesBot(this.notes);

  final NoteRepository notes;

  @CommandMapping('/note', description: '{commands.note}')
  Future<SendMessage> note(
    @Payload() @NotBlank() String text,
    Message message,
    @AuthenticationPrincipal() TelegramUser user,
  ) async {
    final saved = await notes.save(Note(userId: user.id, text: text));
    return SendMessage(
      chatId: message.chat.id,
      text: 'Saved: $text',
      replyMarkup: InlineKeyboard([
        [InlineButton.callback('Delete', 'delete:${saved.id}')],
      ]),
    );
  }

  @CallbackMapping('delete:{id}')
  Future<CallbackAnswer> delete(
    @DestinationVariable() int id,
    @AuthenticationPrincipal() TelegramUser user,
  ) async {
    final note = await notes.findById(id);
    if (note == null || note.userId != user.id) {
      return const CallbackAnswer('Not your note', showAlert: true);
    }
    await notes.delete(note);
    return const CallbackAnswer('Deleted');
  }

  @MessageMapping()
  String contact(Contact contact) => 'Saved ${contact.phoneNumber}';
}
```

## Open

1. **Routing:** events only (`@EventListener` with conditions), or the
   spring-messaging dispatcher above (proposed: Telegram needs routes by
   destination and by type, and spring-messaging is a gap of the Spring
   parity planned with STOMP anyway).
2. **The model:** generated by a tool into code kept in the repository,
   with the schema snapshot (proposed).
3. **Property names:** `spring.telegram.bot.*` (proposed).
4. **Albums under `hosting: telegram`:** each message of an album is its
   own call; putting them together needs the store.
5. **Conversation state:** a scope per chat, or the repository.
6. **A local Serverless runner:** the generated `tgcloud/` with a stand-in
   `sdk` (the real Bot API by token or a fake, a local SQLite), possibly in
   Docker; Telegram has none.
