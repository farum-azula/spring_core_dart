# Specification: the bot

Part of the [specification](spec.md). Telegram's facts behind each
requirement are in [bot-api.md](bot-api.md),
[keyboards-and-callbacks.md](keyboards-and-callbacks.md),
[commands-and-settings.md](commands-and-settings.md) and
[messages.md](messages.md).

## Phase 1

### BOT-1. The Bot API model

- Every type of Bot API 10.5 (updates, messages, keyboards, inline,
  payments, …) is a Dart class with `fromJson` and `toJson` on
  `dart:convert`, written by `tool/telegram_bot_api.dart` into
  `lib/spring_gen/telegram_bot_api/` from a schema snapshot
  (`tool/telegram_bot_api/telegram_bot_api_10.5.json`) the tool reads
  from the official page. The snapshot is kept, so a new version is a
  diff of it.
- Field names are Dart's (`chat_id` → `chatId`); optional fields are
  nullable; `True` fields are `bool`; unions (`ChatMember`,
  `MessageOrigin`, `MaybeInaccessibleMessage`, `InputMedia`, the
  `InlineQueryResult` and `BotCommandScope` kinds, …) are sealed classes
  chosen by their discriminator.
- Unknown fields are ignored; an unknown union kind decodes as an
  `Unknown…` value that keeps the raw map; an `Update` of an unknown kind
  is delivered as `Update` with its raw map.
- Ids are `int` (at most 52 significant bits, safe in JavaScript).
- No reflection, no `dart:mirrors`; WebAssembly and JavaScript safe.

### BOT-2. `TelegramClient`

- A bean with one method per Bot API method (about 197), typed
  parameters and results, generated with the model; plus
  `call<T>(String method, Map<String, Object?> parameters)` for a method
  newer than the model.
