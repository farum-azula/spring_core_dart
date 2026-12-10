# The Flutter guide: NEON Books, the app

NEON Books is the bookstore of the guides. This is its Flutter app
(package `neon_books_app`), a client of the bookstore's server,
[`example/server_guide`](../server_guide/README.md). It runs on phones,
desktops and, as far as a browser allows, the web.

The app shows how a Flutter app is built on the spring_core_dart family,
and it uses everything the family offers a Flutter app:

- the app's state and services in beans (objects the framework creates
  once and hands to whoever needs them), given to the widgets;
- themes and texts from configuration files instead of code;
- the server's REST API and a WebSocket as Dart interfaces;
- the logged-in user and role checks with Spring Security, and single
  sign-on with Keycloak (the system's login window on devices, the
  server on the web);
- caching, scheduled work, validation and logging;
- tests that need no server, and screenshots compared in CI.

Read it chapter by chapter. Each chapter says what it shows, which files
to open, what to try and which test proves it. The packages' READMEs
have the details:
[`spring_boot_starter_flutter`](../../framework/starters/spring_boot_starter_flutter/README.md),
[`spring_boot_starter_flutter_material`](../../framework/starters/spring_boot_starter_flutter_material/README.md),
[`spring_boot_starter_flutter_security`](../../framework/starters/spring_boot_starter_flutter_security/README.md),
[`spring_boot_starter_restclient`](../../framework/starters/spring_boot_starter_restclient/README.md),
[`spring_boot_starter_websocket`](../../framework/starters/spring_boot_starter_websocket/README.md),
[`spring_security_core`](../../framework/core/spring_security_core/README.md),
[`spring_boot_starter_cache`](../../framework/starters/spring_boot_starter_cache/README.md),
[`spring_boot_starter_scheduling`](../../framework/starters/spring_boot_starter_scheduling/README.md),
[`spring_boot_starter_logging`](../../framework/starters/spring_boot_starter_logging/README.md),
[`spring_boot_starter_test`](../../framework/starters/spring_boot_starter_test/README.md),
[`spring_web_dart`](../../framework/core/spring_web_dart/README.md) and
[Flutter testing](../../docs/flutter-testing.md). The code follows the
[code style](../../docs/style.md) of the family.

## Run

Start the server, then the app:

```sh
cd example/server_guide && dart run bin/main.dart     # http://localhost:8080
cd example/flutter_guide && flutter pub get && flutter run
```

```sh
flutter run -d macos                                  # a desktop window (desktop profile)
flutter run -d emulator-5554                          # Android: the server at 10.0.2.2:8080
flutter run --dart-define=API_HOST=192.168.1.20:8080  # a phone on the LAN
flutter run -d chrome                                 # the web, on http://localhost:5050/
```

`flutter run` serves the web version on port 5050, the origin the server's
CORS and SSO settings expect: `spring.flutter.web.dev-server.port=5050` in
`lib/resources/application-web.properties`, which the generator writes
into `web_dev_config.yaml` for the Flutter tool. No `--web-port` flag is
needed, from the command line or an editor.

Single sign-on with Keycloak (chapter 7): Keycloak, then the server
and the app with the `sso` profile:

```sh
cd example/keycloak && docker compose up              # see its README
cd example/server_guide && dart run bin/main.dart --spring.profiles.active=dev,sso
cd example/flutter_guide && flutter run -d macos --dart-define=SPRING_PROFILES_ACTIVE=sso
flutter run -d chrome --dart-define=SPRING_PROFILES_ACTIVE=sso
flutter run -d web-server --dart-define=SPRING_PROFILES_ACTIVE=sso  # any browser
adb reverse tcp:8180 tcp:8180                         # Android emulator: Keycloak at localhost
```

Users: `ada` / `ada-secret` (role USER), `root` / `root-secret` (USER and
ADMIN). The catalog needs no login; ordering, the orders, the support
chat and the Admin screen do.

The app is not part of the repository's pub workspace, because
`flutter_test` pins its own `test_api`. Its `pubspec_overrides.yaml`
takes the family's packages from their folders instead.

After changing beans, annotations or `lib/resources/`, regenerate
`lib/spring_gen/main.spring.dart` (and `web_dev_config.yaml`):

```sh
dart run build_runner build      # or `watch` while developing
```

```sh
flutter test --exclude-tags 'golden || e2e'  # every chapter's tests, no server needed
flutter test --tags golden                   # the screenshots (macOS only, see chapter 11)
```

## The screens

| Screen | File | Reached from |
|---|---|---|
| Catalog | `lib/src/catalog/catalog_page.dart` | the first section |
| Book (cover, stock) | `lib/src/catalog/book_page.dart` | a book of the catalog |
| Basket | `lib/src/basket/basket_page.dart` | the second section (its icon counts the books) |
| Orders | `lib/src/orders/orders_page.dart` | the third section |
| Live stock | `lib/src/stock/live_stock_page.dart` | the fourth section |
| Support chat | `lib/src/support/support_page.dart` | More → Support |
| Admin (add book, cover upload, server log) | `lib/src/admin/admin_page.dart` | More → Admin, for admins only |
| Settings (theme, language) | `lib/src/settings/settings_page.dart` | More → Settings |
| Logs | `lib/src/logs/logs_page.dart` | More → Logs |
| About | `lib/src/about/about_page.dart` | More → About |
| Login | `lib/src/account/login_page.dart` | the app bar's "Log in" |

```text
lib/
  main.dart                    @SpringBootApplication, SpringApplicationWidget
  spring_gen/                  generated, do not edit
    main.spring.dart           the beans, proxies, HTTP service clients, context getters
    log.spring.dart            the loggers of the @Log classes: `log`, `<Class>Log.log`
    theme.spring.keys.dart          typed context.theme
    messages.spring.keys.dart       typed context.messages
  resources/                   the resources: application*.properties, application.yml,
                               themes/*.yml, messages*.properties
  src/app/                     the home (sections), app properties, language, lifecycle and route logs
  src/api/                     the server's API: models, HTTP service clients, the WebSocket client,
                               the session transports, the cookie jar, the browser page,
                               ProblemDetail helpers
  src/account/                 Session, the AuthenticationProvider, Login screen, account button,
                               Keycloak (roles, tokens on calls)
  src/catalog/ basket/ orders/ stock/ support/ admin/ settings/ logs/ about/
assets/                        images, texts, a theme "from the server"
res/fonts/                     Roboto, Roboto Condensed (loaded by family, listed nowhere)
test/                          a test file per chapter, test/support/ (the fake server), goldens
```

## 1. The application

