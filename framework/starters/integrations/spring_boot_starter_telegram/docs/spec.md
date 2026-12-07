# Specification

What is built, in which order, and how each part is accepted. The
starter is built from these pages; [design.md](design.md) keeps the
reasons and the owner's decisions, the other pages Telegram's facts.

| Page | What it specifies |
|---|---|
| [spec-bot.md](spec-bot.md) | The bot: the Bot API model and client, update sources, the dispatcher, arguments, return values, errors, security, the command menu, tests |
| [spec-mini-app.md](spec-mini-app.md) | The Mini App: a Flutter web front, its backend endpoints, the init data, Telegram's buttons, theme and storage in Flutter |
| [spec-hosting.md](spec-hosting.md) | `hosting: self` and `hosting: telegram`: what each build contains, what the generator writes, deployment |

How it is built: [architecture.md](architecture.md).

Each requirement has an id (`BOT-…`, `APP-…`, `HOST-…`); a test or a
build check names the ids it covers.

## Principles

1. **Spring's way:** handlers are message mappings (spring-messaging),
   arguments and return values are chains of resolvers and handlers,
   settings are properties, everything works declaratively (annotations)
   and programmatically (beans, functions), and both are documented and
   tested.
2. **No third-party Telegram library:** the Bot API is read and written
   by the starter; HTTP through an HTTP service interface of the
   RestClient starter (the group `telegram`), JSON through
   `dart:convert`.
3. **WebAssembly first:** every package compiles to WebAssembly; only the
   build for Telegram Serverless is JavaScript, because that platform has
   no WebAssembly.
4. **Secure by default:** a webhook without a secret token, a Mini App
   request without valid init data, a token in a log: none of them
   happens unless the application turns a protection off by name.
5. **Out of the build what is not used:** each hosting, update source
   and feature is a build switch; the generator writes only what the
   application's handlers need; tree shaking removes the rest.
6. **Neutral names:** properties and types name what they do, not Java
   libraries.
7. **Neutral examples:** a notes bot and its Mini App.

## Packages

One starter, `spring_boot_starter_telegram`: pure Dart (no Flutter in
its `pubspec`), git only. The bot and the Mini App depend on it alike;
each build keeps its own half, by the platform of the auto-configuration
modules (`AutoConfigurationModule(platform:)`), which the compiler leaves
out of the other platform's build:

| Part | Module platform | In which builds |
|---|---|---|
| the bot: the token, `TelegramClient`, polling, the webhook, the dispatcher; the validation of init data and the Mini App's endpoints | `ModulePlatform.server` | a server (the VM, AOT); never in a Flutter app or a browser, so the token's code cannot leak. The edge and Telegram Serverless builds, server code compiled to JavaScript, keep it as the edge starter's builds do (`-DSPRING_ALL_PLATFORMS=true`) |
| the Mini App's client: the `Telegram.WebApp` bridge (`dart:js_interop`), the HTTP transport with the init data (`Authorization: tma …`, later `Serverless.call`), storage, the buttons, the theme's parameters | `ModulePlatform.web` | a browser |
| shared: the Bot API types, `TelegramUser`, the application's DTOs | any | everywhere |
| the Flutter glue: Telegram's theme as the Flutter starter's theme tokens, the back button with the navigation, the main and secondary buttons as widgets, safe areas | — | written by the generator into a Flutter application's generated code (the application has Flutter, the starter does not) |
| the swipe fix (APP-16) | — | written by the generator into `web/index.html`, as the Flutter starter's swipe block |

Depends on `spring_boot_dart`, `spring_boot_starter_logging`,
`spring_boot_starter_restclient`; optionally `spring_boot_starter_web`
(webhook, self-hosted endpoints), `spring_security_core`, and
`spring_boot_starter_edge` for the Serverless build. The Flutter starter
knows nothing of Telegram.