- Requests: JSON, or `multipart/form-data` when an `InputFile` holds
  bytes; `InputFile.id(fileId)`, `InputFile.url(uri)`,
  `InputFile.bytes(data, name)` (`attach://` written by the client);
  `download(fileId)` (`getFile` and the file's bytes, up to 20 MB).
- Base URL `https://api.telegram.org`; `spring.telegram.bot.environment:
  test` adds `/test` to every path.
- `ok: false` throws `TelegramApiException` (`errorCode`, `description`,
  `method`, `parameters`) or a subtype: `TelegramRetryAfterException`
  (`retryAfter`), `TelegramChatMigratedException` (`migrateToChatId`),
  `TelegramMessageNotModifiedException`,
  `TelegramMessageTooOldException`, `TelegramForbiddenException` (403:
  blocked by the user, kicked). Subtypes are chosen by a chain of
  classifiers on `error_code` and `description`, extensible by beans.
- `retry_after` is waited and the call repeated (at most
  `spring.telegram.bot.client.max-retries`, default 3) by the client.
- Outgoing messages go through a limiter: 30 a second in all
  (`spring.telegram.bot.client.messages-per-second`).
- The token is in the `telegram` group's base URL: the RestClient's
  debug log shows it (debugging needs it); at any other level it never
  appears, a connection error's text showing `bot***` instead.

### BOT-3. Long polling (`updates: polling`, the default with `self`)

- `getUpdates` with `timeout` (`spring.telegram.bot.polling.timeout`,
  default 30 s), `limit` (default 100) and `allowed_updates` (HOST-3).
- The offset is confirmed only after the batch was handled, so a crash
  re-delivers it; an update whose handler failed is logged and confirmed
  (no loop on a poisoned update).
- On start the webhook is deleted (`deleteWebhook`, pending updates kept
  unless `drop-pending-updates: true`); a `409` (another instance
  polls) fails the start with what to do.
- Stops with the context; a long poll in flight is abandoned.

### BOT-4. Webhook (`updates: webhook`)

- Needs the web starter, which the application adds (the Telegram
  starter does not depend on it: its server would start in every bot);
  without it the start stops naming the dependency (the generator's part
  makes it a build error).
- A `POST` endpoint at `spring.telegram.bot.webhook.path` (default
  `/telegram`), a `HandlerMapping` before the controllers and the static
  resources. `secret-token` is required (1–256 of `A-Za-z0-9_-`), or the
  start stops; the `X-Telegram-Bot-Api-Secret-Token` header is compared
  in constant time; a mismatch is `401` with nothing logged of the
  header.
- `allowed-networks` (default Telegram's 149.154.160.0/20 and
  91.108.4.0/22, an IPv4 address in IPv6 form included; empty turns the
  check off) rejects other sources with `403`, before the secret is
  read; behind a proxy, the forwarded headers rules of the web starter
  apply. A body over 1 MiB is `413`, one that is no update `400`; after
  the stop, `503`.
- The update is acknowledged with `200` once handled, a failed handler
  included (logged), so Telegram does not send it again; the last call
  of a handler's answer (BOT-9) is written into the response body as a
  method call when `webhook.reply-in-response: true` (default), saving a
  request. A call before it is made first, so the order holds; a call
  that uploads a file is always made; the result of the one in the
  response is not known.
- On start `setWebhook(url: webhook.url, secret_token, allowed_updates,
  max_connections (default 40), drop_pending_updates)` when `webhook.url`
  is set (a warning when it is not, or when its path is not `path`);
  `register: false` leaves the webhook to the operator. It is not
  deleted on stop: the next instance of a deployment keeps receiving.

### BOT-5. Bot controllers, found by the generator

- `@BotController` marks a class of bot handlers. It extends
  `Controller`, as `RestController` does in `spring_web_dart`: the class
  stays a `@Controller` bean (constructor injection, a singleton serving
  every chat), and the annotation adds what `@RestController` adds for
  the web: its methods' return values are the replies (BOT-9). Its
  attributes apply to every method of the class, as a class's
  `@RequestMapping` does to a web controller's:
  - `name` — the bean's name, as `@Controller`'s;
  - `chats` — `ChatType.private`, `ChatType.group` (any group the bot is
    in, group or supergroup, channels' comments included),
    `ChatType.discussion` (a channel's comments only: a supergroup linked
    to a channel, `linked_chat_id`);
  - `channels` — for comments, the discussion groups of these channels;
    for `@ChannelPostMapping`, these channels: ids (`-100…`), `@username`s
    or `${…}` placeholders of the configuration;
  - `from` — a SpEL condition on the sender (`isChatAdmin()`,
    `hasRole('ADMIN')`);
  - `callbackPrefix` — put before every `@CallbackMapping` pattern of the
    class (`mod` + `unban:{id}` is `mod:unban:{id}`), so two controllers'
    callback data never meet;
  - `commandScope` — the menu of the class's commands (BOT-11).

  A method narrows them, never widens: `chats` and `channels` are the
  intersection of the class's and the method's, both `from`s must hold,
  the method's `commandScope` replaces the class's. A contradiction stops
  the start, saying which: an empty intersection, a channel post in a
  class of private chats, `from` on a route without a sender.
- `@BotControllerAdvice` (extends `ControllerAdvice`) holds
  `@MessageExceptionHandler`s for every bot controller (BOT-12).
- The mapping annotations are marked `@BeanMethodAnnotation()`, as the
  web starter's `@GetMapping` and the others are. So the generator
  records each annotated method of a bean in its
  `BeanDefinition.annotatedMethods`: an `IntrospectedMethod` with the
  method's annotations, every parameter (name, full `TypeInfo`,
  annotations), the result type, and a generated `invoke` function that
  calls the method (no reflection). No registry of its own.
- At start a `TelegramMessageHandler` bean does what the web starter's
  `RequestMappingHandlerMapping` does: it reads the methods of the
  `@Controller` beans (`@BotController` is one), compiles the routes
  (BOT-6) and a binder per parameter (BOT-7), works out what is handled
  (HOST-3) and the commands (BOT-11), and stops the start with the whole
  list of problems.
- A plain `@Controller` works the same, without the class attributes, as
  a `@GetMapping` does on a `@Controller` or a `@RestController`. A
  mapping on a method of a class that is no controller (`@Service`,
  `@Component`) is a build error whose fix is `@BotController()`.
- A handler method may be sync or async; it is called in the update's
  zone, with the update's principal (BOT-10).
- Build errors (the generator's part, the same as the start's): a
  mapping on a private or static method, or in a class that is no
  controller; a `@CallbackMapping` pattern that cannot fit in 64 bytes or
  is malformed; a command that breaks Telegram's syntax (1–32,
  `[a-z0-9_]`); two handlers with the same destination, kind and filters;
  a `@DestinationVariable` not in the pattern; a parameter role
  (`@Payload`, `@LinkedChannel`, ...) off a handler; a `@LinkedChannel`
  that is no `Chat`, or a `Chat` a route outside comments cannot fill;
  `from:` on a channel post, or without the bot's security; `updates:
  webhook` without the web starter. A parameter no resolver can supply
  stops the start (the application's resolvers are beans).

### BOT-6. The dispatcher (spring-messaging)

The update is matched against the handlers in this order; the first
that matches handles it:

1. **Commands** — `@CommandMapping('/note', description:, scope:,
   ephemeral:, menu:)`: a `message` whose first entity is a
   `bot_command` at offset 0. `@this_bot` is stripped; a command for
   another bot in a group is not ours (it falls through to 4). The text
   after the command (trimmed) is the payload. A deep link arrives as
   `/start <parameter>` (private) or `/start@bot <parameter>` (group);
   `@CommandMapping('/start')` gets the parameter as its payload.
2. **Callbacks** — `@CallbackMapping('delete:{id}')`: a `callback_query`
   whose `data` matches the pattern (`{name}` a segment without `:`,
   `{name:regex}` with a pattern, `*` the rest). `game_short_name` matches
   `@CallbackMapping.game('name')`.
3. **Text** — `@TextMapping('Help')`: a `message` whose whole text equals
   the value (the reply keyboard's text buttons) or matches
   `@TextMapping.matching('...')`.
4. **Inline and widget queries** — `@InlineQueryMapping(query:
   'find {term}')` (`inline_query.query`; a variable takes the rest of the
   line; without `query:`, any query), `@WidgetQueryMapping(data:
   'vote:{option}')` (`widget_query.data`, segments between colons). Their
   answers are `AnswerInlineQuery` and `AnswerWidgetQuery`; phase 2 adds
   `InlineQueryAnswer` (BOT-13).
5. **By type** — `@UpdateMapping()`: the handler's
   payload parameter type picks the update or the message's content:
   `Contact`, `Location`, `UsersShared`, `ChatShared`, `WebAppData`,
   `List<PhotoSize>`, `Document`, `Voice`, `Poll`, `PollAnswer`,
   `ChatMemberUpdated`, `ChatJoinRequest`, `PreCheckoutQuery`,
   `SuccessfulPayment`, `MessageReactionUpdated`, `ChatBoostUpdated`,
   `BusinessConnection`, … any payload type of an update or content field
   of a message. `update:` picks one of the seven `Message` updates
   (`message` by default). A payload `String` is a text message no command
   or text mapping took.
6. **Fallback** — `@UpdateMapping(fallback: true)` gets what nothing
   else took; without one the update is logged at debug and dropped.

7. **Channel posts** — `@ChannelPostMapping(channels:, text:, pattern:,
   edited:)`: a `channel_post` (or, with `edited: true`, an
   `edited_channel_post`) of a channel the bot administers; `Message post`
   and `Chat channel` are its arguments. A post has no sender (only
   `sender_chat`): it runs anonymous, and `from:` on it stops the start.

Filters on any mapping: `chats:`, `channels:`, `from:`, `topic:` (as the
class's, narrowing them). Each filter is a condition object made by a
chain of `RouteConditionFactory` beans, and a class's and a method's
conditions combine, as Spring's `RequestCondition`s do: a new filter is a
new factory, not a branch in the router. Several handlers of one
destination are a start error unless their filters exclude each other.

**Chats and channels.** A `channels:` value becomes a chat through a
chain of `TelegramChatResolver` beans (the application's first): a number
is the id, a `@username` is looked up with `getChat` (public chats only),
an application's resolver may read its own store. Routes compare ids,
through the `TelegramChatDirectory`: a cache of what is known of chats
(id and username, the channel a discussion group belongs to, the
administrators), filled by `getChat` and kept current by listening to the
updates (`TelegramUpdateEvent`): `my_chat_member` (the bot added,
promoted, removed), `migrate_to_chat_id` (a group became a supergroup and
changed id), a username seen in any update, `chat_member` (the
administrators changed). A renamed channel or a migrated group keeps its
routes without a restart; a `@username` taken over by another channel
does not get them (the routes compare the id it was resolved to).
`spring.telegram.bot.chats.*`: `cache-ttl` (what `getChat` gave, default
1 hour), `admin-cache` (default 1 minute), `resolve-at-start` (default
true; Telegram out of reach is a warning and a retry when needed, a name
that does not exist stops the start). A condition that asks the
directory (`ChatType.discussion`, `channels:`, `isChatAdmin()` in
`from:`) answers later; the others answer at once.

**What is asked for.** `allowed_updates` is the kinds the routes take
and `my_chat_member` (the directory's); a fallback asks for every kind.
`chat_member` comes only when a route takes it: Telegram sends it only
when asked, and the administrators' cache expires meanwhile.

Programmatic: a `BotRouter` bean (`command`, `callback`, `text`,
`textMatching`, `on`, `channelPost`, `fallback`; `inlineQuery` with the
inline queries of phase 2) registers the same routes with functions: each
method makes the mapping an annotation is (`command` a `CommandMapping`)
with a function endpoint, and the annotated methods become the same
registrations, so both go through one path (the compilers, filters,
security, menu, replies, ambiguity checks, advice). The routers come
after the annotated controllers, in their order (`@Order`). A function
takes the `BotContext` (`text`, `variable('id')`, chat, sender, client;
`on` also the typed value) and returns what a method returns; its result
type (inferred from the function) chooses the reply at the start, and a
type no reply takes stops it.

The events stay: every update is also published as an application event
(`TelegramUpdateEvent`, the payload typed) after it was handled, for
listeners that only observe.

### BOT-7. Arguments (a chain of resolvers)

| Parameter | Value |
|---|---|
| `Update` | the update |
| `Message`, `CallbackQuery`, `InlineQuery`, … | the update's payload |
| `Chat`, `User` | the chat and the sender of the payload |
| `@AuthenticationPrincipal() TelegramUser` | the principal (BOT-10) |
| `@Payload() T` | the payload: a command's or text's rest, a callback's data, converted by the ConversionService; `@Valid` checks it |
| `@DestinationVariable('name') T` | a variable of the matched pattern, converted |
| `@LinkedChannel() Chat` | in a channel's comments, the channel; a non-nullable one on a route that may run elsewhere stops the start, a `Chat?` is `null` there |
| `MediaGroup` | the album handled as one update (BOT-16) |
| `TelegramClient` | the client |
| `BotContext` | the update's chat, user, `reply()` helpers |

New resolvers are beans (`MessageArgumentResolver`), tried before the
built-in ones.

### BOT-8. Formatting

`Html.escape`, `MarkdownV2.escape` (and `escapeCode` inside code) and a
`FormattedText` builder (`plain`, `bold`, `italic`, `underline`,
`strikethrough`, `spoiler`, `code`, `pre`, `blockquote`, `link`,
`mention`, `customEmoji`, `newLine`; a piece is a `String` or another
`FormattedText`, whose formatting it keeps) that writes `entities`
(offsets in UTF-16 code units, as Dart's strings; sorted by where they
start, the enclosing first), so user text is never parsed as markup by
accident. Messages built by the starter use `entities`, not a parse mode.

### BOT-9. Return values (a chain of handlers)

| Returned | Sent |
|---|---|
| `void`, `null` | nothing |
| `String` | to a message: `sendMessage` to its chat (in its topic); to a callback: `answerCallbackQuery(text)` |
| `FormattedText` | as `String`, with entities |
| a Bot API method value (`SendMessage`, `SendPhoto`, `EditMessageText`, …) | executed |
| `List` of method values | executed in order |
| `CallbackAnswer(text, showAlert:, url:, cacheTime:)` | `answerCallbackQuery` |
| `EditMessage.text(…)`, `.caption(…)`, `.media(…)`, `.keyboard(…)` | edits the message of the callback, by `chat_id` and `message_id` or by `inline_message_id`, as the callback came (`callback_query_mode`) |
| `Reply.text(…)` | `sendMessage` replying to the update's message |
| `Stream<…>` of the above | sent as they come, by the reply of the elements' declared type (a method's `Stream<String>`; a `BotRouter` function's result type has no element type to read, so it returns a list) |

New handlers are beans (`BotReturnValueHandler`).

### BOT-10. Security

- With `spring_security_core` (a dependency of the starter), in the
  module `springBootStarterTelegramSecurityAutoConfiguration`
  (`spring.telegram.bot.security.enabled`, default on; `false` leaves it
  out of the build, and a `from:` or an `@AuthenticationPrincipal()` then
  stops the start): each update runs, its routing included, with a
  `TelegramAuthentication` whose principal is the sender (`TelegramUser`:
  `id`, names, `username`, `languageCode`, `isPremium`, `isBot`; `name` is
  the id); updates without a sender (channel posts) run anonymous. The
  `TelegramSecurityInterceptor` (the first `UpdateInterceptor`) puts it in
  the update's zone: two updates handled at once never see each other's.
- The authentication comes from the `TelegramAuthenticationConverter`
  chain (the application's first; the built-in one makes the sender's).
  Authorities: `ROLE_USER` for every sender; `ROLE_ADMIN` for the ids of
  `spring.telegram.bot.admins` (both with a `GrantedAuthorityDefaults`
  bean's prefix); more from `TelegramAuthoritiesMapper` beans.
  `@PreAuthorize` on handlers works; a denial answers a callback with
  "Access denied" (an alert) and a message with nothing (logged at info).
- `from:` is SpEL read by the `MethodSecurityExpressionHandler`, parsed
  at the start (a broken one stops it), evaluated for each update the
  route would take; it may read the principal's properties
  (`principal.id == 42`, `principal.languageCode`). Not met, the update
  goes to the other routes; failing to evaluate, it is not met (a
  warning).
- The current user is a bean too: `TelegramUser` in the scope of the
  update (`TelegramScopes.update`, `telegramUpdate`; the Mini App's
  request joins it in APP-5), behind a proxy, so a singleton gets it in
  its constructor and reads the current one on every use; a `@Lookup`
  method or an `ObjectProvider<TelegramUser>` work too. Outside an update
  it is an error that says so. Setter injection of the instance does not
  help (it runs once). A handler may also take
  `@AuthenticationPrincipal() TelegramUser`, `@CurrentSecurityContext()`
  or an `Authentication`.
- `isChatAdmin()` in SpEL checks the administrators of the update's chat
  through the `TelegramChatDirectory` (`getChatAdministrators`, cached for
  `spring.telegram.bot.chats.admin-cache`, default 1 minute, and dropped
  on a `chat_member` or `my_chat_member` change); an administrator who
  writes as the group is one; it is `false` in a private chat. SpEL does
  not wait, so the administrators are fetched before: by `from:`, and
  before a handler whose `@PreAuthorize`, `@PostAuthorize`, `@PreFilter`
  or `@PostFilter` reads it. Read elsewhere before they are fetched, it
  fails (never passes).
- The docs and the example show that `callback_data` and text are the
  user's input: the handler checks ownership.

### BOT-11. The command menu

- On start (`spring.telegram.bot.commands.register`, default true; the
  menu's module is left out of the build when false), the commands of the
  `@CommandMapping`s with `menu: true` (default) and a `description` are
  set with `setMyCommands`, grouped by `scope:` (the method's, else the
  class's `commandScope`, else derived from the route: no chats is
  `default`, `chats: [ChatType.private]` is `all_private_chats`,
  `ChatType.group` is `all_group_chats`, with `from: 'isChatAdmin()'`
  `all_chat_administrators`). A `from:` other than `isChatAdmin()` keeps a
  command out of the menu unless it has a scope: no scope says who meets
  it.
- Telegram shows a user the first list set for them, so each list holds
  what the less specific ones show (the private chats' and the groups'
  hold every chat's commands, the administrators' the groups'); a general
  scope with nothing of its own gets no list.
- `description` is a message key (`{commands.note}`) resolved in the
  default language and in each of `spring.telegram.bot.languages`
  (`[ru, pt-br]`), a plain text otherwise (set once, for every language).
  A key without a message, a description over 256 characters or more than
  100 commands in one list stop the start.
- Telegram has no scope for every discussion group: a command of
  `ChatType.discussion` (or of `channels:`) goes into the menu of each
  discussion group (`chat`, and `chat_administrators` when administrators
  have commands of their own, with its id) when the bot first sees it.
  No command ever shows in a channel (Telegram has no menu there).
- Only when they differ from `getMyCommands`, to spare calls; a list no
  longer wanted is deleted. Telegram out of reach is a warning.

### BOT-12. Callback answers and errors

- A callback whose handler sent no `answerCallbackQuery` is answered
  empty when the handler returns (or fails).
- `@MessageExceptionHandler` methods in the controller, then in
  `@BotControllerAdvice` beans, take the handler's exception; they return as
  handlers do (BOT-9). Without one, the exception is logged with the
  update's id, kind and chat (never the text) and the update is
  acknowledged.
- One chat is handled in order (`spring.telegram.bot.ordering:
  per-chat`, default), chats in parallel up to
  `spring.telegram.bot.concurrency` (default 64).

## Phase 2

- **BOT-13. Inline mode:** `@InlineQueryMapping` (and
  `BotRouter.inlineQuery`) returns `InlineQueryAnswer(results, cacheTime:,
  personal:, nextOffset:, button:)`, sent as `answerInlineQuery`; another
  update answered with one fails it. `ChosenInlineResult` by type
  (`@UpdateMapping()`, `BotRouter.on`). The 20 result kinds are the
  model's `InlineQueryResult*` classes, whose constructors set the
  `type`: no builders of their own.
- **BOT-14. Payments:** `SendInvoice` and `createInvoiceLink` are the
  model's methods (Telegram Stars: `currency: 'XTR'`, no provider);
  `PreCheckoutAnswer.ok()`/`.error(…)` and `ShippingAnswer.ok(options)`/
  `.error(…)` answer their queries, with a warning when a pre-checkout
  answer comes after 8 s (Telegram waits 10). `SuccessfulPayment` (a
  subscription's has `subscriptionExpirationDate`, `isRecurring`) and
  `RefundedPayment` by type. A filter on chats over updates that come
  from no chat (pre-checkout and shipping queries, inline queries,
  chosen results, poll answers, purchased paid media, shared widget
  queries) stops the start and the build: it would never hold.
- **BOT-15. Ephemeral replies:** `Ephemeral(text, replyMarkup:,
  replace:)` returned to a press sends with
  `EphemeralMessageParameters(callbackQueryId)` (the press still gets its
  empty answer), with a warning past 12 s (Telegram waits 15); to any
  other update it fails it. `CommandMapping(ephemeral: true)` (and
  `BotRouter.command(ephemeral:)`) sets the menu's `is_ephemeral`.
- **BOT-16. Albums:** while a handler of `MediaGroup` exists
  (`@UpdateMapping()` of it, `BotRouter.on`), the dispatcher collects the
  parts of one `media_group_id` of its kinds until none came for
  `spring.telegram.bot.media-group-window` (500 ms), in memory: each
  part's update is confirmed once collected (so long polling fetches the
  next parts; an album in the window is lost to a crash), and the album,
  holding its chat's place in the queue from its first part, is handled
  once, apart from the webhook request that brought it. Only the
  `MediaGroup` routes take an album; one none takes goes as its
  messages, one by one. `MediaGroup` has its `id`, its `messages` (by
  `message_id`) and the first `caption`.
- **BOT-17. Languages:** the framework has no locale type: the sender's
  language is `BotContext.language` (the client's `language_code`).
  `BotMessages.get('key', args:)` reads the message source in it
  (`pt-br` falls back to `pt`, then the default file); `text('{key}')`
  reads a text that is a key. `spring.telegram.bot.languages` (moved
  from `commands.languages`) are the languages of the menu and of the
  profile: `spring.telegram.bot.profile.name`, `description` and
  `short-description` (a text, or a key in braces read in the default
  language and each of the languages) are set with `setMyName`,
  `setMyDescription` and `setMyShortDescription` where they differ from
  `getMy…`'s; a text over Telegram's limit (64, 512, 120) or a key
  without a message stops the start.
- **BOT-18. Bot settings:** `spring.telegram.bot.settings.*` (every field
  of `setMySettings`: inline queries and their placeholder, groups,
  privacy, business, topics, `callback-query-mode`, …) are applied once
  at the start, only when one is set. The profile and the settings are
  one module, in the build unless `spring.telegram.bot.settings.register`
  is `false`; a bot without routes sets neither.
- **BOT-19. Metrics and health:** observations in the application's
  `ObservationRegistry` (nothing while it has no handler):
  `telegram.bot.updates` by `kind` (`album` for an album) and `outcome`
  (`handled`, `unhandled`, `error`), its duration the handler's time;
  `telegram.bot.api.calls` by `method` and `error` (Telegram's code,
  `io`, `none`), through `BotApiInterceptor`, a new extension point of
  the client. In the build unless
  `spring.telegram.bot.observations.enabled` is `false`. The actuator's
  `telegram` health (`spring_boot_actuator`): `UP` with the `username`
  while `getMe` answers (asked once a minute), `DOWN` with its error;
  with a webhook, the waiting updates and the last delivery error, and
  `DOWN` while updates wait after an error of the last 5 minutes;
  `UNKNOWN` for a bot without routes. `management.health.telegram
  .enabled=false` switches it off and leaves it out of the build.
- **BOT-20. Rate limits per user:** the web starter's `@RateLimiter`
  moved to `spring_boot_dart` (the web starter re-exports it) and is read
  on a bot's handlers too: on the method, its class (one bucket for all
  its methods), or a `BotRouter` route's `rateLimit:`. Keys: `user` (the
  sender; the chat without one), `chat`, `#{...}` (SpEL over the
  sender's authentication, with the bot's security), or the
  application's `BotRateLimitKeyResolver`s. A press past a limit gets an
  alert, a message a reply, "Too many requests: try again in N s"
  (`telegram.bot.rate-limited` in the messages, in the sender's
  language). The buckets live in the application's `RateLimitStore`,
  else in memory; a store out of reach refuses the update
  (`spring.telegram.bot.rate-limit.on-store-failure: deny`) or lets it
  through. A limit or a key that cannot work stops the start; with the
  limits out of the build (`spring.telegram.bot.rate-limit.enabled:
  false`) a `@RateLimiter` on a bot's handler stops it too.