`lib/main.dart` is the whole of `main`:

```dart
@SpringBootApplication()
void main() => runApp(
  SpringApplicationWidget(application: () => springApplication),
);
```

`SpringApplicationWidget` starts the application (configuration files,
beans) and gives it to the widgets. There is no hand-written
`MaterialApp`, and no `home`: the screens of the navigation make the app
(below). The app widget is built from `spring.flutter.app.*` in
`lib/resources/application.properties` (`type=material`, the title, no
debug banner), its locales from the message files, and its themes from
`application.yml` (chapter 3). The `MaterialApp` of `type=material` is
built by `spring_boot_starter_flutter_material`, which is in the
dependencies next to `material_ui`, the library of the Material widgets
the pages import (`package:material_ui/material_ui.dart`).

- **Platform profiles.** The platform the app runs on is an active
  profile: `mobile` with `android` or `ios`, `desktop` with `macos`,
  `windows` or `linux`, and `web`. Each profile may have its own file,
  read on that platform only:
  `application-mobile.properties` puts the sections in a bottom bar,
  `application-desktop.properties` and `application-web.properties` in a
  side rail. The setting is `app.navigation`, bound to `AppProperties`
  (`lib/src/app/app_properties.dart`), which `HomePage` reads.
  `application-desktop.properties` also sets the window: a transparent
  title bar (`HomePage` leaves room for the window buttons with
  `DesktopWindow.insetsOf` and its app bar is a `WindowDragArea`), opening at
  1280x800 and not smaller than 800x600 (`spring.flutter.desktop.window.*`;
  `integration_test/desktop_window_test.dart` reads the window back:
  `flutter test integration_test/desktop_window_test.dart -d macos`).
  `application-android.properties` points the app at `10.0.2.2:8080`,
  the Android emulator's way to the computer. `@Profile(['!web'])` keeps
  two beans out of the browser (chapter 6).
- **Navigation** (`spring_boot_starter_flutter_navigation`, which the
  Flutter security starter brings and re-exports). Every screen is a
  widget with `@ScreenRoute`: `@ScreenRoute('/books/{isbn}')` on
  `BookPage`, `/settings`, `/admin`, `/login` and the others. `HomePage`
  (`lib/src/app/home_page.dart`) is a shell,
  `@RouteShell(branches: ['/catalog', '/basket', '/orders', '/stock', '/more'])`:
  each section keeps its own stack, so switching sections loses nothing,
  and the other screens open over it. In `application.properties`,
  `spring.flutter.navigation.initial=/catalog` is the first screen and
  `spring.flutter.navigation.login=/login` the screen a guarded route
  sends a logged-out user to. Widgets navigate with `context.route`
  (`context.route.push('/settings')`) or the generated typed address
  (`BookPageRoute.to(isbn: isbn)`). On the web each screen has its address
  in the browser (`/books/9780441013593`), reload included.
- **Deep links.** `spring.flutter.navigation.deep-links.scheme=neonbooks`:
  `neonbooks://books/9780441013593` opens a book from a link outside the
  app. The generator writes the scheme into `ios/Runner/Info.plist`,
  `macos/Runner/Info.plist` and `android/app/src/main/AndroidManifest.xml`
  (a marked block it keeps up to date; an edit by hand inside it fails the
  build). See the navigation starter's
  [README](../../framework/starters/spring_boot_starter_flutter_navigation/README.md).
- **`NavigatorObserver` beans** observe the app's navigators:
  `RouteLog` (`lib/src/app/route_log.dart`) logs every screen opened and
  closed (`open /books/9780441013593`).
- **The app lifecycle** arrives as application events. `LifecycleLog`
  (`lib/src/app/lifecycle_log.dart`) logs each `AppLifecycleStateEvent`,
  and the `ContextPausedEvent` and `ContextRestartedEvent` that follow
  when the app goes to the background and comes back (the context is
  paused: chapter 8).
- **`@Log`** gives a class a `log` getter, generated into
  `lib/spring_gen/log.spring.dart`, which the class's library imports
  (`import 'package:neon_books_app/spring_gen/log.spring.dart';`), and the
  same logger as `<Class>Log.log` for static code (Lombok's `@Slf4j` in
  Java). The logger is named `topic:` (`neon.lifecycle`), else
  `neon_books_app.LifecycleLog`.
- **Checked at startup.** `ApiProperties` (`lib/src/api/api_properties.dart`)
  is `@ConfigurationProperties('api')` with constraints (`@NotBlank`,
  `@Matches`), and `AppProperties` limits the title's length. A bad
  value, such as an `api.base-url` that is no `http` URL, stops the start
  and the failure report shows on screen, instead of the first request
  failing later.

Try: `flutter run -d macos` and `flutter run` on a phone; send the app
to the background and watch the console (`neon.lifecycle`).

Test: `test/app_test.dart` (the profiles on a phone and on a desktop, the
lifecycle events, the `NavigatorObserver`, a failed start).

## 2. State in beans

The app's state is in beans, not in `State` objects, so every screen and
every service reads and changes the same object, and switching sections
loses nothing.

- **`@ChangeNotifierComponent`**: `Basket` (`lib/src/basket/basket.dart`),
  `Catalog` (`lib/src/catalog/catalog.dart`), `Session`
  (`lib/src/account/session.dart`), `LanguageSelection`
  (`lib/src/app/language.dart`). They are plain classes. The generated
  proxy of each bean is a `ChangeNotifier` and notifies after every
  method (for a method returning a `Future`, once it completes).

  ```dart
  @ChangeNotifierComponent()
  @BuildContextAccess()
  @Log(topic: 'neon.basket')
  class Basket {
    ...
    /// How many books (the badge).
    int get count => _items.values.fold(0, (sum, item) => sum + item.quantity);

    /// One more copy of [book].
    Future<void> add(Book book) => setQuantity(...);
  }
  ```
- **`@NotifyListeners`** on classes that extend `ChangeNotifier`
  themselves: `LiveStock` (`lib/src/stock/live_stock.dart`) and
  `SupportChat` (`lib/src/support/support_chat.dart`). Their news arrives
  in stream callbacks, not in method calls, so they call
  `notifyListeners()` there themselves. The annotation adds the call
  after their public methods; `exclude:` leaves out `LiveStock.stop`
  (called while the screen closes) and `SupportChat.join`.
