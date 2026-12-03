# Specification: the Mini App

Part of the [specification](spec.md). Telegram's facts are in
[mini-apps.md](mini-apps.md) and [serverless.md](serverless.md).

The Mini App is a **Flutter web** app built with `--wasm` (Flutter falls
back to JavaScript where the web view has no WasmGC). Its server side
(the endpoints) is in the bot's application.

## Phase 3 (self-hosted)

### Server side (`spring_boot_starter_telegram`)

**APP-1. Endpoints are controllers, in the bot's server.** A Mini App's
backend is ordinary `@RestController` methods under
`spring.telegram.mini-app.path` (default `/api`). Self-hosted they are
HTTP routes of the web starter in the same process as the bot, which
also serves the Mini App's Flutter build (HOST-5): one server, one port,
one origin, no CORS. On Telegram Serverless each becomes an endpoint
(HOST-9). A `@PostMapping('/notes')` is the endpoint `notes`; a method's
body is the call's input, its result the call's output. A controller may
implement an HTTP service interface of the shared code, which the app
imports as its client.

**APP-2. Init data is the authentication.** Every request to the Mini
App's path carries Telegram's raw init data in
`Authorization: tma <initData>`; a request without valid init data is
`401` before any controller runs.

**APP-3. Validation.** HMAC-SHA-256 as Telegram specifies (the secret
key `HMAC_SHA256(key: "WebAppData", message: token)`, the
data-check-string of every field but `hash`, sorted, joined with `\n`),
compared in constant time; the order of the arguments and the exclusion
of `hash` checked against vectors written by Telegram's own clients. The
Ed25519 `signature` (for services without the token) is not checked:
this is the bot's starter, and the bot has its token.

**APP-4. Freshness.** `auth_date` older than
`spring.telegram.mini-app.auth-max-age` (default 1 hour) is `401`.

**APP-5. The principal.** A valid request runs with a
`TelegramAuthentication` of the init data's `user` (the same
`TelegramUser` as the bot's), so `@PreAuthorize` and
`@AuthenticationPrincipal()` work in the endpoints as in the bot's
handlers. The `TelegramUser` bean of the request's scope (BOT-10) gives
it to a controller that implements an HTTP service interface, whose
methods cannot take it as a parameter: through a `@Lookup` method, an
`ObjectProvider` or a scoped proxy. `TelegramInitData` (`queryId`, `user`, `receiver`, `chat`,
`chatType`, `chatInstance`, `startParam`, `canSendAfter`, `authDate`) is
an argument too.

**APP-6. Answering from the app.** `answerWebAppQuery(queryId, result)`
for apps opened by an inline or menu button; `WebAppData` by type in the
bot (BOT-6) for apps opened by a keyboard button (`sendData`);
`savePreparedInlineMessage` and `savePreparedKeyboardButton` in the
client.

**APP-7. Launching from the bot.** `InlineButton.miniApp(text, path:)`,
`KeyboardButton.miniApp(text, path:)` and
`MenuButton.miniApp(text, path:)` build the app's URL from
`spring.telegram.mini-app.url` (the public URL of the front) and a path;
`spring.telegram.mini-app.menu-button: true` sets the menu button on
start.

### Front side (`spring_boot_starter_telegram`, its web modules)

The `ModulePlatform.web` modules of the starter (the bridge, the
transport, the services) and, in a Flutter application, the glue the
generator writes into its generated code (theme, buttons, safe areas).
A build switch of its own: `spring.telegram.mini-app.enabled` (on when
the configuration has `spring.telegram.mini-app.*`).

**APP-8. The bridge.** A bean over `window.Telegram.WebApp`
(`dart:js_interop`, no `dart:html`), with typed fields, methods and the
44 events as streams; `isVersionAtLeast` guards what the user's client
lacks. The build adds Telegram's script to `web/index.html` before the
app's.

**APP-9. Start.** `ready()` once the first frame is drawn, `expand()`
unless `spring.telegram.mini-app.expand: false`; the start parameter
(`start_param`) opens the route it names through the navigation starter
when present.

**APP-10. Theme.** Telegram's `themeParams` and `colorScheme` become the
Flutter starter's theme tokens (Material and Cupertino alike), updated
live on `themeChanged`; the header, background and bottom bar colors
follow the app's theme.

**APP-11. Safe areas and viewport.** `safeAreaInset` and
`contentSafeAreaInset` become `MediaQuery` padding; `viewportStableHeight`
the app's height; fullscreen, orientation lock and vertical swipes are
properties.

**APP-12. Buttons.**
- **Back:** shown while the navigation stack can pop; pressing it pops.
- **Main and secondary:** declared by a screen —
  `MiniAppButtons(main: MainButton('Save', onPressed:, progress:),
  secondary: …)` — and taken back when the screen leaves; state
  (enabled, progress, shine, position) follows the widget.
- **Settings:** shown when a route is given
  (`spring.telegram.mini-app.settings-route`), opens it.

**APP-13. Calling the backend.** The app's `@HttpExchange` interfaces
(the restclient starter) go to the backend with the init data attached
(APP-2); the user is never asked to log in. With no base URL set for
their group, they call the origin of the page the app was loaded from:
the bot's server (APP-1), with nothing to configure. A `401` for expired init data
(APP-4) shows a prompt to reopen the app (Telegram gives no way to renew
it while open).

