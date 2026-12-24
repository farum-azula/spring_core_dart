# Architecture

How the starter is built: its layers, its types and where an application
extends them. What it must do is in the [specification](spec.md)
([spec-bot.md](spec-bot.md), [spec-mini-app.md](spec-mini-app.md),
[spec-hosting.md](spec-hosting.md)); why, in [design.md](design.md).
Written on 3 December 2026, before the first line of code: names may
still change, the shape should not.

## Rules

- **Spring's shapes, the framework's mechanisms.** Every step is a chain
  of responsibility or a registry that a bean extends, as the web
  starter's argument resolvers and handler mappings are; no `if` over
  kinds of updates, sources or hostings in a class that would have to be
  edited for a new one ([docs/style.md](../../../../docs/style.md) of the
  repository).
- **One way to read a thing.** A route is read from its annotation in one
  place (the message handler), and everything else (the command menu,
  `allowed_updates`, metrics) asks that place, as the rate limiter asks
  the web router for its handlers.
- **Spring's names where Spring has the concept** (spring-messaging's
  `@MessageMapping`, `@Payload`, `@DestinationVariable`,
  `@MessageExceptionHandler`, `GenericMessage`, `MessageHeaders`);
  Telegram's names for Telegram's things (`Update`, `CallbackQuery`,
  `sendMessage`). Where the two meet, Telegram's keeps the name: its
  `Message` is the bot's daily bread, so spring-messaging's message is
  `GenericMessage` (Spring's name of its implementation).
- **Out of the build what is not used:** each hosting, update source and
  optional part is an auto-configuration module with a build switch and
  a module platform.

## The flow of an update

```
UpdateSource ──► UpdateDispatcher ──► TelegramMessageHandler ──► handler method
(polling,        per-chat order,      the update's zone,         arguments ◄─ MessageArgumentResolver chain
 webhook,        concurrency,         UpdateInterceptor chain    result    ─► MessageReturnValueHandler chain
 Serverless)     events, ack          (security first), routes:  errors    ─► @MessageExceptionHandler
                                      commands, callbacks, text, around    ─  MessageHandlerInterceptor chain
                                      by type, posts, fallback              │
                                                     TelegramClient ◄───────┘
                                                     BotApiTransport (HTTP, Serverless api, tester)
```

1. An **`UpdateSource`** brings updates and is told when each is done.
2. The **`UpdateDispatcher`** runs each update in order within its chat
   (chats in parallel, up to a bound), publishes `TelegramUpdateEvent`
   after it, and acknowledges it to its source, also when it failed.
3. The **`TelegramMessageHandler`** (spring-messaging's
   `SimpAnnotationMethodMessageHandler`, as the web router is
   `RequestMappingHandlerMapping`) runs the update in its zone
   (`BotContext.current`, the beans of the `telegramUpdate` scope),
   through the `UpdateInterceptor` chain (the bot's security first: the
   update's `SecurityContext`), finds the route (its conditions may ask
   the chat directory, so a match may come later) and calls the method:
   arguments from resolvers, the result to return value handlers,
   exceptions to exception handlers, interceptors around.
4. What is sent goes through the **`TelegramClient`**, whose
   **`BotApiTransport`** is HTTP with the token (`self`), the platform's
   `api` (`telegram`), or the test double.

## Library layout

One package, pure Dart. Each folder of `lib/src/` depends only on those
above it in this list. The spring-messaging base the bot is built on is
the core package `spring_messaging_core`, which the starter depends on
and re-exports.

| Folder | What | Module platform |
|---|---|---|
| `spring_gen/telegram_bot_api/` | the Bot API model and method classes, written by the tool | any |
| `api/` | hand-written around the model: `InputFile`, the exceptions and their classifiers, keyboards and buttons, `FormattedText` and escaping | any |
| `client/` | `TelegramClient`, `BotApiTransport`, `HttpBotApiTransport`, the send limiter, retries, token redaction | server |
| `bot/` | the bot's annotations, routes, argument resolvers, return value handlers, exception handling, interceptors | server |
| `updates/` | `UpdateSource`, long polling, the webhook endpoint | server |
| `dispatch/` | `UpdateDispatcher`: ordering, concurrency, zones, events, acknowledgement | server |
| `chats/` | `TelegramChatDirectory` (an observer of the updates), `TelegramChatResolver`, `KnownChat` | server |
| `security/` | `TelegramUser`, `TelegramAuthentication`, the converters and authorities, the update interceptor, `from:` and `isChatAdmin()`, the principal arguments, the `telegramUpdate` scope | server |
| `commands/` | the command menu kept in sync with the annotations | server |
| `settings/` | `BotSettingsRegistrar`: the profile (per language) and the settings set at the start | server |
| `observation/` | the observations of the updates and of the Bot API calls | server |
| `health/` | `TelegramHealthIndicator`, the actuator's `telegram` | server |
| `ratelimit/` | `@RateLimiter` on handlers: `BotRateLimitInterceptor`, the key resolvers | server |
| `mini_app/server/` | init data verification, its filter, the `TelegramInitData` argument | server |
| `mini_app/client/` | the `Telegram.WebApp` bridge, the init data on outgoing calls, the services | web |
| `serverless/` | phase 4: the platform's `api`, `fetch` and `db` behind the same interfaces | server |
| `testing/` | `TelegramTester`, `BotApiCall` (library `testing.dart`, not exported by the main one) | any |

Public libraries: `spring_boot_starter_telegram.dart` (everything an
application writes against), `testing.dart`, `spring_auto_configuration.dart`.

## `spring_messaging_core`: the spring-messaging base

| Type | Role | Spring (Java) |
|---|---|---|
| `GenericMessage<T>` | a payload and its `MessageHeaders` (a read-only map; `destination`, `destinationVariables`) | `org.springframework.messaging.Message`, `GenericMessage` |
| `@MessageMapping(destinations, …)` | the base mapping annotation; the bot's mappings extend it, as `@GetMapping` extends the web's `Mapping` | `@MessageMapping` |
| `@Payload()`, `@DestinationVariable('name')`, `@Header('name')`, `@Headers()` | parameter roles | same names |
| `@MessageExceptionHandler<T>()` | an exception handler method; the type argument names the exceptions it takes, with their subtypes | `@MessageExceptionHandler(types)` |
| `DestinationPattern` | `{name}`, `{name:regex}`, `*` over a destination with a separator (`:` for callback data), read into segments once as `PathPatternParser` does, matched a segment at a time (a variable within its segment) | `AntPathMatcher` / `PathPatternRouteMatcher` |
| `MessageArgumentResolver` | `bind(parameter, problems)` once at start: the `MessageArgument` that reads the parameter from each message, or `null` when it is not its own | `HandlerMethodArgumentResolver` (messaging) |
| `MessageReturnValueHandler` | `bind(returnType, problems)` once at start: the `MessageReturnValueAction` done with each result, or `null` | `HandlerMethodReturnValueHandler` |
| `MessageEndpoint` | what a route calls: a bean's method (`BeanMethodEndpoint`) or a router's function; `bind(arguments)` once at start gives the call of each message | `HandlerMethod` |
| `MessageHandlerInterceptor` | `bind(endpoint, problems)` once at start: the `MessageInterception` that runs around the calls of that endpoint (`preHandle`, `postHandle`, `afterCompletion`), or `null` when they are not its concern | `HandlerInterceptor` (Spring MVC) |
| `MessageEndpointRegistration` | a mapping and its endpoint: what an annotated method becomes and what a router registers | `RouterFunction`'s routes |
| `MethodMessageHandler` | in `afterPropertiesSet()`, turns the `annotatedMethods` of the `@Controller` beans into registrations, adds the routers', asks the route compilers for each mapping, binds every endpoint, binds every result type to a handler, indexes the routes by their routing keys (a bot's: the kinds of update), stops the start with the whole list of problems; per message it asks only the routes of its key, and awaits only the steps that answer later | `AbstractMethodMessageHandler` |