- **`SpringStatelessWidget<(...)>`** gets the beans of its record as
  `beans`: `BasketBadge`, `BasketPage`, `CatalogList`, `MorePage`,
  `SettingsPage`, ... One bean stays in place (`<(Basket,)>`). Several
  get a typedef named after the widget, one bean per line:

  ```dart
  /// The beans of [BasketPage].
  typedef BasketPageBeans = (
    Basket,
    Session,
    OrderService,
  );

  class BasketPage extends SpringStatelessWidget<BasketPageBeans> {
  ```

  **`SpringStatefulWidget<(...)>`** with a `SpringState` is for screens
  with their own state: `CatalogPage` (the search field), `BookPage`,
  `LoginPage`, `AdminPage`, `OrdersPage`, `ChatInput`, ...
- **`@BuildContextAccess`** generates `context.basket`, `context.catalog`,
  `context.session` and `context.languageSelection` (imported from
  `spring_gen/main.spring.dart`). `BookTile` calls `context.basket.add(book)`;
  `AccountButton` listens to `context.session` with a
  `ListenableBuilder`.
- **Only the widgets that read a bean rebuild.** `BasketBadge` reads
  `basket.count`, so a book added anywhere rebuilds it; the book tile
  only calls `basket.add` and is not rebuilt. `CatalogPage` only calls
  `catalog.search`, so a new answer rebuilds `CatalogList`, not the page
  with the text field. One rule to keep in mind: a read outside every
  build (in `initState`, in another bean) makes every widget holding the
  bean listen from then on. So `CatalogPage.initState` calls
  `catalog.search('')`, and `CatalogRefresh` calls `catalog.reload()`,
  instead of reading `catalog.books`.

Try: add books from the catalog and watch the badge; search, then switch
sections and come back.

Test: `test/state_test.dart` (which widgets rebuild, recorded with
Flutter's `debugOnRebuildDirtyWidget`; `context.basket`; a bean changed
by a service).

## 3. Themes

