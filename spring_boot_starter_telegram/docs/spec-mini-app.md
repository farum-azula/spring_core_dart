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
of `hash` checked against vectors written by Telegram's own clients.
`TelegramInitDataVerifier.thirdParty(botId)` verifies the Ed25519
`signature` with Telegram's production or test public key, for services
without the token.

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

## Phase 4 (Telegram Serverless)

**APP-15.** With `hosting: telegram` the front is the `static/` of the
project, served at `app<id>.tgcloud.ai`; the interfaces of APP-13 call
`Telegram.WebApp.Serverless.call(name, input)` instead of HTTP (the
platform checks the init data), and their errors (`ENDPOINT_ERROR`,
`UNAUTHORIZED`) become the RestClient's exceptions. The app's code does
not change.

## Tests

- Server side: init data vectors (valid, changed, expired, another bot's
  token, missing `hash`, the Ed25519 path with the test key); endpoints
  through `MockMvc` with a signed init data helper
  (`TelegramTester.initData(user:)`).
- Flutter side: widget tests with a fake bridge (theme changes, back and
  main buttons, safe areas, popups as futures, storage limits); an
  integration test of the example in Chrome with the fake bridge.