The parameter and result types come from the generated
`IntrospectedMethod` (`TypeInfo` of each parameter, `returnTypeInfo`), so
resolvers and handlers are chosen at start, never per message.

## `bot/`: routes

The bot's mapping annotations extend `MessageMapping`: `CommandMapping`,
`CallbackMapping`, `TextMapping`, `InlineQueryMapping`,
`WidgetQueryMapping` and `UpdateMapping` (routes by type and the
fallback). `@BotController` extends `Controller`;
`@BotControllerAdvice` extends `ControllerAdvice` and implements `ProtocolAdvice` (the bot's handler names it in `protocolAdviceTypes`, so no other handler reads it).

How a mapping becomes a route is not in the message handler: a
**`MessageRouteCompiler`** chain (the application's beans first) turns
each mapping, an annotation's or a `BotRouter`'s, into a `BotRoute`: its
kinds of update, its matcher and the conditions of its filters. Each
built-in kind is one compiler:

| Compiler | Kind and order | The destination of an update |
|---|---|---|
| `CommandRouteCompiler` | commands, 10 | the leading `bot_command` entity, `@this_bot` stripped; the rest of the text is the payload |
| `CallbackRouteCompiler` | callbacks, 20 | `callback_query.data` against the pattern, or `game_short_name` (`CallbackMapping.game`) |
| `TextRouteCompiler` | text, 30 | the whole text of a message |
| `QueryRouteCompiler` (one for inline queries, one for widget queries) | queries, 40 | `inline_query.query` (a variable takes the rest of the line), `widget_query.data` |
| `UpdateRouteCompiler` | by type, 50; the fallback, 60 | the payload parameter's type among the update's kinds and the message's contents; with `fallback: true`, anything no other route took |
| `ChannelPostRouteCompiler` | channel posts, 50 | a `channel_post` (or an edited one) of the route's channels |

An update becomes one `GenericMessage<Object?>` before routing: the payload is
the text a route reads (the rest of a command, a message's text or
caption, a press's data, a query; `null` for the other kinds), and its one
header, `telegramBotContext`, is the update's `BotContext` (the update,
its kind, chat, sender, command and message); a route's match adds
`destinationVariables`. Routing
asks the kinds in their order; within a kind, the destination index
(exact commands and texts in a map, patterns in a list) gives the route,
then the filters (`chats:`, `topic:`, `from:` as a compiled SpEL
condition on the principal). The routing table also answers what the
rest of the starter asks: the update kinds handled (`allowed_updates`),
the commands and their descriptions (the menu), the routes (metrics).

`BotRouter` (programmatic routes, BOT-6) is the base: each of its
methods makes a mapping object (the same class the annotation is) and a
function endpoint, a `MessageEndpointRegistration`. The annotated methods
become registrations too (the mapping found on the method, the method as
the endpoint), so one table holds both and one path compiles them; an
application's own kind of mapping is its own `MessageRouteCompiler` bean.

## `bot/`: arguments, results, errors, interceptors

- **`BotArgumentResolver`** (extends `MessageArgumentResolver`): the
  messaging base's own first (the message, its headers, `@Header()`,
  `@DestinationVariable()`), then the application's beans, then the
  bot's built-in ones, one class each:
  `Update`, the payload by type, `Chat` and `User`,
  `@AuthenticationPrincipal()`, `@Payload()` (through the
  `ConversionService`, `@Valid` through the `Validator`),
  `@DestinationVariable()`, `MediaGroup`, `TelegramClient`, `BotContext`.
  The framework has no locale type: the sender's language is
  `BotContext.language`, which `BotMessages` reads messages in.
- **`BotReturnValueHandler`**: `void`, `String` and `FormattedText` (a
  message to the chat, or a callback's answer text), a Bot API method
  value (executed), a list of them, `CallbackAnswer`, `EditMessage`,
  `Reply`, `Stream` of any of them, `Ephemeral`, `InlineQueryAnswer`,
  `PreCheckoutAnswer`, `ShippingAnswer`. The answers Telegram waits for
  warn when they come late, by `BotContext.age`: the time since the
  update came, its wait in its chat's queue included (the dispatcher's
  stopwatch). They send
  through `BotContext.send`: with the webhook's `reply-in-response`, the
  last call of the answer goes into the HTTP response (`WebhookReply`, in
  the update's zone) and a call that follows makes it first, so the calls
  keep their order; a call that uploads a file is always made.
- **Exceptions:** `@MessageExceptionHandler` methods of the controller,
  then of the `@BotControllerAdvice` beans by `@Order`, chosen by the
  nearest exception type and cached per type, as the web router does;
  their results go through the same return value handlers.
- **`MessageHandlerInterceptor`** (`bind` at the start for each
  endpoint gives the `MessageInterception` that runs around its calls:
  `preHandle`, `postHandle`, `afterCompletion`; `null` leaves the
  endpoint alone), the built-in ones as beans like any other: the empty
  `answerCallbackQuery` when a callback's handler gave none, the rate
  limits (`BotRateLimitInterceptor` reads `@RateLimiter` on the endpoint
  and its class once, in `bind`, which stops the start for a limit or a
  key that cannot work; without it, `UnreadRateLimits` stops the start
  for any `@RateLimiter`).
- **`UpdateInterceptor`** around each update: the security context, and
  the update's observation (`TelegramUpdateObservation`, first).

## `client/`: `TelegramClient` and its transport

- `TelegramClient` mixes in the generated `TelegramBotApiMethods`: one
  method per Bot API method, each building its method value
  (`SendMessage`) and executing it; `execute<R>(BotApiMethod<R>)` executes
  any value, `call(name, map)` a method newer than the model,
  `download(fileId)` a file's bytes.
- `BotApiTransport` is the only part that knows how a call travels:
  `send(method, parameters, {timeout}) → Future<Map>` (the whole answer:
  `ok` and `result`, or the refusal) and `download(filePath)`. Built in:
  `HttpBotApiTransport` (JSON, or multipart when an `InputFile` holds
  bytes, `attach://` deeper; `/test` for the test environment),
  `ServerlessBotApiTransport` (phase 4), and the tester's.
- `HttpBotApiTransport` calls `TelegramApi`, an HTTP service interface
  of the group `telegram` (`@ImportHttpServices` in the starter's
  configuration; the generator writes its client): `call` (JSON),
  `upload` (`MultipartBody`) and `download` (a whole `Uri`), one call for
  every method of the API, since the model's method classes give the
  names and parameters. The group's base URL is the bot's own,
  `<base>/bot<token>` (and `/test`), from `spring.telegram.bot.*`; its
  client reads a 4xx as an answer (`defaultStatusHandler`), since
  Telegram's refusals are JSON. The token shows in the RestClient's debug
  log only (what debugging needs); a connection error, whose text shows
  the URL at any level, is thrown again with `bot***`. The client bean
  has no destroy method: its `close()` is the Bot API's method that
  closes the bot's instance on Telegram's server.
- Around the transport, in this order: the send limiter (messages a
  second), the retry of `retry_after` (a plain loop, `max-retries`),
  the error classification
  (`TelegramErrorClassifier` chain: `error_code` and `description` to the
  exception subtypes; beans first).
- Logging writes `/bot***/METHOD`; the token is kept in a value whose
  `toString` is redacted, so no message or stack trace can print it.

## `updates/`: sources

```dart
abstract interface class UpdateSource {
  /// Starts bringing updates; each goes to [deliver], whose future
  /// completes when the update was handled (or failed).
  Future<void> start(Future<void> Function(Update update) deliver);
  Future<void> stop();
}
```

- `LongPollingUpdateSource`: one loop in the application's first
  isolate (two pollers get a `409`); the batch's offset is confirmed after
  every update of it was delivered; `deleteWebhook` before the first
  call.
- `WebhookUpdateSource`: a `HandlerMapping` (of `spring_web_dart`, order
  -10, before the controllers and the static resources) for the one path,
  `POST` only, no controller to scan: the allowed networks (`403`), the
  secret header in constant time (`401`, nothing of it logged), a body of
  at most 1 MiB (`413`) that is an update (`400`), `200` once delivered
  (a failure included), with the answer's last call in the body when
  `reply-in-response` lets it, `503` once stopped; `setWebhook` on start
  when `url` is set and `register` is on, never `deleteWebhook` on stop
  (the next instance of a deployment keeps receiving). The starter does
  not depend on the web starter (its server would start in every bot):
  the application adds it, and without its `HttpHandler` the start stops
  naming it.
- `ServerlessUpdateSource` (phase 4): each platform call is one update.

The source is a bean chosen by the build (`updates:` and `hosting:`); the
dispatcher takes whichever is there.

## `dispatch/`: the dispatcher

- **Order:** a map from chat id to the future of the chat's last update;
  an update chains onto it (`ordering: per-chat`), or runs at once
  (`none`). A semaphore bounds the updates running at once
  (`concurrency`). Entries are removed when a chat's queue is empty.
- **Zone:** the message handler runs the update in a zone of its own
  (`BotContext.current`, the beans of its scope), and the security
  part's `UpdateInterceptor` puts the update's `SecurityContext` (a
  `TelegramAuthentication`, or anonymous) into a zone inside it, so
  `from:`, `@PreAuthorize` proxies and `SecurityContextHolder` see them
  without being passed anything; two updates handled at once never see
  each other's.
- **Albums:** while a `MediaGroup` route exists, a message of its kinds
  with a `media_group_id` is collected (keyed by chat and group) until
  none came for `media-group-window`; its update is confirmed at once,
  so long polling fetches the next parts. The album's run is queued in
  its chat at the first part, waits for the window, then hands the first
  message's update with the `MediaGroup` to the handler: the routing key
  is `MediaGroup`, taken only by its routes (the fallback's keys are the
  update kinds); an album no route takes is handled as its messages. The
  window's timer and the run are in the root zone, apart from a webhook
  request's reply.
- **After:** `TelegramUpdateEvent<T>` (the payload typed) is published;
  the source is told the update is done; a failure no exception handler
  took is logged with the update's id, kind and chat, never its text.
- **Isolates:** with the web starter's pool of isolates and a webhook,
  each isolate orders its own chats; two updates of one chat landing in
  two isolates are not ordered. The docs say so; routing a chat to one
  isolate is the open question of balancing stateful requests across a
  pool, not this starter's.

## `security/`

- The starter depends on `spring_security_core` (pure Dart, small); the
  bot's security is a module of its own
  (`springBootStarterTelegramSecurityAutoConfiguration`,
  `spring.telegram.bot.security.enabled`), so a bot without security has
  none of it in its build. Without it, a `from:` stops the start (the
  message handler gets no expression handler) and an
  `@AuthenticationPrincipal()` has no resolver: never a route that runs
  for anyone.
- `TelegramSecurityInterceptor`, the first `UpdateInterceptor`
  (`Ordered`, -100): the `TelegramAuthenticationConverter` chain (the
  application's first) decides the update's authentication; the
  built-in `SenderAuthenticationConverter` makes a `TelegramAuthentication`
  of the sender (a `TelegramUser`, no credentials) with the authorities
  of the `TelegramAuthoritiesMapper`s (`ROLE_USER`, `ROLE_ADMIN` for
  `spring.telegram.bot.admins`, with the `GrantedAuthorityDefaults`
  prefix, then the application's); none answering (a channel post) is
  anonymous. A denial no exception handler took ends the update, logged
  at info.
- `from:` is the `SenderConditionFactory`'s condition: SpEL read by the
  `MethodSecurityExpressionHandler` (parsed at the start), evaluated for
  each update the route would take; not met, the update goes to the
  other routes; failing to evaluate, it is not met.
- `TelegramEvaluationContextExtension` (an `EvaluationContextExtension`
  of spring_core_dart, so every expression of the application sees it)
  lets expressions read a `TelegramUser`'s properties and adds the
  function `isChatAdmin()`, answered from the directory's administrators
  (`getChatAdministrators`, cached for `chats.admin-cache`); an
  administrator writing as the group is one. The administrators are
  fetched before the expression runs: by the `from:` condition, and by
  `ChatAdministratorsPreload` before a handler whose `@PreAuthorize` (or
  sibling) reads `isChatAdmin()`, since SpEL does not wait. It asks for
  the directory lazily: method security is made before the other beans.
- `TelegramUser` is also the `telegramUser` bean of the `telegramUpdate`
  scope (`TelegramScopes.update`, registered by `TelegramScopeRegistrar`
  with the framework's `registerScope`), behind a proxy written by hand,
  so a singleton reads the current sender on every use; `@Lookup` and
  `ObjectProvider` work too. Outside an update it is an error that says
  so. (The Mini App's request joins the scope in APP-5.)
- `AccessDeniedAnswer` answers a denied press with an alert, before
  `CallbackAutoAnswer`'s empty answer.

## `chats/`

- `TelegramChatDirectory`: the chats the routes name, resolved once by
  the `TelegramChatResolver` chain (the application's first, then an id
  as it is, then a `@username` by `getChat`) and kept by id; what
  `getChat` told (the channel of a discussion group), kept for
  `chats.cache-ttl`; the administrators of a chat; the groups that became
  supergroups. One call per key at a time: the updates that need it
  meanwhile wait for the same answer.
- It is an `ApplicationListener<TelegramUpdateEvent>`: `my_chat_member`
  forgets the chat, `chat_member` its administrators, a migration moves
  the group to its new id, a username seen renames the chat. It asks for
  `my_chat_member` in `allowed_updates`; `chat_member` comes only when a
  route takes it (the administrators' cache expires meanwhile).
- `TelegramBotRunner` resolves the named chats at the start
  (`chats.resolve-at-start`): a name that does not exist stops it,
  Telegram out of reach is a warning and a retry when a route needs it.
- `ChatType.discussion` and `channels:` (posts of these channels, or the
  comments of their discussion groups) are route conditions over it;
  `@LinkedChannel() Chat` is the channel of the comments.

## `commands/`: the menu

- `CommandMenuRegistrar` reads the menu from the routes (`BotRoute.menu`,
  a `MenuCommand` the command compiler writes), never the annotations,
  in the order the handlers were declared.
- A command's scope: the one given (the method's, else the class's
  `commandScope`; a general scope is its level, a scope of one chat stays
  as given), else its route's: no chats every chat, `ChatType.private`
  the private chats, `ChatType.group` the groups, with `from:
  'isChatAdmin()'` their administrators; another `from:` keeps it out
  (no scope says who meets it), so does a missing description.
- Telegram shows a user the first list set for them, so each list holds
  what the less specific ones show: the private chats' and the groups'
  lists hold every chat's commands, the administrators' the groups' too.
  A general scope with nothing of its own gets no list (Telegram's is
  deleted when there is one).
- At the start (`ApplicationRunner`), each list in each language is set
  only where `getMyCommands` differs; a description in braces is a
  message key, read in the default language and in each of
  `spring.telegram.bot.languages` (a menu without keys is set once). A key without
  a message, a description over 256 characters or more than 100 commands
  in a list stop the start (`InitializingBean`); Telegram out of reach is
  a warning.
- Telegram has no scope for the discussion groups: the registrar listens
  to the updates and, the first time a discussion group (or one of the
  channels of `channels:`) is seen, sets its `chat` list (the groups'
  commands and its own) and, when needed, its `chat_administrators` one.

## Mini App

- **One server:** the bot, the endpoints and the Flutter build as
  static resources in one process and on one origin; the app's client
  calls the origin of its page unless a base URL is set.
- **Server** (`mini_app/server/`, with the web starter, whose contracts
  are spring_web_dart's): `MiniAppAuthenticationFilter`, a
  `OncePerRequestFilter` on `spring.telegram.mini-app.path`, verifies
  `Authorization: tma …` through `MiniAppAuthentication` (Spring's
  converter and provider in one: `TelegramInitDataVerifier`, HMAC-SHA-256
  under a key made from the bot's token, `Sha256` of the core; the age;
  the bot's mappers), and runs the chain with
  the user's `TelegramAuthentication` (the bot's
  `SenderAuthenticationConverter`, so the same mappers give the
  authorities) in a `telegramUpdate` scope of its own
  (`TelegramScopes.run`); without the token every request is `401`.
  `MiniAppArgumentResolver` (a `HandlerMethodArgumentResolver` bean)
  gives `TelegramInitData`, `@AuthenticationPrincipal() TelegramUser` and
  `TelegramAuthentication` to the controllers. With the web security
  starter the filter is not on the server's filters (its bean is
  `@ConditionalOnMissingBean.named('securityFilterChain')`): the
  generator writes a `Customizer<HttpSecurity>` that puts it into every
  Spring Security chain before HTTP Basic (a request without init data
  goes on there) and exempts the requests with init data from CSRF. `TelegramMiniApp` builds
  the address and the buttons; `MiniAppMenuButtonRegistrar` sets the menu
  button; a `StaticResourceLocations` bean serves the front's build.
- **Client** (`mini_app/client/`, `ModulePlatform.web`): `TelegramWebApp`
  over `window.Telegram.WebApp` (`dart:js_interop` behind a conditional
  import, a stub on the VM, `FakeTelegramWebApp` for tests), its 46
  events as one stream with typed getters, its callback methods as
  futures; a method a client is too old for does nothing (or fails with
  `MiniAppUnsupportedError` when it answers). `MiniAppStart` applies the
  start policy (expand, the vertical swipe, closing confirmation) and
  `ready()` after the first frame. `MiniAppServiceGroups` (a
  `RestClientHttpServiceGroupConfigurer`): a group without a base URL
  calls the page's origin; `MiniAppInitDataInterceptor` adds the init
  data to the calls to that origin only, and a `401` there shows the
  prompt to reopen the app once. The services (popups, haptics, links,
  permissions, the three storages with Telegram's limits) are beans.
- **Flutter glue**, written by the generator's Telegram part
  (`telegram_flutter_glue.dart`) into a Flutter application's module
  library (the starter has no Flutter): the `TelegramMiniAppCustomizer`
  bean, a `FlutterAppCustomizer` that wraps the app's builder, its
  Telegram beans optional (nothing on another platform). Telegram's
  colors become the theme `telegram` (`SpringThemes.applySource`, chosen
  while the app follows the system), the header, background and bottom
  bar colors follow the theme shown; the insets become `MediaQuery`
  padding, the stable height caps the app's; `MiniAppStart.firstFrame()`
  after the first frame; the start parameter opens the route of that
  name (or path); with the navigation starter the back button shows
  while `Navigation.canPop` and pops through the router, the settings
  button opens `settings-route` (which without it fails the build).
  `MiniAppButtons`, `MainButton` and `SecondaryButton` are classes of the
  generated library: a screen imports it for them.
- **The page:** Telegram's script, the early script (`expand`,
  `disableVerticalSwipes`) and the Flutter starter's swipe block, written
  into `web/index.html` with their hashes in the page's
  Content-Security-Policy (APP-16).

## Extension points

The generator writes no choosing logic for the handlers, only data (a
method's annotations, its parameters with their types, its result type)
and an `invoke` function; every behaviour is put together at start from
chains of beans, the application's first. A new kind of anything is a
bean, not an edit of a class that exists.

| What | Mechanism |
|---|---|
| A kind of route (commands, callbacks, text, channel posts, `@UpdateMapping`, inline) | `MessageRouteCompiler` chain, one compiler bean per kind |
| A filter (`chats`, `channels`, `from`, `topic`) | `RouteConditionFactory` chain: each attribute a condition object; a class's and a method's combine |
| A handler's arguments | `MessageArgumentResolver` chain |
| What a result means | `MessageReturnValueHandler` chain |
| Around a call (an empty callback answer, time limit warnings, metrics, rate limits) | `MessageHandlerInterceptor` chain |
| Exceptions | `@MessageExceptionHandler` of the controller, then of the `@ControllerAdvice` beans |
| An update's kind (25 kinds) | a table of kind and field written by the model tool: a new kind is a regeneration, not a branch |
| A `channels:` value to a chat | `TelegramChatResolver` chain |
| What is known of chats | `TelegramChatDirectory`, an observer of the updates (`ApplicationListener<TelegramUpdateEvent>`) |
| The principal and its roles | `TelegramAuthenticationConverter` and `TelegramAuthoritiesMapper` chains |
| Around each update, its routing included (the security context) | `UpdateInterceptor` chain, in bean order |
| `@PreAuthorize` on handlers | an advisor (the bean's AOP proxy) |
| A refusal of the Bot API | `TelegramErrorClassifier` chain |
| Around each Bot API call (its observation) | `BotApiInterceptor` chain, in bean order |
| A rate limit's key (`user`, `chat`, `#{...}`) | `BotRateLimitKeyResolver` chain, the application's first |
| How a call travels | `BotApiTransport` strategy (HTTP, Serverless, a test's double) |

The command menu, `allowed_updates` and the metrics ask the table of
routes, never the annotations.

## Auto-configuration modules

| Module | Platform | In the build when | Beans |
|---|---|---|---|
| `springBootStarterTelegramAutoConfiguration` | server | `spring.telegram.bot.enabled` (default on) | client, transport, limiter, classifiers, chat directory, message handler, route compilers, resolvers, return value handlers, interceptors, dispatcher |
| `springBootStarterTelegramPollingAutoConfiguration` | server | `updates: polling` (the default) with `hosting: self` | `LongPollingUpdateSource` |
| `springBootStarterTelegramWebhookAutoConfiguration` | server | `updates: webhook` (not in the build otherwise) with `hosting: self` | `WebhookUpdateSource` (the source and the handler mapping), the runner |
| `springBootStarterTelegramSecurityAutoConfiguration` | server | `spring.telegram.bot.security.enabled` (default on) | the security interceptor (converters, authorities), `TelegramEvaluationContextExtension` (`isChatAdmin()`), the principal resolver, the denial's alert, the administrators' preload, the `telegramUpdate` scope and the `telegramUser` bean |
| `springBootStarterTelegramCommandsAutoConfiguration` | server | `spring.telegram.bot.commands.register` (default on) | `CommandMenuRegistrar` |
| `springBootStarterTelegramSettingsAutoConfiguration` | server | `spring.telegram.bot.settings.register` (default on) | `BotSettingsRegistrar` (the profile and the settings) |
| `springBootStarterTelegramObservationAutoConfiguration` | server | `spring.telegram.bot.observations.enabled` (default on) | `TelegramUpdateObservation`, `TelegramApiObservation` |
| `springBootStarterTelegramHealthAutoConfiguration` | server | `management.health.telegram.enabled` (default on) | the `telegram` `HealthContributor` |
| `springBootStarterTelegramRateLimitAutoConfiguration` | server | `spring.telegram.bot.rate-limit.enabled` (default on) | `BotRateLimitInterceptor` |
| `springBootStarterTelegramMiniAppServerAutoConfiguration` | server | `spring.telegram.mini-app.enabled` | the init data filter and argument |
| `springBootStarterTelegramMiniAppClientAutoConfiguration` | web | `spring.telegram.mini-app.enabled` | the bridge, the client customizer, the services |
| `springBootStarterTelegramServerlessAutoConfiguration` | server | `hosting: telegram` (phase 4) | the Serverless transport and source |

The `hosting:` and `updates:` switches are `AutoConfigurationBuild.named`
(a value, not a flag); the polling and webhook modules have the hosting
switch among their `parents`.

## The generator's part

`framework/core/spring_core_dart_generator/lib/src/telegram/` (`TelegramGeneration`, a
`PackageGeneration` for `spring_boot_starter_telegram`):

- **Placements:** a mapping (any `@MessageMapping`) on a public instance
  method of a `@Controller` class (else the build fails, naming
  `@BotController()`), `@MessageExceptionHandler` in controllers and
  `@BotControllerAdvice`, `@Payload`, `@DestinationVariable`, `@Header`,
  `@Headers` and `@LinkedChannel` on handler parameters (else the build
  fails: only a handler gets the value). The security part's
  `@AuthenticationPrincipal()` and `@CurrentSecurityContext()` are read on
  bot handlers too.
- **Checks the build makes**, the same as the start's: a command's
  syntax (1–32 of `[a-z0-9_]`), a callback pattern (after the class's
  prefix) that cannot fit in 64 bytes or is malformed, a
  `@DestinationVariable` not in its route, chats that are none of the
  class's, two handlers of one command, callback or text with the same
  filters (in the module), a `@LinkedChannel` that is no `Chat` or a
  non-nullable one on a route that may run outside comments, `from:` on a
  channel post.
- **Configuration:** in the application's module, `updates: webhook`
  without `spring_boot_starter_web` among its dependencies; `from:` and
  the principal parameters with `spring.telegram.bot.security.enabled:
  false`. The part is left out with `spring.telegram.bot.enabled: false`.
- **Introspection needs:** a handler's result and parameters are no JSON:
  only a `@Payload()` with `@Valid()` is described, for the validator.
  What no resolver can supply is left to the start (the application's
  resolvers are beans the build does not know).
- **Phase 3:** the Flutter glue and the page's scripts (above).
- **Phase 4:** `tgcloud/` (the handler and endpoint files, the bundle,
  `tgcloud.jsonc`), from the routing kinds and the endpoints found here.

The core already records the handlers: the mapping annotations are
marked `@BeanMethodAnnotation()`, so `annotatedMethods` has them with
their parameters and an `invoke` function.

## The Bot API model tool

`tool/telegram_bot_api.dart` in this package, run by hand, not by
build_runner: `fetch` reads the official page into the schema snapshot
`tool/telegram_bot_api/telegram_bot_api_<version>.json`, `generate`
writes `lib/spring_gen/telegram_bot_api/` from the newest one (the
objects, the method classes, the client's methods). A test writes the
model in memory and compares, so a hand edit or a stale model fails CI.

## Tests

- `TelegramTester` is a `BotApiTransport`: it records the calls, answers
  them as Telegram would (or as scripted), and serves the bot's long
  polling the updates a test sends, completing each once the next
  `getUpdates` confirms it, so a test reads the calls right after
  `write`/`press`, through the application's real dispatcher, security
  and routes; the same object serves `springBootTest(...)` and
  `@SpringBootTest`.
- The Mini App's endpoints are tested with `MockMvc` and
  `TelegramTester.initData(user:)`; the client's bridge with a fake
  `window.Telegram.WebApp`.
- By hand: a bot of Telegram's test environment, long polling, the
  example's routes (phase 1 acceptance).

## Changes to the framework

Found while designing; each goes into the framework, not around it:

1. **`@AuthenticationPrincipal` and `@CurrentSecurityContext` move to
   `spring_security_core`**, where Spring has them
   (`org.springframework.security.core.annotation`); today they are in
   the web security starter, which a bot does not need.
   `spring_boot_starter_security` re-exports them.
2. **A web page extension point in the generator** for the scripts a part
   adds to `web/index.html` with their CSP hashes (phase 3); today the
   page head is written by the Flutter part alone.
3. **`AutoConfigurationBuild.named` with a single value** (`hosting:
   self`): to be checked in phase 1; if it reads only lists, the value
   form is added there.
4. **`@RateLimiter` moves to `spring_boot_dart`** (phase 2): the web
   starter reads it on controllers, this starter on a bot's handlers;
   `spring_boot_starter_web` re-exports it through `spring_boot_dart`,
   and the generator places it by its new URL.
5. **The server's filter and argument resolver contracts move to
   `spring_web_dart`** (phase 3): `WebFilter`, `WebFilterChain`,
   `OncePerRequestFilter`, `HandlerMethod`, `MethodParameter`,
   `HandlerMethodArgumentResolver`. A dependency on the web starter would
   put a web server into every bot (an application gets the
   auto-configuration of every package it reaches); the web starter
   re-exports them and now uses `HandlerMethodArgumentResolver` beans
   besides its `WebMvcConfigurer`s'.
6. **`StaticResourceLocations`** (spring_web_dart, phase 3): a bean adds
   directories to the web starter's default static resources; the Mini
   App's build (`spring.telegram.mini-app.static-location`) is served
   that way.
7. **A web page extension point in the generator** (phase 3, item 2):
   `WebPagePart`s write blocks into a Flutter app's `web/index.html` with
   what its policy allows; the Telegram part's is Telegram's script, the
   early script and the required swipe block.

## Order of work (phase 1)

1. The model tool, the model, round-trip tests on recorded updates.
2. `TelegramClient`, `HttpBotApiTransport`, exceptions, limiter.
3. `messaging/`: annotations, `GenericMessage`, `DestinationPattern`, the
   method message handler engine, with tests of its own.
4. `bot/`: annotations, route compilers, resolvers, return value
   handlers, exception handling, interceptors.
5. `dispatch/` and long polling; the example bot answers.
6. `security/` (with the framework change 1).
7. The command menu; the webhook.
8. The generator's part: placements and checks.
9. `TelegramTester`, the example's tests, the README and the CHANGELOG.

## Open

1. **Route kinds as a chain** (`RouteCompiler` beans, above) rather than
   the fixed order of BOT-6 written into the handler: the order stays
   BOT-6's, an application can add a kind.
2. **Dependencies:** Dart has no optional dependencies, so the starter
   depends on `spring_boot_starter_restclient` and `spring_security_core`
   (their modules left out of the build when not used) and on
   `spring_web_dart` for the webhook's `HandlerMapping`, not on the web
   starter, whose server has no switch: the application that takes a
   webhook or serves a Mini App adds it.
4. **The Flutter build in the executable:** embedded (one file to
   deploy) behind a flag, or only the folder next to it (the default).