**APP-14. Services.** Beans for `HapticFeedback`, popups (`showPopup`,
`showAlert`, `showConfirm` as `Future`s), `openLink`,
`openTelegramLink`, `openInvoice` (with `invoiceClosed` as the
`Future`'s value), `requestContact`, `requestWriteAccess`,
`shareMessage`, `switchInlineQuery`, `sendData`, and the three storages:
`CloudStorage`, `DeviceStorage`, `SecureStorage` as key-value stores
with Telegram's limits checked before the call. The QR scanner,
biometrics, location, sensors, home screen, emoji status and downloads
come as beans when the client supports them.

**APP-16. A swipe never closes the app.** On by default, nothing to
set. In Telegram a vertical swipe collapses or closes a Mini App when
the page is at its top, and a Flutter page always is (one canvas); on
iOS the sheet follows any vertical swipe. The documentation site and
another app of the family had the bug, fixed there by hand with the
Flutter starter's `spring.flutter.web.page.swipe-to-close: false`. Here:
1. The build writes the Flutter starter's swipe block into
   `web/index.html` (as `swipe-to-close: false`, whatever that property
   says): the page is made taller than the screen and kept scrolled to
   its end, Flutter's view fixed on the screen, and on iOS each touch
   move tells Telegram the touch is the page's (`cancellingTouch`). It
   covers clients before Bot API 7.7 and Telegram's in-app browser.
2. Right after Telegram's script, before Flutter loads, an inline script
   calls `Telegram.WebApp.expand()` and, when `isVersionAtLeast('7.7')`,
   `disableVerticalSwipes()`, so a swipe during the splash does not close
   the app either. Its hash joins the page's Content-Security-Policy as
   the other inline scripts' do.
3. The bridge calls both again after the first frame and on `activated`
   and `fullscreenChanged`, where a client may have reset them.
4. `spring.telegram.mini-app.vertical-swipes: true` gives the swipe back
   to an app that wants it; `closing-confirmation: true` asks before
   closing (off by default).

Tests: the generated `index.html` has, in this order, Telegram's script,
the early script and the swipe block, and the policy has their hashes; a
widget test with the fake bridge sees `disableVerticalSwipes` before the
first frame and again after `activated`; by hand in the test
environment on iOS and Android, a long list scrolls down and up, and a
swipe at the top of the list does not close the app.

### As built (phase 3)

Where the starter differs from the requirements above, and why:

- **The build switch** `spring.telegram.mini-app.enabled` is off until
  set (the build cannot tell that other `spring.telegram.mini-app.*`
  keys are there); the server module also needs `hosting: self` and the
  bot's security, and a server without the web starter fails the build.
- **No token:** every request of the Mini App is `401` and the start
  logs why once, as a bot without a token starts and fails at its first
  call; it does not stop the start.
- **APP-2, the init data goes to the page's origin only**, never to a
  group with a base URL elsewhere (a front on another host sets the
  group's base URL and serves the app from the server's origin, or waits
  for a property naming the server).
- **APP-3, vectors:** the tests sign with a token of their own and check
  the data-check-string written out by hand; vectors of Telegram's
  clients were checked once and are not kept (they hold a third party's
  bot token and user). Telegram's Ed25519 `signature`, for services
  without the token, is not checked (decided 2026-12-03).
- **APP-2 with the web security starter:** the Mini App's authentication
  goes into every Spring Security chain (a `Customizer<HttpSecurity>` the
  generator writes; the starter gained those beans, Spring Security 7's
  modular configuration): the chain's rules see the Telegram user, a
  request without init data goes on to the chain's other logins and
  rules, and the requests with init data are exempt from the CSRF check.
  `tool/telegram_security_checks` tests the two together.
- **APP-5:** the contracts the filter and the resolver implement moved
  to spring_web_dart (a dependency on the web starter would put a web
  server into every bot); the web starter uses the resolver beans.
- **APP-6:** `answerWebAppQuery`, `savePreparedInlineMessage`,
  `savePreparedKeyboardButton` are the client's methods and `WebAppData`
  a message's content by type, as the model already had them.
- **APP-7:** the address and the buttons are a bean, `TelegramMiniApp`
  (`inlineButton`, `keyboardButton`, `menuButton`), not static
  constructors: the address is a property; `menu-button-text` names the
  menu button.
- **APP-14:** the QR scanner, biometrics, location, sensors, the home
  screen, the emoji status and downloads are not beans yet.
- **The example** is two packages: the bot and the endpoints in the
  starter's `example/`, the Flutter front in
  `example/telegram_notes_app`. One package with `bin/main.dart` and
  `lib/main.dart` needs the generator to scan each entry's own roots (both
  scan the whole `lib/` today, so the front would reach the server and
  the server Flutter); left for later.
- **Acceptance on devices** (the menu button in the test environment,
  the live theme, the swipe on iOS and Android) is by hand with the
  owner's bot.

## Phase 4 (Telegram Serverless)

**APP-15.** With `hosting: telegram` the front is the `static/` of the
project, served at `app<id>.tgcloud.ai`; the interfaces of APP-13 call
`Telegram.WebApp.Serverless.call(name, input)` instead of HTTP (the
platform checks the init data), and their errors (`ENDPOINT_ERROR`,
`UNAUTHORIZED`) become the RestClient's exceptions. The app's code does
not change.

## Tests

- Server side: init data vectors (valid, changed, expired, another bot's
  token, missing `hash`); endpoints
  through `MockMvc` with a signed init data helper
  (`TelegramTester.initData(user:)`).
- Flutter side: widget tests with a fake bridge (theme changes, back and
  main buttons, safe areas, popups as futures, storage limits); an
  integration test of the example in Chrome with the fake bridge.