There is no `ThemeData` in the code. `lib/resources/application.yml`
holds the part shared by every theme (seed color, fonts per text role,
shapes, components, spacing, the app's own `brand` tokens) and what the
standard `dark` theme changes. It imports one file per custom theme
(`spring.config.import`):

| File | Theme |
|---|---|
| `lib/resources/themes/neon.yml` | the bookstore's pink and cyan, full-round buttons |
| `lib/resources/themes/neon-night.yml` | `extends: neon`, `brightness: dark` |
| `lib/resources/themes/sepia.yml` | its own colors, nearly square shapes, no splash |
| `lib/resources/themes/high-contrast.yml` | `extends: light`, `contrast: 1.0` |
| `assets/remote/winter.yml` | a theme as the server could send it, loaded at run time |

```yaml
# lib/resources/themes/neon-night.yml: everything of `neon`, dark
spring:
  flutter:
    theme:
      themes:
        neon-night:
          extends: neon
          brightness: dark
```

- **Fonts from an asset folder.** `res/fonts/roboto/` and
  `res/fonts/condensed/` are listed under `flutter: assets:` only, not
  under `flutter: fonts:`. The starter loads every font file into the
  family the file names, and the theme names the families (`Roboto`,
  `Roboto Condensed`).
- **The app's own values.** Widgets read the theme shown with
  `SpringTheme.of(context)`. `ThemeBanner`
  (`lib/src/settings/settings_page.dart`) reads the brand tokens,
  `tokenColor('brand.accent')` and `tokenNumber('brand.banner-height')`,
  and `space('m')` and `shape('large')`. `ThemePreview`
  (`lib/src/settings/theme_preview.dart`) uses `space`, `shape('small')`
  and `textStyle('code')`. The other screens use `space` and `shape`
  too.
- **Switching.** Settings (`lib/src/settings/settings_page.dart`) is a
  `SpringStatelessWidget<SettingsPageBeans>` (`ThemeSelection`,
  `SpringThemes`, `LanguageSelection`, `AppAssets`). A tap on a theme
  calls `selection.select(name)`, and the whole app changes at once.
  The choice is kept between runs (`spring.flutter.theme.remember`, on by
  default) and shown again while the splash shows. "Load a theme from
  the server" passes `assets/remote/winter.yml` to `SpringThemes.loadYaml`
  and selects `winter`; a kept `winter` is ignored at the next start,
  since nothing loads it then.
- **Checked at the start.** A misspelled key or value fails the start,
  naming the property.

- **Loaders and the splash.** `loaders.*` and `splash` in
  `lib/resources/application.yml`. The app starts with the splash (the leaf,
  "NEON Books" and a bar that follows the start; at least a second), and on
  the web the page shows the same splash before Flutter runs (build_runner
  writes it into `web/index.html`). Where the app really waits for the server
  it uses them: the catalog and the orders show a skeleton of the list
  (`ThemeSkeleton`, `BookTilePlaceholder`), a book and About a bar, and
  "Order" a bar under the button while the order is sent. Settings has a
  Loaders section with a skeleton, an indeterminate bar and a bar with the
  progress of a fake download, next to the YAML that makes them
  (`lib/src/settings/loaders_preview.dart`).
- **Markdown and code.** Settings shows
  `lib/resources/content/theme-preview.md` with `MarkdownView.resource`
  (`ThemeMarkdown` in `lib/src/settings/theme_preview.dart`). The headings
  and text follow the theme's text styles; the Dart and YAML blocks are
  split by the languages of `themes/code.yml` (`syntax.<language>`, a
  copy of farum-azula/themes: the starter knows no language by itself)
  and colored by `styles.code`: a background and a comment color shared
  in `application.yml`, and each theme's own colors in `themes/*.yml`
  (`dark` sets none and uses its color scheme). Every block has a copy
  button (`styles.code.copy`).

Try: More → Settings and pick each theme, then restart: the app opens in
it. `flutter run --dart-define=SPRING_FLUTTER_THEME_ACTIVE=neon` starts in
one when no choice is kept.

Test: `test/themes_test.dart` (the themes and their order, `extends`,
the fonts, switching, `loadYaml`, a broken property, the code colors of
`styles.code`), `test/loaders_test.dart`
(the splash and its hand-over, the catalog's skeleton until the server
answers, the Loaders section, the quoted YAML lines) and the
screenshots of Settings and of its Markdown in every theme (chapter 11).

## 4. Texts

Every text is in `lib/resources/messages.properties` (English) and
`messages_ja.properties` (Japanese), read with
`context.message('basket.added', args: [book.title])`. The app supports
the languages of these files.

Settings → Language picks a language or follows the device. The starter
has a property for the supported locales but none for the one shown, so
a `FlutterAppCustomizer` bean (`LanguageCustomizer`,
`lib/src/app/language.dart`) sets the app widget's `builder`. It wraps
the navigator in `Localizations.override`, driven by the
`LanguageSelection` bean; `context.message` and Flutter's own widgets
follow at once.

The validation messages of the Admin form use Spring's error codes
(`Pattern.newBook.isbn`, `NotBlank`, `typeMismatch.newBook.price`), so
they are translated in the same files (chapter 9).

Try: Settings → 日本語, or a device in Japanese.

Test: `test/texts_test.dart`; the screenshots `japanese.png` and
`about_japanese.png`.

## 5. Assets

`AppAssets` (`lib/src/about/app_assets.dart`) gets the app's assets
injected as `Resource` values:

```dart
@Component()
class AppAssets {
  AppAssets(
    @Value('asset:assets/images/leaf.png') this.logo,
    @Value('asset:assets/texts/about.txt') this.about,
    @Value('asset:assets/images/sample_cover.png') this.sampleCover,
    @Value('asset:assets/remote/winter.yml') this.winterTheme,
  );
  ...
}
```

The logo is shown with `AssetImage(key)`. The About text is read with
`readAsString()`, and its Japanese file `about_ja.txt` is found next to
it with `createRelative`. The sample cover is what the Admin screen
uploads, and `winter.yml` is the "server's" theme. The generator checks
each `asset:` against `flutter: assets:` in `pubspec.yaml`, so a missing
file fails the build. Config files and messages stay in
`lib/resources/` (the classpath, embedded into the generated code).

Try: More → About, in English and in Japanese.

Test: `test/assets_test.dart`; the screenshots `about.png` and
`about_japanese.png`.

## 6. Server access

The server's API (see [API](#api)) is written as Dart interfaces; the
generator writes the HTTP and WebSocket code:

```dart
@HttpExchange('/api/books')
abstract interface class CatalogClient {
  /// `GET /api/books?q=dune&page=0`; a `null` query is left out.
  @GetExchange()
  Future<PageOfBooks> page({
    @RequestParam('q') String? query,
    @RequestParam('page') int? page,
  });
  ...
}

@Configuration()
@ImportHttpServices(group: 'server', types: [AccountClient, CatalogClient, ...])
class ApiConfig { ... }
```

The interfaces are HTTP service clients, as in Spring: `@ImportHttpServices`
puts them into the `server` group, whose `RestClient` has the base URL
and the read timeout of `spring.http.serviceclient.server.*`, and the
generator writes each call on it.

| Client | File | Shows |
|---|---|---|
| `CatalogClient` | `lib/src/api/catalog_client.dart` | `@HttpExchange('/api/books')`, `@RequestParam` annotations left out when `null`, `@PathVariable`, bytes (`Future<Uint8List>`, `accept: ['image/*']`), `@Retryable` on the interface |
| `AccountClient` | `lib/src/api/account_client.dart` | a form body (`contentType: applicationFormUrlencoded`, its fields `@RequestParam` annotations), `Future<ResponseEntity<void>>` |
| `ShopClient` | `lib/src/api/shop_client.dart` | `PUT` with a JSON body, `Future<ResponseEntity<ShopOrder>>` (status, `Location`) |
| `AdminClient` | `lib/src/api/admin_client.dart` | a multipart upload (`@RequestPart('file') MultipartFile`), `DELETE`, raw JSON |
| `StockClient` | `lib/src/api/stock_client.dart` | `EventStream<StockChanged>`: server-sent events, reconnecting with `Last-Event-ID` |
| `SupportSocket` | `lib/src/api/support_socket.dart` | `@WebSocketClient`: an `@OnMessage` stream, `@SendMessage`, `close()` |

- **The session.** The server keeps the user in an HTTP session and
  protects `POST`, `PUT` and `DELETE` with a CSRF token in the
  `XSRF-TOKEN` cookie. A browser would handle both; a native app does it
  itself. `SessionTransport` (`lib/src/api/session_transport.dart`)
  wraps the network: it sends and stores the cookies of the `CookieJar`
  (`lib/src/api/cookie_jar.dart`) and copies the token into the
  `X-XSRF-TOKEN` header. `ApiConfig` (`lib/src/api/api_config.dart`)
  declares the platform's transport as the bean `networkTransport`, and
  the session transport as the `@Primary` `HttpTransport` that every
  HTTP service client uses. The network transport takes the starter's
  `AllowedAddresses`: it calls only the `server` group's base URL and the
  Keycloak issuer, every other address is denied. Only requests to the
  server (`api.base-url`) get
  the session: the Keycloak login of chapter 7 goes through the same
  bean, and the server's cookies are none of Keycloak's business.
- **The session in a browser: the starter's.** The browser keeps the
  cookies itself and hides the session cookie (`HttpOnly`) from the app,
  so on the web the app declares no transport of its own (both beans of
  `ApiConfig` are `@Profile('!web')`) and the starter's is used: the
  browser's `fetch`, told to send the cookies to the server because it is
  another origin than the page (`spring.flutter.security.web.server-url=${api.base-url}`
  in `application-web.properties`; the server allows it, CORS with
  credentials), and `CsrfCookieHttpTransport`, which copies the server's
  `XSRF-TOKEN` cookie into the `X-XSRF-TOKEN` header of unsafe requests
  to that server only (the page reads the cookie: it is no `HttpOnly`,
  and cookies ignore ports). The form login works in a browser this way
  too.
- **The chat's handshake** carries the session cookie:
  `SupportHandshake` (`lib/src/api/support_handshake.dart`) is a
  `WebSocketHandshakeInterceptor` bean.
- **Retries.** `@Retryable` on `CatalogClient`
  (`spring.resilience.enabled=true`) tries a catalog read twice more when
  it failed without an answer (`ResourceAccessException`: no connection,
  a timeout); a call that got an answer is never sent again. The Logs
  screen shows each attempt (`---> GET ...`) when the server is down.
- **Errors.** A 4xx answer is an `HttpClientErrorException`, a 5xx an
  `HttpServerErrorException`, no answer a `ResourceAccessException`.
  `CatalogService.find` turns a 404 into `null`, and the screen says
  "There is no book ...". The Admin form shows the field errors of a 400
  ProblemDetail under its fields (`fieldErrorsOf`,
  `lib/src/api/problems.dart`). `errorMessage`
  (`lib/src/app/messages.dart`) says "The server cannot be reached" for
  a `ResourceAccessException`.
- **Properties.** The group's base URL and read timeout, the logger
  level and the socket's reconnect back-off are
  `spring.http.serviceclient.server.*`, `logging.level.web.client` and
  `spring.websocket.client.config.*` in `application.properties`; the
  event stream reconnects after 3 s, with `Last-Event-ID`.

Try: with the server running, open Live stock while the server's restock
job runs; open a book; stop the server and watch the catalog's error and
the retries in Logs.

Test: `test/server_access_test.dart` (query parameters and JSON,
`@Retryable`, a 404, cookies and the CSRF header, logout,
`ResponseEntity` with `Location`, the multipart upload, the event stream
on screen, the chat with the session cookie, the server's field errors in
the Admin form).

## 7. Login & roles

The app lists one package for all of it,
[`spring_boot_starter_flutter_security`](../../framework/starters/spring_boot_starter_flutter_security/README.md):
it brings and re-exports the Flutter and navigation starters, the OAuth2
client and `spring_security_core`, and adds the platform code of logins
and secrets (an app without a login lists only the Flutter starter and
carries none of it). Its `testing.dart` gives the tests `withMockUser`.
The RestClient starter is listed on its own: the app writes HTTP service
clients (chapter 6), and an app lists every starter whose feature it
uses, even one another starter brings
([the packages an application lists](../../docs/packages.md)).

- **Logging in.** The Login screen (`lib/src/account/login_page.dart`)
  calls `Session.login`. `Session` asks Spring Security's
  `AuthenticationManager`, which `spring_security_core` builds around the
  app's `AuthenticationProvider` bean, `ServerAuthenticationProvider`
  (`lib/src/account/server_authentication_provider.dart`). The provider
  posts the form login to `/api/login` (after a `GET /api/me` for the
  CSRF cookie, when there is none yet), reads `/api/me` and returns a
  `UsernamePasswordAuthenticationToken` with the roles as authorities. A
  401 becomes a `BadCredentialsException`: "Wrong user name or
  password".
- **The user.** `Session` puts the result into the
  `SecurityContextHolder` (outside any zone there is one security context
  for the whole app) and publishes a `LoggedIn` event, a plain object.
  `Basket` and `SupportChat` listen to it with `@EventListener`.
- **Role checks.** `@PreAuthorize("hasRole('ADMIN')")` on `AdminService`
  (`lib/src/admin/admin_service.dart`) and
  `@PreAuthorize('isAuthenticated()')` on `OrderService`
  (`lib/src/orders/order_service.dart`) check the user before any request
  is sent. A USER calling an admin method gets an
  `AccessDeniedException`; ordering without a login, an
  `AuthenticationCredentialsNotFoundException`.
- The Admin entry of More appears for admins only (`session.isAdmin`).
  `Session` tells the widgets itself (a `@ChangeNotifierComponent`),
  because it also runs the logins; an app without such a bean gets the
  same from the package's `PrincipalNotifier`: `context.principal`,
  `PrincipalBuilder` and `PrincipalView(hasRole: 'ADMIN', ...)`.
- **Logging out** (the account menu) posts `/api/logout`, clears the
  `SecurityContextHolder` and the cookies, and publishes `LoggedOut`: the
  chat closes its socket and the basket empties.

All of this is a convenience for the user: the app hides what a user may
not do and does not send what would fail. The protection is the
server's, which checks the session and the role of every request again.

Try: log in as `ada`, then as `root`; More shows Admin only for `root`.

Test: `test/security_test.dart` (a wrong password, a USER, an ADMIN,
`@PreAuthorize` with `withMockUser` from
`package:spring_boot_starter_flutter_security/testing.dart`, logout).

### Single sign-on with Keycloak

With the `sso` profile (`--dart-define=SPRING_PROFILES_ACTIVE=sso`, and
the server with `--spring.profiles.active=dev,sso`), the Login screen
has one button, "Sign in with Keycloak", and the password is typed into
Keycloak's page, never into the app. Afterwards the app is the same: a
user in the `SecurityContextHolder` with `ROLE_*` authorities, the same
`Session`, `@PreAuthorize`, Admin entry and `LoggedIn` event. How the
login happens depends on the platform, for the security of the tokens:

| Platform | Who logs in | The tokens | The server knows the user by |
|---|---|---|---|
| iOS, Android, macOS | the app: `OAuth2LoginService` (`NativeOAuth2LoginService`), a public client with PKCE, Keycloak's page in the system's login window (`ASWebAuthenticationSession`'s Safari sheet, a Chrome Custom Tab), back to `books.neon.app:/oauth2/callback` | the platform's secure storage (Keychain, Keystore); the DPoP key in the Secure Enclave / Keychain or the Android Keystore | `Authorization: DPoP` and a proof (Keycloak announces DPoP), else `Bearer` |
| Windows, Linux | the same, back to `http://127.0.0.1:<free port>/oauth2/callback` (a loopback server of the app) | DPAPI, libsecret (the DPoP key too) | `Authorization: DPoP` and a proof, else `Bearer` |
| Web | the server (`oauth2Login()`): `OAuth2LoginService` (`ServerOAuth2LoginService`) sends the page to `<server>/oauth2/authorization/keycloak`, and it comes back | on the server only; the page holds the `HttpOnly` session cookie | the session |

An app cannot keep a secret (anyone can read it out of the binary), so
it logs in without one; PKCE makes a code caught by another app useless.
The system's login window, never a WebView, shows Keycloak's page: the
app cannot read the password, and a login the system already has is
reused. A web
page has no safe place at all for tokens (any injected script reads
them), so the server logs the web app in and keeps them. The reasons in
full: [the roadmap](../../roadmap/spring_boot_starter_oauth2_client.md#which-flow-where-the-security-decision).

- **Configuration, no code.** `application-sso.properties` sets
  `neon.sso.enabled` (`SsoProperties`, `lib/src/account/sso_properties.dart`),
  which the Login screen reads. The native apps' registration is
  `spring.security.oauth2.client.registration.keycloak.*` in a document
  of `application.properties` guarded by `on-profile=sso & !web` (the
  web has none: no tokens in the browser; its login service is the
  server's, configured by `spring.flutter.security.web.*` in
  `application-web.properties`); another
  document, `sso & (windows | linux)`, changes the redirect to the
  loopback. The issuer is `http://localhost:8180/realms/neon` everywhere:
  the server accepts only tokens of that issuer, so the Android emulator
  reaches Keycloak through `adb reverse tcp:8180 tcp:8180` rather than
  `10.0.2.2`.
- **The login.** `Session.signInWithKeycloak` calls
  `OAuth2LoginService.login('keycloak')` of
  `spring_boot_starter_flutter_security`, the same call on every
  platform: a native app logs in itself, with its secure storage and
  login window, on the registration of
  `spring_boot_starter_oauth2_client`; the web app leaves for the
  server's `/oauth2/authorization/keycloak` (the result is an
  `OAuth2LoginRedirected`, the app starts again after the login). The user is named by `preferred_username`
  (`user-name-attribute`), and `KeycloakRolesMapper`
  (`lib/src/account/keycloak.dart`), a `GrantedAuthoritiesMapper` bean,
  turns the realm roles of the `roles` claim into `ROLE_USER` and
  `ROLE_ADMIN`.
- **Tokens on the calls.** `KeycloakTokenInterceptor`, a
  `ClientHttpRequestInterceptor` that a
  `RestClientHttpServiceGroupConfigurer` bean puts on the `server`
  group, has the starter's `OAuth2ClientHttpRequestInterceptor` put the
  token (refreshed a minute before it expires) on every call of a
  Keycloak user. Keycloak announces
  DPoP in its metadata, and the registration's `dpop` is `auto` by
  default, so the tokens are bound to the app's key (the `DPoPKey` bean
  of `spring_boot_starter_flutter_security`: the Secure Enclave, the
  Android Keystore, the `SecretStore` on desktops): each call carries
  `Authorization: DPoP <token>` and a fresh proof, and a stolen token is
  useless without the device. Not a default registration for every call
  (`spring.security.oauth2.client.restclient.client-registration-id`):
  as in Spring Security, the interceptor then fails every call made while
  nobody is logged in, and the catalog is public. The support chat's
  handshake carries the token too (`SupportHandshake`, with
  `OAuth2AccessTokenHeaders`: a DPoP token gets a proof for `GET` of the
  `http(s)` form of the `ws://` URL). A 401 to a token
  that looked valid marks it expired (the interceptor does it).
  The logout deletes the DPoP key; the next login makes a new one.
- **Restarts.** `Session.restore` runs at `ApplicationReadyEvent` and
  calls `OAuth2LoginService.restore`: a native app brings the user back
  from the stored tokens (offline too); the web app asks the server's
  `/api/me` with its cookie (`spring.flutter.security.web.user-endpoint`),
  which is how it finds the user after Keycloak sent the page back, or
  after a reload. `/api/me` answers `name`, `authorities` and, after a
  Keycloak login, `registrationId`: the starter's contract (a form login
  of the server is restored the same way).