## Tests

`TelegramTester` (in `spring_boot_starter_telegram/testing.dart`), for
`springBootTest(...)` (`overrides: [BeanOverride<BotApiTransport>(telegram)]`)
and `@SpringBootTest` (`@TestBean(type: BotApiTransport)`) alike:
- replaces the Bot API, the application's `BotApiTransport` (no network,
  no token: without a token only the transport would stop the start);
- `write(text, from:, chat:)`, `command('/note text')`, `press(button)`,
  `pressData(data)`, `contact(…)`, `location(…)`, `inlineQuery(query)`,
  `preCheckout(payload, amount:)`, `pay(payload, amount:)`,
  `update(Update)` feed updates through the bot's long polling, each
  completing once the bot handled it (its next `getUpdates` confirms
  it); `album(photos, caption:)` completes once the parts were
  collected (the `UpdateDispatcher`'s `idle` once the album was
  handled); a bot that does not poll fails the test with what to do;
- records the calls: `calls`, `callsOf('sendMessage')`, `messages` (as
  Telegram answered them, edits applied), `lastMessage`, `texts`,
  `callbackAnswer`, `edits`; the inline buttons of the bot's messages can
  be pressed; `clear()` forgets them;
- `respond('getChatAdministrators', …)` and `fail('sendMessage', code:
  429, retryAfter: 1)` script the Bot API's answers.

Every BOT requirement has tests on it; the example has a test of each
route, in both styles; the Bot API model has round-trip tests on recorded
JSON of every update kind.
