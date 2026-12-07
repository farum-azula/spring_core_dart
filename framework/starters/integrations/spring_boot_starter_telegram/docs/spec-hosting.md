# Specification: hosting and the build

Part of the [specification](spec.md). Telegram Serverless is described
in [serverless.md](serverless.md).

## Properties

```yaml
spring.telegram.bot:
  enabled: true                 # build switch of the whole starter
  hosting: self                 # self (default until phase 4) | telegram
  environment: production       # production | test (Telegram's test environment)
  # hosting: self
  token: ${TELEGRAM_BOT_TOKEN}
  updates: polling              # polling (default) | webhook
  polling:
    timeout: 30s
    limit: 100
  webhook:
    path: /telegram
    url: https://bot.example.com/telegram   # setWebhook when set
    secret-token: ${TELEGRAM_WEBHOOK_SECRET}
    allowed-networks: [149.154.160.0/20, 91.108.4.0/22]
    reply-in-response: true
    drop-pending-updates: false
    max-connections: 40
  client:
    max-retries: 3
    messages-per-second: 30
  ordering: per-chat            # per-chat | none
  concurrency: 64
  media-group-window: 500ms     # phase 2
  admins: []
  chats:
    cache-ttl: 1h                # what getChat gave
    admin-cache: 1m              # isChatAdmin()
    resolve-at-start: true       # channels: names to ids at start
  commands:
    register: true
  settings: {}                  # phase 2: setMySettings, only what is set
spring.telegram.mini-app:
  url: ${TELEGRAM_MINI_APP_URL}             # the front's public URL, always set
  path: /api
  auth-max-age: 1h
  menu-button: false
  static-location:                          # the Flutter build to serve (self); default: build/web
  expand: true
  vertical-swipes: false                    # APP-16: a swipe scrolls, never closes
  closing-confirmation: false
  settings-route:
```

Every property is described by the requirement that uses it.

## HOST-1. Build switches

- The bot's modules are `ModulePlatform.server`, the Mini App client's
  `ModulePlatform.web` (see [spec.md](spec.md)): a Flutter app or a
  browser never carries the bot's code, a server never the client's.
- `spring.telegram.bot.enabled: false` leaves the starter out of the
  build.
- `hosting` (`spring.telegram.bot.hosting`: `self`, the default until
  phase 4, or `telegram`) decides at build time: the self-hosted modules
  (polling, webhook, the HTTP endpoints' filter) are not in a `telegram`
  build, the Serverless bridge is not in a `self` build. Until phase 4,
  `telegram` fails the build (the generator's part) and the start, naming
  the phase.
- `updates` decides between the polling and the webhook module; the
  webhook needs the web starter, which the application adds (the start
  stops without it, and the generator's part makes it a build error).
- A property of one hosting set in the other (`token` with `telegram`)
  is a build warning naming it.

## HOST-2. Secrets

- `token` and `secret-token` are read from properties (environment
  variables in practice) and never written to logs, metrics, errors or
  generated files; the generator does not list them among
  `--dart-define` names of a client build.
- `token` is required with `self` for a bot with routes: its start stops naming the property. An application without a bot's routes starts no bot and needs no token.

## HOST-3. `allowed_updates`

The update kinds the application handles, worked out at start by the
handler mapping (BOT-5), plus `callback_query` when any message has
inline buttons; polling and `setWebhook` send exactly those. The
Serverless build reads the same from the handlers' annotations to write
one handler file per kind (HOST-6). A handler of `chat_member` or reactions
adds them explicitly (Telegram leaves them out otherwise).

## HOST-4. Self-hosted, phase 1

An application with `hosting: self` runs as any server application of
the family: `dart run`, AOT, a container; on an edge platform through
the edge starter (webhook only, WebAssembly where the platform allows).

## HOST-5. Self-hosted Mini App, phase 3

The Flutter web build (`flutter build web --wasm`) is the app's front,
and the bot's server serves it: the web starter's static resources from
`spring.telegram.mini-app.static-location` (default: the application's
`build/web`), next to the bot and the endpoints, on one origin.
`spring.telegram.mini-app.url` (the address Telegram opens, in the
buttons and the menu) is always set, usually from an environment
variable: a server does not know the address it is reached at from
outside (a domain, a proxy, a tunnel), and working it out (from the
webhook's URL, the local network's address) was left for later. Without
it a Mini App button or `menu-button: true` stops the start, naming the
property. A front on another host is the same property, with the app's
base URL set too.

Deployment: an AOT executable with the build folder next to it, or one
container image. Open: embedding the build into the executable (one
file) behind a flag.

In Telegram's test environment plain HTTP is accepted, so a laptop
serves both during development; the device running Telegram must reach
the laptop (the same machine with Telegram Desktop, an address of the
local network for a phone, or a tunnel).

## Telegram Serverless, phase 4

**HOST-6. The build.** `dart run spring_boot_starter_telegram:build`
writes:

```
tgcloud.jsonc           "static": "tgcloud/static"
tgcloud/
  lib/app.js            the application, dart2js, minified
  lib/bridge.js         the platform's sdk handed to the application
  handlers/<kind>.js    one per update kind of HOST-3, each calling app.js
  endpoints/<name>.js   one per endpoint of APP-1
  schema.js             the data starter's tables (HOST-11)
  static/               the Flutter front (APP-15), when there is one
```

**HOST-7. The runtime check.** The first run on the platform verifies
what the docs do not say: that dart2js output loads as an ES module
from `lib/`, which globals exist (`self`, timers, promises for Dart's
microtasks), the size the platform accepts; the bridge provides what is
missing, or the build refuses with the reason.

**HOST-8. The SDK bridge.** `TelegramClient` calls go through the
platform's `api` (no token), outgoing HTTP of the RestClient through its
`fetch`, data through its `db`; a call's `ctx` is the update's context.

**HOST-9. Endpoints.** Each endpoint file calls the controller method
of APP-1 with the input and the platform's verified user as the
principal; an exception becomes an `EndpointError` with the status and
problem detail of the web starter's error handling.

**HOST-10. Deployment.** `npx tgcloud push` after the build; `migrate`
for schema changes. The docs give the steps and the CI variables
(`TGCLOUD_TOKEN`).

**HOST-11. Data.** The data starter's repositories work on the bot's
SQLite store through `db.all`/`db.run` with the SQLite dialect; foreign
keys are left out of the schema (the platform refuses them) with a build
warning per reference.

**HOST-12. Albums and time.** No timers between calls: albums are put
together through the store (BOT-16 under Serverless); scheduled work is
refused at build time with the reason.