- **Logout.** A native app revokes its tokens at Keycloak and forgets
  them, without a window: Keycloak's session in the browser stays, so
  the next login may not ask for the password. `Session.logout(endSession:
  true)` also ends Keycloak's session in the login window (back to
  `books.neon.app:/oauth2/logout`), which iOS and macOS announce with
  their "wants to use localhost to Sign In" prompt.
  The web app's `OAuth2LoginService.logout` posts `/api/logout` with the
  CSRF token (`spring.flutter.security.web.logout-url`); the server
  answers with Keycloak's logout URL (`{"logoutUrl": ...}`), and the page
  goes there and comes back logged out.
- **Android** catches the redirect with
  `spring_boot_starter_flutter_security`'s `RedirectReceiverActivity`, declared with the scheme `books.neon.app`
  in `android/app/src/main/AndroidManifest.xml`. iOS and macOS need
  nothing: the login session waits for the redirect URI's scheme.

Try: on macOS, "Log in", "Sign in with Keycloak", `root` / `root-secret`
in the sheet; Admin appears. Quit and start the app again: still `root`.
In a browser at `http://localhost:5050/`, the same button leaves for
Keycloak and comes back logged in.

Test: `test/sso_test.dart` (Keycloak played by the fake server, the
login window by a fake that logs in at once: the button, root's roles,
the Bearer token on calls and none on anonymous ones, no server cookie
sent to Keycloak, a closed login page, a restart that restores the user,
the logout's revocation and end of session; and the web, through the
starter with a fake page: the navigation to the server, the user after
the return (a Keycloak and a form login), the CSRF header from the
page's cookie, the logout URL; and the optional spa profile below).

#### The web app without a server login (spa mode)

The web app above lets the server log in (server mode, the default and
the stronger choice: no token in the browser). An app without a server
of its own logs in from the browser instead
(`spring.flutter.security.web.mode=spa`): a public client with PKCE, the
page as the redirect URI, the tokens in the tab's memory, DPoP with a
WebCrypto key the page cannot export. The optional `spa` profile shows it
with the same code (`Session` calls the same `OAuth2LoginService`):

```sh
flutter run -d chrome --dart-define=SPRING_PROFILES_ACTIVE=sso,spa
```

- `lib/resources/application-spa.properties`: the mode, the registration
  of Keycloak's public browser client `neon-web` (redirect URI
  `{baseUrl}/`, the page; `dpop=auto`), the post-logout address, and the
  page's Content Security Policy
  (`spring.flutter.web.content-security-policy`). The build reads only
  the files it sees (`application-web.properties` and profiles named in
  files), so this run gets no CSP header; name the profile in a file
  (`spring.profiles.active=sso,spa` in `application-web.properties`) to
  have the build write the policy into `web/_headers` for a production
  host and `flutter run` send it.