The project's layout is the application's own; the one rule is Dart's:
the bot's code imports no Flutter, or it builds neither for a server nor
to JavaScript. The main path, shown by the example, is **one project and
one server**: one package whose `bin/main.dart` is the server (the bot,
the Mini App's endpoints, the Mini App's Flutter build as static
resources, one port, one origin) and whose `lib/main.dart` is the Flutter
app; the code in a bot folder, an app folder and a shared folder (data
classes, enums, constraints, HTTP service interfaces, constants, rules),
each entry with its own `@ComponentScan` root. A workspace with a shared
package is the same with more `pubspec.yaml` files.

## Phases

Self-hosted phases come first: Telegram Serverless needs access the
owner does not have yet. Until phase 4 the default is `hosting: self`,
and `telegram` fails the build with a message naming the phase; phase 4
makes `telegram` the default, as the owner decided.

| Phase | Content | Accepted when |
|---|---|---|
| 1. The bot, self-hosted | BOT-1 to BOT-12, HOST-1 to HOST-4 | the example bot answers commands, text buttons, callback buttons and request buttons through long polling against a bot of the test environment; every BOT requirement of the phase has a test with `TelegramTester`; analyze, format, wasm, tool checks green |
| 2. The rest of the bot | BOT-13 to BOT-20 | inline mode, payments in Stars (test provider), edits, ephemeral replies, albums, languages work in the example; tests for each |
| 3. The Mini App, self-hosted | APP-1 to APP-14, APP-16, HOST-5 | the example Mini App (Flutter, `--wasm`) opens from the bot's menu button in the test environment (plain HTTP allowed there), shows the user from validated init data, follows Telegram's theme live, uses the back and main buttons, calls its endpoints, and a swipe down scrolls its list and never closes it, on iOS and Android; tests of the server side and widget tests of the Flutter side |
| 4. Telegram Serverless | HOST-6 to HOST-12, APP-15 | the same example bot and Mini App, built with `hosting: telegram`, run on Telegram Serverless (`tgcloud push`) with no change of their code |

Each phase ends with the package's CHANGELOG, its README and docs, and
the examples updated; nothing is published to pub.dev.

**Delivery: one commit per phase**, so each is reviewed alone: four
commits in all, in the order of the phases. A phase's commit holds
everything of it (the starter's code, the framework changes it needed,
the generator's part, tests, docs, CHANGELOGs, the examples) and builds
and passes the checks by itself; nothing of a later phase is in it. Its
message lists the requirements it delivers (`BOT-…`, `APP-…`,
`HOST-…`) and what of the acceptance could not be done (a run against
Telegram needing the owner's bot or access).

## Examples

- `framework/starters/integrations/spring_boot_starter_telegram/example/`: one project, one server.
  The notes bot (`/start`, `/note <text>`, a list with inline buttons to
  mark done and delete, a reply keyboard, a contact request),
  declarative, and routes of its own as functions in a `BotRouter`
  beside it (`/ping`, a shared location; the same commands twice would be
  two handlers of one route) (phase 1); then the notes Mini App (Flutter: a list, add, done,
  delete) in `example/telegram_notes_app`, served by the same server and
  calling its endpoints (`/api/notes`) through an HTTP service interface
  (phase 3; one package for both waits for the generator to scan each
  entry's own roots, see spec-mini-app.md, "As built").

## To confirm (the owner)

1. **Routing:** the message mappings of [spec-bot.md](spec-bot.md)
   (BOT-6) rather than events with conditions.
2. **The Bot API model written by a tool** from a schema snapshot into
   `lib/spring_gen/telegram_bot_api/` (BOT-1), the only folder of generated code.
3. **Conversation state** (multi-step dialogs): not in phases 1–4.

Decided on 2 December 2026: `TelegramMessageHandler`; the default
hosting `self` until phase 4; one starter for the bot and the Mini App,
split by module platform; no project layout prescribed; init data valid
for 1 hour. On 3 December 2026: one server for the bot and its Mini App
(same origin by default); one project as the main example;
`TelegramUser` as a bean of the update's or the request's scope; the
generated model in `lib/spring_gen/telegram_bot_api/`.

Open: whether the Flutter build can be embedded into the server's
binary (a deployment of one file) behind a flag, the folder next to it
being the default (HOST-5).