- Keycloak's `neon-web` client allows the page's origin
  (`http://localhost:5050`) on its token, user info and revocation
  endpoints (CORS) and the page as redirect and post-logout URI; a
  realm imported before it existed needs it added (import
  `example/keycloak/neon-realm.json` again).

Try: "Sign in with Keycloak", `ada` / `ada-secret` at Keycloak, back on
the page logged in. Reload: a short trip to Keycloak (`prompt=none`,
nothing shown) and the page is logged in again. "Log out": Keycloak's
logout, back on the page; a reload stays logged out.

What the profile does not do: the calls to the server guide stay
anonymous. Sending the access token needs the token interceptor of
`KeycloakConfig` on the web too (its profile is `sso & !web`), and the
server's CORS must allow the `Authorization` and `DPoP` headers (the
server guide allows the session's `X-XSRF-TOKEN`). The roles mapper of
`KeycloakConfig` is native-only as well, so Admin stays hidden.

Test: `test/sso_test.dart`, group "the web app in spa mode": the profile
starts the spa login, "Sign in with Keycloak" leaves for Keycloak as
`neon-web` with PKCE, back to the page, nothing in `localStorage`. The
login against the real Keycloak:
`framework/starters/spring_boot_starter_flutter_security/test/spa_keycloak_e2e_test.dart`.

## 8. Cache & scheduling

- **Caching.** `CatalogService` (`lib/src/catalog/catalog_service.dart`)
  is the catalog the screens read. Its answers are kept in memory, so
  going back to a page or a book shows it at once without a request:

  | Method | Annotation |
  |---|---|
  | `page(query, page)` | `@Cacheable('catalog')`: one entry per query and page |
  | `find(isbn)` | `@Cacheable('books', unless: '#result == null')`: a missing book is not remembered |
  | `cover(isbn)` | `@Cacheable('covers', unless: '#result == null')` |
  | `refresh()` | `@CacheEvict.of(cacheNames: ['catalog', 'books'], allEntries: true)`: covers rarely change |
  | `coverChanged(isbn)` | `@CacheEvict('covers', key: '#isbn')`, after an upload |

  The caches are configured with `spring.cache.*`; `covers` holds at
  most 50 entries.
- **A scheduled refresh.** `CatalogRefresh`
  (`lib/src/catalog/catalog_refresh.dart`) runs every
  `catalog.refresh-interval` (5 minutes):

  ```dart
  @Scheduled(
    fixedDelayString: r'${catalog.refresh-interval:5m}',
    initialDelayString: r'${catalog.refresh-interval:5m}',
  )
  Future<void> refresh() async { ... }
  ```

  It empties the caches and reloads the page on screen, so new books and
  prices show up. Only in the foreground: when the app goes to the
  background, `SpringApplicationWidget` pauses the context, which stops
  `@Scheduled` tasks (and the chat's socket), and starts them again when
  the app comes back. `spring.flutter.lifecycle.pause-in-background=false`
  would keep them running.

Try: `flutter run --dart-define=CATALOG_REFRESHINTERVAL=30s`, change a
price on the server and wait; send the app to the background and watch
Logs.

Test: `test/cache_scheduling_test.dart` (one request per page, misses
not cached, eviction, the schedule paused in the background).

## 9. Validation

The Admin form is checked in the app before anything is sent. `NewBook`
(`lib/src/api/models.dart`) carries the constraints:

```dart
@Introspected()
class NewBook {
  @NotBlank()
  @Matches(r'^97[89]\d{10}$')
  String isbn = '';
  ...
  @Positive()
  @Max(1000)
  double price = 0;
}
```

`BookForm` (`lib/src/admin/book_form.dart`) binds the form's texts onto a
`NewBook` with a `DataBinder` ("twelve" as a price is a `typeMismatch`
error) and checks it with the auto-configured `BeanValidator`. The field
errors carry Spring's codes. The Admin screen asks the `MessageSource`
for their texts (`getMessageFromResolvable`), in English or Japanese.
What the server still refuses comes back as a ProblemDetail (chapter 6).

Try: Admin, "Add the book" with an empty form, then with the ISBN
`978-0`.

Test: `test/validation_test.dart` (the codes, the messages in both
languages, the form showing them without a request); the screenshot
`admin_errors.png`.

## 10. Logging

The app logs through `SpringLog`: the `@Log` getters, with structured
fields (`log.info('order placed', fields: {...})`). `logging.*` in
`application.properties` sets the levels (`neon` and `web.client`, the
`RestClient` calls, at debug).
The logging starter writes Spring Boot's console lines, which
`flutter run` shows, and keeps the last 500 records in the `LogBuffer`
bean. The Logs screen (`lib/src/logs/logs_page.dart`) is a
`SpringStatefulWidget<(LogBuffer,)>` that shows
`buffer.watch(LogQuery(minLevel: ...))`, filtered by level. The Admin
screen shows the server's own log (`GET /api/admin/logs`).

Try: More → Logs, Debug: the server calls (`---> GET ...`), the screens
opened, the cookies stored.

The starter's debug panel is in the debug builds (no
`spring.flutter.debug.enabled` is set, so a release build has none of
it): ⌘⇧D / Ctrl+Shift+D, or four quick taps and a fifth held three
seconds on a phone, opens the logs, the frame meter, the configuration,
the beans, the themes and the start of the running app.

Test: `test/logging_test.dart` (the levels, fields, the screen and its
filter).

## 11. Testing

The tests need no server, except the end-to-end ones.
`test/support/fake_server.dart` plays the server with a
`MockHttpTransport` and a `MockWebSocketTransport`. They replace the
app's network through `BeanOverride` instances, below the app's own session
transport (`BeanOverride<HttpTransport>(http, name: 'networkTransport')`),
so the cookies and the CSRF header are tested too.

- **Screens and services: `springBootTest`.** Most tests start the
  application once per file with `springBootTest` and the fake server's
  overrides; `setUp(app.markDirty)` gives every test a fresh context.
  A screen is shown under `SpringScope` and `SpringApp` (`showPage`,
  `test/support/app.dart`), or the whole app on the navigation's first
  screen (`showApp`); services are tested with plain `test` cases.
- **The whole app: `SpringApplicationWidget`.** Some tests start the app
  as `flutter run` does (`startApp`): the profiles, the lifecycle, the
  fonts, a failed start. `SpringApplicationWidget` takes no overrides
  yet, so the fake server's `application()` makes a copy of
  `springApplication` with the same overrides (a `BeanOverrideProcessor`
  in an `ApplicationContextInitializer`).
- **Golden screenshots.** `test/golden_test.dart` compares screens with
  `test/goldens/*.png`: the catalog, a book, the basket, live stock, the
  chat, the Admin errors, Login and the starter's login buttons,
  Japanese, About (English and Japanese), desktop, and in every theme of
  the files Settings and its Markdown with code (a gallery of the
  themes). They use real fonts: the app's Roboto files, the SDK's
  Material icons and a Japanese subset (`test/fonts/`,
  `test/flutter_test_config.dart`). Tagged `golden`: made on macOS and
  compared only there.
- **End to end.** `test/e2e_test.dart` runs the app's services against
  the real server guide over real sockets: the catalog and a cover, a
  wrong password, a user's basket and order (and no admin rights), an
  admin adding a book with a cover, live stock events, the support chat.
  It keeps the two guides honest: CI starts the server guide and runs it
  with the other tests. Tagged `e2e`.

| Chapter | Test |
|---|---|
| 1 | `test/app_test.dart` |
| 2 | `test/state_test.dart` |
| 3 | `test/themes_test.dart`, `test/loaders_test.dart`, `test/web_page_loader_test.dart` |
| 4 | `test/texts_test.dart` |
| 5 | `test/assets_test.dart` |
| 6 | `test/server_access_test.dart` |
| 7 | `test/security_test.dart`, `test/sso_test.dart` |
| 8 | `test/cache_scheduling_test.dart` |
| 9 | `test/validation_test.dart` |
| 10 | `test/logging_test.dart` |
| 11 | `test/golden_test.dart` |

```sh
(cd ../server_guide && dart run bin/main.dart) &  # for the e2e tests
flutter test --exclude-tags golden                # on any OS, with the server
flutter test --exclude-tags 'golden || e2e'       # without the server
flutter test --tags golden                        # macOS
flutter test --tags golden --update-goldens       # accept a new look
```

Tests see no system fonts, so the Japanese glyphs come from
`test/fonts/NotoSansJP-Subset.ttf`. It holds only the characters of
`messages_ja.properties` and `assets/texts/about_ja.txt`, cut from Noto
Sans JP (SIL Open Font License, `test/fonts/NotoSansJP-OFL.txt`). After
changing the Japanese texts, cut it again with
[fonttools](https://github.com/fonttools/fonttools):

```sh
fonttools varLib.instancer 'NotoSansJP[wght].ttf' wght=400 -o NotoSansJP-Regular.ttf
pyftsubset NotoSansJP-Regular.ttf --layout-features='*' \
  --text="$(sed -n 's/^[^=]*=//p' lib/resources/messages_ja.properties)$(cat assets/texts/about_ja.txt)" \
  --output-file=test/fonts/NotoSansJP-Subset.ttf
```

The images match on macOS only: Linux and Windows draw the letters
differently. Small differences between macOS versions, up to 0.5 % of
the pixels, are tolerated (`test/flutter_test_config.dart`).

## Limits

- **The web.** `flutter build web --release` builds. The page and the
  server must be on one site (`localhost` with two ports here,
  `app.example.com` and `api.example.com` in production): browsers drop
  the cookies of another site. The server allows the page's origin with
  credentials (CORS, `neon.cors.*`), and with SSO sends the browser back
  to `neon.app.web-url` (`http://localhost:5050/`), the port
  `spring.flutter.web.dev-server.port` gives `flutter run` on the web.
- **Deep links on Windows and Linux.** The `neonbooks://` scheme is
  written for iOS, macOS and Android only.
- **The language** is picked with a `FlutterAppCustomizer`, as no
  property sets the locale shown.

## API

The contract between this app and the server guide (the same section is
in [the server guide's README](../server_guide/README.md#api)):

Base URL `http://localhost:8080` (property `server.port`). JSON everywhere, errors as
`application/problem+json`.

Users (in memory, passwords stored as `{argon2}` hashes, generated once and written into
application.properties, never plain text): `ada` / `ada-secret` role USER, `root` / `root-secret`
roles USER and ADMIN.

Security (spring_boot_starter_security): one chain for the API, sessions, CSRF with
`CookieCsrfTokenRepository.withHttpOnlyFalse()` (the app reads cookie `XSRF-TOKEN` and sends
header `X-XSRF-TOKEN` on POST/PUT/DELETE, as Spring's SPA recipe), CORS from properties (for the
Flutter web build), form login at `POST /api/login` (fields `username`, `password`) answering
`204` on success and `401` on failure (custom success/failure handlers: no redirects, an API
client logs in), logout at `POST /api/logout` → `204`. Anonymous GETs of the catalog are allowed.

Single sign-on (both with the profile `sso`, Keycloak of `example/keycloak`): no form login; browsers
log in at `GET /oauth2/authorization/keycloak` and come back to `neon.app.web-url` with the session
cookie, native apps send Keycloak's access token (`Authorization: Bearer`, audience `neon-api`);
`POST /api/logout` → `200 {"logoutUrl"}` after a browser's Keycloak login (the page goes there),
else `204`.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/books?q=&page=` | anyone | catalog page (`Page`-like JSON: items, page, total), `@RequestParam` annotations, cached |
| GET | `/api/books/{isbn}` | anyone | one book, 404 ProblemDetail if unknown |
| GET | `/api/books/{isbn}/cover` | anyone | the cover image (`Resource`, `Range`, `Cache-Control`) |
| POST | `/api/books` | ADMIN | add a book, `@Valid` body (400 with field errors), 201 + `Location` |
| PUT | `/api/books/{isbn}/cover` | ADMIN | upload a cover (multipart `@RequestPart MultipartFile`) |
| DELETE | `/api/books/{isbn}` | ADMIN | remove (method security `@PreAuthorize` on the service) |
| GET | `/api/stock/events` | anyone | server-sent events `StockChanged {isbn, available}` (`EventStream` or `SseEmitter`), `Last-Event-ID` resume |
| GET | `/api/me` | logged in | `{name, roles, authorities, registrationId?}` (any kind of login) |
| GET | `/api/basket` | logged in | the user's basket (kept in the `HttpSession`) |
| PUT | `/api/basket/items/{isbn}` | logged in | set a quantity `{quantity}` |
| POST | `/api/orders` | logged in | order the basket: 201 `Order`; publishes `OrderPlaced` |
| GET | `/api/orders` | logged in | the user's orders (`@PostFilter` on the service: own orders; ADMIN sees all) |
| WS | `/ws/support` | logged in | support chat: JSON `ChatMessage {from, text, at}`; the handshake passes the security chain (session cookie); the server answers with a bot and broadcasts to admins |
| GET | `/actuator`-like `/api/admin/logs` | ADMIN | the last log lines from `LogBuffer` |

### The JSON the app reads and writes

The contract names the endpoints; the app's model classes
(`lib/src/api/models.dart`, all `@Introspected`) expect these bodies.
Unknown properties are ignored, and every property but the first of each
line has a default, so a server that sends more (or a little less) still
works:

| Body | JSON |
|---|---|
| a book | `{"isbn", "title", "author", "price", "available"}` |
| a catalog page | `{"items": [book...], "page", "size", "total"}` (`page` from 0; without `size`, the length of the page) |
| a new book (`POST /api/books`) | `{"isbn", "title", "author", "price"}` |
| a stock change (SSE data) | `{"isbn", "available"}` |
| `/api/me` | `{"name", "roles": ["USER", "ADMIN"], "authorities": ["ROLE_USER", ...], "registrationId"}` (`ROLE_USER` works too in `roles`; the web login reads `name`, `authorities` and `registrationId`) |
| `POST /api/logout` after a Keycloak login of the web app | `{"logoutUrl"}` |
| the basket | `{"items": [{"isbn", "title", "quantity"}]}` |
| a quantity (`PUT /api/basket/items/{isbn}`) | `{"quantity"}`, 0 removes the line |
| an order | `{"id", "user", "lines": [{"isbn", "title", "quantity"}], "total", "placedAt"}` (`id` a number or a text) |
| a chat message | `{"from", "text", "at"}` |
| `/api/admin/logs` | a JSON array of lines (strings, or objects with a `message`) |
| a 400 of `@Valid` | a ProblemDetail with `"errors": [{"field", "message"}]` (the web starter's format) |
