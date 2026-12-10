# NEON Books server — a guide to Spring Boot in Dart

This is the server of NEON Books, a small bookstore: a catalog with
covers, a basket, orders, live stock, a support chat, a supplier it
restocks from, and an admin's view of the logs.

It is a real application, and it is also the guide to this repository's
server side. Each chapter below names the features it uses and the files
where they are; read the chapters in order and open those files. Every
chapter has tests that check what it says.

Its client is the Flutter app of [`../flutter_guide/`](../flutter_guide/README.md).
The two share no code, only the [API](#api) below.

## Run it

```bash
cd example/server_guide
dart run build_runner build          # after changing beans (the generated *.spring.dart are committed)
dart run bin/main.dart               # dev: sample data, a local supplier, port 8080
dart run bin/main.dart --spring.profiles.active=prod
dart run bin/main.dart --spring.profiles.active=dev,sso  # single sign-on with Keycloak (chapter 4)
dart run bin/advanced.dart           # chapter 13
dart test                            # everything (unit and integration)
dart test --exclude-tags integration # without real sockets
```

Try it with curl. The cookie jar plays the part of the app, and `x` reads
the CSRF token from it:

```bash
J=/tmp/neon.txt; x() { grep XSRF-TOKEN $J | awk '{print $7}'; }
curl -c $J -b $J 'localhost:8080/api/books?q=dune'
curl -c $J -b $J -X POST -H "X-XSRF-TOKEN: $(x)" -d 'username=ada&password=ada-secret' localhost:8080/api/login -i
curl -c $J -b $J localhost:8080/api/me
curl -c $J -b $J -X PUT -H "X-XSRF-TOKEN: $(x)" -H 'Content-Type: application/json' \
     -d '{"quantity": 2}' localhost:8080/api/basket/items/9780441013593
curl -c $J -b $J -X POST -H "X-XSRF-TOKEN: $(x)" localhost:8080/api/orders -i
curl -N localhost:8080/api/stock/events          # live stock (orders and restocking change it)
curl localhost:8080/api/books/9780000000000      # 404 application/problem+json
```

Everything lives in a few places:

```text
bin/main.dart                 @SpringBootApplication — the whole entry point
bin/advanced.dart             chapter 13, runnable
lib/src/app.dart              @ComponentScan of lib/src/
lib/spring_gen/               generated: the module of lib/src/, log.spring.dart (the loggers of @Log)
lib/src/<area>/               shop, catalog, stock, orders, security, web, support, supplier, aop, admin
lib/src/advanced/             chapter 13 (active only with the `advanced` profile)
lib/resources/                the resources: configuration, messages, sample data, covers, templates
test/                         one or more test files per chapter; test/resources/ is the test classpath
tool/                         release_check.dart (chapter 14), hash_password.dart (chapter 4)
```

The [root README's Guide](../../README.md#guide) explains each feature in
general, and the package READMEs go into every detail. This guide shows
the features working together.

## API

This is the contract between this server and the Flutter app.

- **Base URL:** `http://localhost:8080` (the property `server.port`).
  Bodies are JSON; errors are `application/problem+json`.
- **Users** are kept in memory. Their passwords are `{argon2}` hashes,
  generated once and written into `application.properties`, never plain
  text: `ada` / `ada-secret` with the role USER, and `root` /
  `root-secret` with the roles USER and ADMIN.
- **Login:** a form posted to `POST /api/login` (fields `username` and
  `password`), answered `204` on success and `401` on failure. The
  success and failure handlers are the application's own, so an API
  client gets plain statuses, not redirects. Logout is `POST /api/logout`,
  answered `204`. The session is kept in a cookie.
- **CSRF:** the token travels in a cookie the app can read (`XSRF-TOKEN`,
  from `CookieCsrfTokenRepository.withHttpOnlyFalse(sameSite: 'Lax')`),
  and the app sends it back in the `X-XSRF-TOKEN` header on POST, PUT and
  DELETE, as in Spring's recipe for single-page apps.
- **No saved request** (`NullRequestCache`): an API has no page to
  return to after a login, so anonymous requests start no session.
- **CORS** comes from properties, for the Flutter web build.
- **Single sign-on** (the `sso` profile, [chapter 4](#single-sign-on-with-keycloak)):
  no form login; the users are Keycloak's (the same `ada` and `root`).
  A browser logs in at `GET /oauth2/authorization/keycloak` and comes
  back to the web app (`neon.app.web-url`) with the session cookie; a
  native app sends Keycloak's access token as `Authorization: Bearer`.
  `POST /api/logout` answers `200 {"logoutUrl": "..."}` after a Keycloak
  login of the browser (the page goes there to end the Keycloak session),
  `204` otherwise.
- Anonymous clients may read the catalog.

| Method | Path | Who | What |
|---|---|---|---|
| GET | `/api/books?q=&page=` | anyone | a page of the catalog (`Page`-like JSON: items, page, total), through `@RequestParam` annotations, cached |
| GET | `/api/books/{isbn}` | anyone | one book; a 404 ProblemDetail if unknown |
| GET | `/api/books/{isbn}/cover` | anyone | the cover image (`Resource`, `Range`, `Cache-Control`) |
| POST | `/api/books` | ADMIN | adds a book: a `@Valid` body (400 with field errors), 201 with `Location` |
| PUT | `/api/books/{isbn}/cover` | ADMIN | uploads a cover (multipart, `@RequestPart MultipartFile`) |
| DELETE | `/api/books/{isbn}` | ADMIN | removes a book (method security: `@PreAuthorize` on the service) |
| GET | `/api/stock/events` | anyone | server-sent events `StockChanged {isbn, available}` (`EventStream` or `SseEmitter`), resumed with `Last-Event-ID` |
| GET | `/api/me` | logged in | `{name, roles, authorities, registrationId?}` (an `Authentication` argument: any kind of login; `registrationId` after a Keycloak login of the browser) |
| GET | `/api/basket` | logged in | the user's basket, kept in the `HttpSession` |
| PUT | `/api/basket/items/{isbn}` | logged in | sets a quantity, `{quantity}` |
| POST | `/api/orders` | logged in | orders the basket: 201 with the `Order`; publishes `OrderPlaced` |
| GET | `/api/orders` | logged in | the user's orders (`@PostFilter` on the service: their own; ADMIN sees all) |
| WS | `/ws/support` | logged in | the support chat: JSON `ChatMessage {from, text, at}`. The handshake passes the security chain (the session cookie); a bot answers, and messages go to the admins |
| GET | `/api/admin/logs` (like an actuator endpoint) | ADMIN | the last log lines, from the `LogBuffer` |

The app has its own model classes matching this JSON; the two
applications share no Dart package.

### The JSON, as this server writes it

Properties are written sorted by name, and `null` values are left out
(`spring.json.default-property-inclusion=non_null`). Unknown
properties in requests are ignored.

| What | JSON |
|---|---|
| Book | `{"isbn": "9780441013593", "title": "Dune", "author": "Frank Herbert", "price": 9.99, "year": 1965, "tags": ["fiction"], "format": "PAPERBACK", "available": 5}` (`format`: `PAPERBACK`, `HARDCOVER`, `EBOOK`) |
| Page | `{"items": [Book, ...], "page": 0, "size": 10, "total": 8}` (`page` counts from 0, as does `?page=`) |
| New book (`POST /api/books`) | `{"isbn": "9780261102385", "title": "...", "author": "...", "price": 25.0, "year": 1954, "tags": [], "format": "HARDCOVER", "stock": 2}`: `isbn` has 13 digits and starts with 978 or 979, `title` and `author` are not blank, `price` > 0; the rest is optional |
| Cover upload | `multipart/form-data` with the image (PNG or JPEG, at most `neon.shop.max-cover-size`) in the part `file`; answered 204 |
| Basket | `{"items": [Line, ...], "count": 3, "total": 26.97}` |
| Line | `{"isbn": "...", "title": "Dune", "price": 9.99, "quantity": 3, "discount": 10, "total": 26.97}` (`discount` in percent) |
| Quantity (`PUT /api/basket/items/{isbn}`) | `{"quantity": 2}`: from 0 to 10, and 0 removes the book; 409 above the stock or the basket limit. The answer is the Basket |
| Order | `{"id": 1, "user": "ada", "lines": [Line, ...], "total": 26.97, "status": "PLACED", "placedAt": "2026-10-27T17:27:03.382Z", "payment": "sandbox-1"}` (`status`: `PLACED`, then `SHIPPED`); 409 for an empty basket |
| Me | `{"name": "root", "roles": ["ADMIN", "USER"]}` |
| StockChanged event | `id: 7`, `event: stock`, `data: {"isbn": "...", "available": 4}` |
| ChatMessage | `{"from": "ada", "text": "Hi", "at": "2026-10-27T17:27:03.382Z"}`; clients may send only `{"text": "..."}` |
| Log line | `{"time": "...", "level": "WARN", "logger": "neon.audit", "message": "...", "fields": {"request": "8f3a..."}}`; filtered with `?level=warn&logger=neon&q=text&limit=100` |
| Problem | `{"type": "about:blank", "title": "Not Found", "status": 404, "detail": "..."}` (no `instance`: Spring Framework 7.1 no longer fills it with the path). A 400 from `@Valid` adds `"errors": [{"field": "isbn", "message": "...", "rejectedValue": "12"}]`, with the messages in the language of `Accept-Language` (English or Japanese) |

Also served:

- `GET /api/books/recent`: the books of the `neon-recent` cookie, which
  `GET /api/books/{isbn}` sets;
- `GET /api/orders/{id}`: one order, for its customer and the admins (the
  `Location` of a new order);
- `GET /api/admin/orders/live`: for admins, orders placed and shipped and
  low stock, as server-sent events;
- `GET /supplier/**`: in dev, the supplier stub (chapter 9).

**CSRF in practice:** every response carries the `XSRF-TOKEN` cookie when
the client has none. Send it back in `X-XSRF-TOKEN` with POST, PUT and
DELETE, `/api/login` included. The token changes at login: the login
response removes the cookie, and the next response (such as `GET
/api/me`) brings the new one.

## 1. The application

One annotation on `main` and one generated import are the whole entry
point. The generator scans `lib/` and `bin/`, finds the starters in
`pubspec.yaml`, and writes `bin/spring_gen/main.spring.dart` with `runApplication`.
`lib/src/app.dart` is the `@ComponentScan` of `lib/src/`. The loggers of
the `@Log` classes of `lib/` are in `lib/spring_gen/log.spring.dart`,
which each of their libraries imports
(`import 'package:neon_books_server/spring_gen/log.spring.dart';`).

`pubspec.yaml` lists the starters the server uses (web, security,
RestClient, WebSocket, cache, scheduling) and nothing they bring. The code imports
them, never the packages under them: `spring_core_dart`'s annotations,
`spring_boot_dart` and `spring_web_dart` come through
`package:spring_boot_starter_web/spring_boot_starter_web.dart`,
`spring_security_core` through the security starter, its test helpers
through `package:spring_boot_starter_security/testing.dart`. See
[the packages an application lists](../../docs/packages.md).

| Feature | Where |
|---|---|
| `@SpringBootApplication`, `runApplication(args)` | `bin/main.dart` |
| stereotypes: `@Service`, `@Repository`, `@Component`, `@RestController`, `@Configuration` | `lib/src/catalog/`, `lib/src/orders/`, ... |
| `@Bean`: lazy, an alias, `initMethod`, an inferred destroy method (`close`), a prototype, a call to another `@Bean` method; `@ConditionalOnMissingBean` | `lib/src/shop/shop_config.dart` (`CoverStore`: `lib/src/catalog/cover_store.dart`) |
| a static `@Bean` method | `SecurityConfig.roleHierarchy` |
| one bean name in two profile configurations, the type inferred from the body | `lib/src/orders/mail.dart` |
| constructor injection everywhere; field (`checkout`) and setter (`clock`) injection | `lib/src/orders/order_service.dart` |
| method injection (`@Autowired void configure(...)`), `@Value` with SpEL | `StartupAnnouncement`, `lib/src/shop/startup.dart` |
| a Dart default value kept (`recentLimit`), a primary constructor (`class StockReport(this._stock)`) | `BookController`, `lib/src/stock/restock_job.dart` |
| `List` and `Map` injection in `@Order`, a `@Primary` composite that gets the *other* beans | `lib/src/shop/pricing.dart` |
| an empty `List` when no bean exists (`ChatFilter`) | `lib/src/support/support_endpoint.dart` |
| `@Profile`, `@Fallback`, `@Qualifier` | `lib/src/shop/payments.dart` |
| `ObjectProvider` (a lazy bean on demand), `@Lookup` (a new prototype per call) | `BookController.covers`, `OrderMailer.newReceipt` |
| a `@Lazy` reference to itself, so its own calls go through the proxy (and are cached) | `CatalogService._self`, `lib/src/catalog/catalog_service.dart` |
| `@PostConstruct`, `@PreDestroy`, `SmartLifecycle`, `SmartInitializingSingleton` | `InMemoryBookRepository`, `OrderRepository`, `StockFeed`, `CatalogStatistics` |
| `ApplicationRunner` / `CommandLineRunner` in `@Order` | `SampleData`, `StartupAnnouncement` (`lib/src/shop/startup.dart`) |
| `@Log` (the `log` getter, `topic:`, `fieldName:`) | almost every class |

Try: `dart run bin/main.dart` and read the startup lines (the sample data,
then the announcement). Ctrl+C closes the context: `@PreDestroy` of
`OrderRepository` runs, and the server shuts down gracefully.

Tests: `test/application_test.dart`. More: [`spring_boot_dart`](../../framework/core/spring_boot_dart/README.md),
[the root Guide](../../README.md#declaring-beans).

## 2. Configuration

`lib/resources/` is the classpath; the generator embeds it into the
application.

| Feature | Where |
|---|---|
| `application.properties`, a profile file in `.properties` (dev) and one in YAML (prod) | `lib/resources/application*.{properties,yml}` |
| `spring.profiles.active=dev`, a profile group (`dev` brings `supplier-stub`), a profile expression (`supplier-stub & !prod`) | `application.properties`, `lib/src/supplier/supplier_stub.dart` |
| a second document (`#---`) for every profile but prod (`on-profile=!prod`) | the end of `application.properties` |
| `spring.config.import` with its `-{profile}` variant; `${SUPPLIER_API_KEY:}` from the environment | `lib/resources/config/supplier*.properties` |
| `@ConfigurationProperties` validated at startup (`@Validated`, constraints, a class-level constraint), `Duration` and `DataSize` | `lib/src/shop/shop_properties.dart` |
| maps of nested objects with a `@Valid` cascade | `lib/src/security/users.dart` |
| `@Value` with placeholders and defaults, SpEL, conversion | `CatalogService.pageSize`, `OrderService.shippingDelay`, `StartupAnnouncement.banner` |
| relaxed binding: `NEON_SHOP_NAME=...`, `--neon.shop.max-basket-size=5` | any `neon.*` property |
| `@ConditionalOnProperty`, `@ConditionalOnMissingBean`, `@Conditional` with the application's own `Condition` | `SupportBot`, `ShopConfig.clock`, `SupplierConfigured` + `RestockJob` |
| `@PropertySource` | `SupportBot` (`lib/resources/support/bot.properties`) |
| `resources:` resources (`Resource`), text and binary | `SampleData` (`data/books.json`), `OrderMailer` (`templates/`), `CoverStore` (`covers/`) |
| `messages*.properties` (English, Japanese) through `MessageSource` | `lib/resources/messages/`, `SupportBot`, `ApiErrors`, `OrderMailer` |

Try:

- `NEON_SHOP_NAME="Night Books" dart run bin/main.dart`: the name comes
  from the environment;
- `dart run bin/main.dart --neon.shop.opens-at=22`: the shop would open
  after it closes, so the class-level constraint fails the startup with a
  report;
- `--spring.profiles.active=prod`: no sample data, and no restocking
  without `SUPPLIER_API_KEY`.

Tests: `test/configuration_test.dart`. More: [configuration reference](../../docs/configuration.md),
[`spring_boot_dart`](../../framework/core/spring_boot_dart/README.md#configurationproperties).

## 3. Web

| Feature | Where |
|---|---|
| `@RestController`, `@RequestMapping`, `@GetMapping` ... | `lib/src/catalog/book_controller.dart` and the other `*_controller.dart` |
| path variables, request parameters with defaults, a header (`Last-Event-ID`), a cookie (`neon-recent`) | `BookController`, `StockController` |
| `@RequestBody @Valid`, `ResponseEntity` (201 with `Location`), `@ResponseStatus` | `BookController.add`, `OrderController.place` |
| `ProblemDetail`, `@ExceptionHandler`, `@RestControllerAdvice`, `ResponseStatusException`; validation messages in the request's language | `lib/src/web/api_errors.dart` |
| JSON through the `ObjectMapper`: `spring.json.*`, `@JsonProperty` (`user`), enums with `@JsonValue`, nested immutable classes | `lib/src/catalog/book.dart`, `lib/src/orders/order.dart` |
| files: a `Resource` download with `Range` and `Cache-Control`, a multipart upload (`@RequestPart MultipartFile`) | `BookController.cover`, `BookController.uploadCover` |
| server-sent events: an `EventStream` that replays after `Last-Event-ID`; an `SseEmitter` fed by event listeners | `lib/src/stock/stock_feed.dart`, `lib/src/admin/order_feed.dart` |
| a `OncePerRequestFilter` (a request id, log fields), a `WebFilter` (the access log) | `lib/src/web/request_id_filter.dart` |
| a `HandlerInterceptor` registered by a `WebMvcConfigurer` (`Server-Timing`) | `lib/src/web/web_config.dart` |
| CORS from properties (`neon.cors.*`) | `SecurityConfig.corsConfigurationSource` |
| `HttpSession` (the basket) | `lib/src/orders/basket_service.dart` |
| `server.*`, `spring.web.multipart.*`, graceful shutdown, `spring.mvc.sse.heartbeat-interval` | `application.properties` |

Try:

- `curl -i -H 'Range: bytes=0-15' localhost:8080/api/books/9780441013593/cover`:
  the first 16 bytes of the cover, as a `206`;
- `curl -N localhost:8080/api/stock/events`, then order a book in another
  terminal: the stock change arrives as an event;
- `curl -N -H 'Last-Event-ID: 1' localhost:8080/api/stock/events`: the
  kept events after the one with id 1 are replayed first.

Tests: `test/web_test.dart` (MockMvc), `test/server_integration_test.dart`
(real sockets). More: [`spring_boot_starter_web`](../../framework/starters/spring_boot_starter_web/README.md).

## 4. Security

| Feature | Where |
|---|---|
| two `SecurityFilterChain` instances: the supplier stub (`securityMatcher`, stateless, no CSRF) and the API | `lib/src/security/security_config.dart` |
| request rules on path patterns: the first match decides, and no match is a denial | `SecurityConfig.apiChain` |
| form login at `/api/login` with the application's own success and failure handlers (204 / 401), logout (204), a 401 instead of a login page | `lib/src/security/api_login.dart` |
| CSRF in a cookie for the app (`CookieCsrfTokenRepository.withHttpOnlyFalse()` with `CsrfTokenRequestAttributeHandler`), sent with every response by a filter | `CsrfCookieFilter` |
| users from properties with `{argon2}` hashes, `DelegatingPasswordEncoder`, `UserDetailsService` | `lib/src/security/users.dart`, `tool/hash_password.dart` |
| `@PreAuthorize`, `@PostAuthorize`, `@PostFilter`, `@Secured` | `CatalogService`, `OrderService`, `LogService` |
| `hasPermission` with a `PermissionEvaluator`; a `RoleHierarchy` (ADMIN > USER) | `OrderPermissionEvaluator`, `SecurityConfig.roleHierarchy` |
| authentication events (failed logins logged and counted) | `lib/src/security/login_audit.dart` |
| security headers (with a Content-Security-Policy), the firewall | `SecurityConfig.apiChain`; the starter |
| `Authentication` and `Principal` arguments | `MeController`, `OrderController`, `SupportEndpoint` |
| single sign-on with Keycloak: `oauth2Login()` for the web app, bearer tokens for the native apps (the `sso` profile, below) | `SecurityConfig.ssoChain`, `lib/src/security/sso_config.dart` |

The request rules let any logged-in user send `DELETE
/api/books/{isbn}`; the service's `@PreAuthorize` answers 403 unless the
user is an admin. The app hides the admin screens from other users, but
that is only a convenience: the server checks every call again.

Try the curl session above, then `curl -i localhost:8080/api/books\;x`:
the firewall refuses the `;` with a 400. In prod, replace a password
without touching the files:
`NEON_SECURITY_USERS_ROOT_PASSWORD="$(dart run tool/hash_password.dart s3cret)"`.

Tests: `test/security_test.dart` (with `user()` / `csrf()` of
`package:spring_boot_starter_security/testing.dart`, and `withMockUser`).
More: [`spring_boot_starter_security`](../../framework/starters/spring_boot_starter_security/README.md),
[`spring_security_core`](../../framework/core/spring_security_core/README.md).

### Single sign-on with Keycloak

With the `sso` profile the users log in at Keycloak, the identity
provider of [`../keycloak/`](../keycloak/README.md) (the realm `neon` on
port 8180, with the same `ada` and `root` and their roles), instead of
with this server's form. Nothing else changes: the same request rules,
CSRF, `@PreAuthorize` and order ownership by user name.

| Feature | Where |
|---|---|
| the client registration (`neon-server`, a confidential client with a secret from the environment) and the provider by its `issuer-uri` (OpenID discovery) | `lib/resources/application-sso.properties` |
| a second API chain for the profile: the rules, CSRF and headers shared with the first (`_api`), `oauth2Login()` and `oauth2ResourceServer().jwt()` instead of the form login | `SecurityConfig.ssoChain` |
| after the login, the browser goes to the Flutter web app: `defaultSuccessUrl(app.webUrl, alwaysUse: true)`, configuration only (no open redirect) | `AppProperties` (`neon.app.web-url`), `lib/src/security/sso_config.dart` |
| Keycloak's realm roles (a `roles` claim) as `ROLE_USER`, `ROLE_ADMIN`: a `GrantedAuthoritiesMapper` for the browser's login, `authorities-claim-name=roles` and `authority-prefix=ROLE_` for the bearer tokens; the name is `preferred_username` in both | `KeycloakRolesMapper`, `application-sso.properties` |
| bearer tokens of the native apps: signature, issuer, audience `neon-api` | `spring.security.oauth2.resourceserver.jwt.*` |
| the logout ends the Keycloak session too | `SsoLogoutSuccessHandler` (`lib/src/security/api_login.dart`) |
| `/api/me` for every kind of user (`Authentication`, not `UserDetails`) | `MeController` |
| a bearer token is checked on every request (an event each time): logged at debug level, not as a login | `LoginAudit` |

**Why two ways in.** A web page has no safe place for tokens: any
script injected into it reads what the page holds. So the Flutter web
app never gets them: this server is its backend (BFF), logs it in with
its own secret, keeps the tokens in the session, and the browser holds
only the `HttpOnly` session cookie, which no script can read. A native
app has the platform's secure storage (Keychain, Keystore), so it logs
in itself as a public client (no secret in an app; PKCE instead) in the
system browser, and sends its access token. One chain accepts both. The
reasons in full:
[the roadmap](../../roadmap/spring_boot_starter_oauth2_client.md#which-flow-where-the-security-decision).

**The logout** must end Keycloak's session too, or the next "Sign in
with Keycloak" passes without a password. Spring's
`OidcClientInitiatedLogoutSuccessHandler` redirects the browser to
Keycloak's logout page, but the app logs out with `fetch`, which cannot
follow a redirect to another origin. So `SsoLogoutSuccessHandler`
answers `200 {"logoutUrl": "..."}` (Keycloak's `end_session_endpoint`
with the ID token and the web app as `post_logout_redirect_uri`), and the
app navigates there. Native apps end their Keycloak session themselves.

Both answers are the contract of the Flutter starter's web login
(`ServerOAuth2LoginService` of `spring_boot_starter_flutter_security`,
server mode): it posts the logout with the CSRF token and follows
`logoutUrl`, and at startup it asks `/api/me` who holds the session, a
user built from `name`, `authorities` and, after a Keycloak login,
`registrationId` (`MeController`).

Try it, with Keycloak running (`../keycloak/README.md`):

```bash
dart run bin/main.dart --spring.profiles.active=dev,sso
# A browser: http://localhost:8080/oauth2/authorization/keycloak, log in
# as root / root-secret, and Keycloak sends you to http://localhost:5050/
# (the Flutter web app: example/flutter_guide, `flutter run -d chrome
# --dart-define=SPRING_PROFILES_ACTIVE=sso`, port 5050 from its
# spring.flutter.web.dev-server.port).
curl -i localhost:8080/api/me                    # 401: no form login, no token
curl -i localhost:8080/api/me -H 'Authorization: Bearer x'  # 401: not Keycloak's
```

The native apps (`flutter run --dart-define=SPRING_PROFILES_ACTIVE=sso`)
get their tokens from Keycloak themselves: the Flutter guide's chapter 7.

The secret of `neon-server` in `application-sso.properties` is the
development value of the realm file, public on purpose; any real
Keycloak gets its own, through `NEON_KEYCLOAK_SECRET`. Without the
profile the server runs as before, Keycloak or not.

Tests: `test/sso_test.dart` plays Keycloak with a `MockHttpTransport`
(its metadata, token and user-info endpoints): the login's redirect
(state, nonce, PKCE), the callback and the redirect to the web app, the
roles from Keycloak, CSRF after the login, the logout's URL, bearer
tokens for root and ada.

## 5. WebSocket

The support chat is a `@WebSocketEndpoint` (`@OnOpen`, `@OnMessage`,
`@OnClose`, `@OnError`) on the web server's port. The handshake goes
through the security chain with the session cookie, so the methods get
the user (`Principal`).

- What customers write goes to every admin in the chat
  (`WebSocketSessionRegistry`).
- Admins answer one customer with `@ada text`.
- The bot answers at once, in Japanese with `Accept-Language: ja`.
- A shipped order is announced in the customer's chat.

**In code.** The same chat without the annotations is Spring's
lower-level style: a `WebSocketHandler` object, registered for a path by
a `WebSocketConfigurer` bean. Use it when you port Spring code, when one
handler serves several paths, or when the handshake needs a
`HandshakeInterceptor`.

```dart
@Configuration()
class SupportSocketConfig implements WebSocketConfigurer {
  SupportSocketConfig(this._mapper);

  final ObjectMapper _mapper;

  @override
  void registerWebSocketHandlers(WebSocketHandlerRegistry registry) => registry
      .addHandler(SupportHandler(_mapper), ['/ws/support'])
      .setAllowedOriginPatterns(['http://localhost:[*]', 'http://127.0.0.1:[*]']);
}

@Log()
final class SupportHandler extends TextWebSocketHandler {
  SupportHandler(this._mapper);

  final ObjectMapper _mapper;

  @override
  void afterConnectionEstablished(ServerWebSocketSession session) =>
      log.info('${session.principal?.name ?? 'guest'} joined the support chat');

  @override
  void handleTextMessage(ServerWebSocketSession session, String message) {
    final text = _mapper.readValue<ChatMessage>(message).text;
    session.sendJson(
      ChatMessage(from: 'shop', text: 'We read: $text', at: DateTime.now()),
    );
  }
}
```

The handler parses the JSON itself (`@OnMessage` binds it for you), and
its methods take only the session: the user is `session.principal`.

Files: `lib/src/support/`. Tests: `test/websocket_test.dart`
(`MockMvc.webSocket`), `test/server_integration_test.dart` (a real
socket with the session cookie). More:
[`spring_boot_starter_websocket`](../../framework/starters/spring_boot_starter_websocket/README.md#server-endpoints).

## 6. Events and AOP

| Feature | Where |
|---|---|
| a payload event (`OrderPlaced`), an `ApplicationEvent` (`OrderShipped`) | `lib/src/orders/order.dart`, `OrderService` |
| `@EventListener` with `@Order` and a `condition`, `@Async`, a returned event (`LowStock`), `classes:` | `StockService`, `lib/src/orders/order_listeners.dart`, `ServerAnnouncer` |
| an `ApplicationListener` bean | `ShippingNotifier` |
| Spring Boot and web server events (`ApplicationReadyEvent`, `WebServerInitializedEvent`) | `ServerAnnouncer` |
| `@Aspect` with a named `@Pointcut`, `within()` and `bean()`, `@Before` with `args()`, `@AfterReturning`, `@AfterThrowing`, `@After` (on the HTTP service clients), `@Around` for `@Timed`; the order of aspects | `lib/src/aop/aspects.dart` |
| a `PointcutAdvisor` bean with a `MethodInterceptor` | `lib/src/aop/handler_metrics.dart` |

`@EventListener(condition:)` takes a function here, not a SpEL string:
without reflection, a string could not be evaluated on the event.

**Events in code.** Publishing is code already: `OrderService` calls
`publishEvent` on the injected `ApplicationEventPublisher` (the context
has the same method). A listener can be added in code too, for code that
is not a bean: a test, a tool, a Flutter widget. `addListener` returns a
registration to remove; `order` plays the part of `@Order`, and the
condition is an `if`:

```dart
const log = SpringLog('neon.events');

@SpringBootApplication()
void main(List<String> args) {
  final context = runApplication(args);
  // VipDesk.onVipOrder without the bean; remove() on the returned
  // registration stops it.
  context.addListener<OrderPlaced>((placed) {
    if (isVipOrder(placed)) {
      log.info('VIP order ${placed.order.id} of ${placed.order.customer}');
    }
  }, order: 2);
}
```

`context.addApplicationListener(ApplicationListenerAdapter.of<OrderShipped>(...))`
adds the same as an object, which `removeApplicationListener` takes
back, and `ApplicationListenerAdapter.forListener(listener)` wraps an
`ApplicationListener` object that is not a bean. The events published
before any bean exists (`ApplicationStartingEvent`,
`ApplicationEnvironmentPreparedEvent`) reach only listeners of the
application itself:
`(springApplication..addListener<ApplicationStartingEvent>(...)).run(args)`.
`@Async` in code is a call to the `TaskExecutor` bean:
`executor.execute(() => mail.send(order.customer, subject, body))`. The tests of
`test/events_aop_test.dart` listen this way.

**Aspects in code.** An advisor bean is an aspect written in code: a
`MethodInterceptor` (the advice) and a pointcut that says where it runs.
`handler_metrics.dart` counts the controllers' calls that way. The
`@Timed` aspect, written as one:

```dart
@Log(topic: 'neon.timing')
final class TimingInterceptor implements MethodInterceptor {
  @override
  Object? invoke(MethodInvocation invocation) {
    final watch = Stopwatch()..start();
    void done() => log.debug(
      '${invocation.signature.name} took ${watch.elapsedMicroseconds / 1000} ms',
    );
    final result = invocation.proceed();
    if (result is Future<Object?>) {
      return result.whenComplete(done);
    }
    done();
    return result;
  }
}

@Configuration()
class TimingConfig {
  @Bean()
  PointcutAdvisor timingAdvisor() => DefaultPointcutAdvisor(
    const AnnotationMatchingPointcut<Timed>(),
    TimingInterceptor(),
    order: 2,
  );
}
```

Use it for advice built from values known only in code, or for a
library that must not declare an aspect. The build reads the pointcut
from the `@Bean` method's body (`ExpressionPointcut('...')`,
`AnnotationMatchingPointcut<A>()`), as it reads an aspect's, so it keeps
the proxies the advisor needs; a pointcut it cannot read keeps every
proxy. For advice on one object, for one caller only,
`ProxyFactory.forBean(context.beanFactory, name)` makes an extra proxy
of a bean (`addAdvice`, `addAdvisor`, `getProxy()`). It needs the build
option `aop_prune: false`, and refuses a bean that is its own proxy (a
subclass proxy, such as `CatalogService` here).

Tests: `test/events_aop_test.dart`. More: [the root Guide](../../README.md#events),
[AOP](../../README.md#aop).

## 7. Data access

There is no database package yet. The repositories are in-memory beans
behind interfaces (`BookRepository`, `OrderRepository`), where Spring Data
repositories would be. `@Transactional` does not exist, and is not
imitated here.

Files: `lib/src/catalog/book_repository.dart`,
`lib/src/orders/order_repository.dart`. Tests:
`test/data_access_test.dart` (another implementation swapped in with
`BeanOverride`).

## 8. Cache and scheduling

| Feature | Where |
|---|---|
| `@Cacheable` with SpEL keys and `unless`, `@CachePut`, `@CacheEvict` (`@Caching`) | `lib/src/catalog/catalog_service.dart` |
| `@Cacheable` on an HTTP service client method (asynchronous: the value is cached, not the `Future`) | `SupplierOffers.offer` |
| `spring.cache.simple.*`: size and time limits, per cache | `application.properties` |
| `@Scheduled` with a fixed delay and an initial delay from properties, and a cron | `lib/src/stock/restock_job.dart` |
| a `TaskScheduler` in code (an order ships after `neon.orders.shipping-delay`) | `OrderService.place` |

Try: `dart run bin/main.dart` and watch the restock job run after 10 s
(`neon.stock.restock-initial-delay`), then every 20 s in dev.

**Caches in code.** The `spring.cache.simple.*` lines configure the
starter's `InMemoryCacheManager`. A `CacheManager` bean of the
application's own replaces it, and the properties then no longer apply.
Use it when the caches' names or limits come from code, or for a store of
your own (the starter's README shows one):

```dart
@Configuration()
class CacheSetup {
  @Bean()
  CacheManager cacheManager() => InMemoryCacheManager(
    defaultSpec: const CacheSpec(timeToLive: Duration(minutes: 10), maxSize: 500),
    specs: {
      'catalog': const CacheSpec(timeToLive: Duration(minutes: 1), maxSize: 500),
      'supplier-offers': const CacheSpec(timeToLive: Duration(minutes: 5), maxSize: 500),
    },
  );
}
```

`@Cacheable` and `@CacheEvict` are calls on a `Cache`, which code can
make itself when the key, or whether to cache at all, is known only
while the method runs. `CatalogService.search` without the annotation:

```dart
BookPage search(String query, int page) {
  final cache = _caches.getCache('catalog')!; // _caches: the CacheManager bean
  final key = '$query|$page';
  final hit = cache.get(key);
  if (hit != null) {
    return hit.value! as BookPage;
  }
  final result = _search(query, page); // the method's body as it is today
  cache.put(key, result);
  return result;
}
```

`cache.evict(key)` and `cache.clear()` are `@CacheEvict` and
`@CacheEvict(allEntries: true)`.

**Schedules in code.** `@Scheduled` is a call to the `TaskScheduler`
bean, the one `OrderService` uses. The two jobs scheduled in code, for a
schedule decided at run time or a task to cancel (each call returns a
`ScheduledTask`):

```dart
@Component()
class StockSchedules implements ApplicationRunner {
  StockSchedules(this._scheduler, this._restock, this._report);

  final TaskScheduler _scheduler;
  final RestockJob _restock;
  final StockReport _report;

  @override
  void run(ApplicationArguments args) {
    _scheduler.scheduleWithFixedDelay(
      _restock.restockLowStock,
      const Duration(seconds: 30),
      initialDelay: const Duration(seconds: 10),
      name: 'restock',
    );
    _scheduler.schedule(
      _report.dailyReport,
      CronTrigger('0 0 6 * * *'),
      name: 'stock report',
    );
  }
}
```

Tests: `test/cache_scheduling_test.dart`. More:
[`spring_boot_starter_cache`](../../framework/starters/spring_boot_starter_cache/README.md),
[`spring_boot_starter_scheduling`](../../framework/starters/spring_boot_starter_scheduling/README.md).

## 9. HTTP service clients

The supplier is another service, called through two HTTP service
interfaces (`@HttpExchange`), which `@ImportHttpServices` puts into the
`supplier` group; the generator writes their `RestClient` calls:

- **offers:** a path variable, a query parameter, `@Cacheable`, and an
  `HttpClientErrorException` (404) for unknown books;
- **deliveries:** a POST answered with a `ResponseEntity`, a header from a
  placeholder, and `@Retryable` when the supplier cannot be reached
  (`spring.resilience.enabled=true`).

```dart
@HttpExchange('/offers')
abstract interface class SupplierOffers {
  @GetExchange('/{isbn}')
  @Cacheable('supplier-offers', key: "#isbn + '*' + #copies")
  Future<Offer> offer(
    @PathVariable() String isbn,
    @RequestParam('copies') int copies,
  );
}

@Configuration()
@ImportHttpServices(
  group: 'supplier',
  types: [SupplierOffers, SupplierDeliveries],
)
class SupplierClientConfig { ... }
```

`spring.http.serviceclient.supplier.*` sets the group's base URL and
timeouts; a `RestClientHttpServiceGroupConfigurer` bean puts an
interceptor on the group's `RestClient` that adds the API key. The
group's base URL is the one address the HTTP transport may call: every
other one is denied until listed in `spring.http.clients.allowed-addresses`.
When the supplier is down, the restock job logs it and tries again on its
next run. In dev the supplier is a stub controller of this same server,
under `/supplier/**`, so everything runs without internet.

**In code.** The generator writes plain `RestClient` calls for the two
interfaces. Written by hand, with the group's client (its base URL,
timeouts and the interceptor of `SupplierClientConfig` stay), and a
`RetryTemplate` for `@Retryable`:

```dart
@Service()
class SupplierCalls {
  SupplierCalls(
    HttpServiceGroups groups,
    @Value(r'${neon.shop.name}') this._shop,
  ) : _supplier = groups.restClient('supplier');

  final RestClient _supplier;
  final String _shop;
  final _retry = RetryTemplate(
    retryPolicy: RetryPolicy.builder()
        .maxRetries(2)
        .delay(const Duration(milliseconds: 100))
        .include<ResourceAccessException>()
        .build(),
  );

  Future<Offer> offer(String isbn, int copies) => _supplier
      .get()
      .uri('/offers/{isbn}?copies={copies}', [isbn, copies])
      .retrieve()
      .body<Offer>();

  Future<ResponseEntity<Delivery>> order(DeliveryRequest request) =>
      _retry.invoke(
        () => _supplier
            .post()
            .uri('/deliveries')
            .header('X-Shop', _shop)
            .body(request)
            .retrieve()
            .toEntity<Delivery>(),
      );
}
```

Use it for a call the interface cannot say: a URL built at run time, a
status handled with `onStatus`, a body read with `exchange`. `invoke`
throws the last failure itself when the retries run out, as
`@Retryable` does. A cached call in code is a `Cache`, as in chapter 8.

Outside the application, in a tool or a script,
`RestClient.create(baseUrl)` and `RestClient.builder()` make a client
with defaults of their own: a transport that calls only the base URL's
host, a plain `ObjectMapper`, no customizers.

```dart
const log = SpringLog('neon.tools');

Future<void> main() async {
  final supplier = RestClient.create('http://localhost:8080/supplier');
  final offer = await supplier
      .get()
      .uri('/offers/{isbn}?copies={copies}', ['9780441013593', 4])
      .header('X-Api-Key', 'dev-key')
      .retrieve()
      .body<String>();
  log.info(offer);
}
```

Inside the application, take the group's client or inject a
`RestClientBuilder` (a new builder per injection), which has the
configured transport and its allowed addresses, the application's
`ObjectMapper` and the `RestClientCustomizer` beans.

Files: `lib/src/supplier/`, and the job that uses them,
`lib/src/stock/restock_job.dart`. Tests: `test/supplier_test.dart`
(`MockHttpTransport`). More:
[`spring_boot_starter_restclient`](../../framework/starters/spring_boot_starter_restclient/README.md#http-service-clients).
The client side of server-sent events (`EventStream<T>`) and the
declarative `@WebSocketClient` are in the [Flutter guide](../flutter_guide/README.md).

## 10. Validation and SpEL

| Feature | Where |
|---|---|
| constraints on request bodies (`NewBook`, `QuantityRequest`) and on `@ConfigurationProperties` | `lib/src/catalog/book.dart`, `lib/src/orders/order.dart`, `lib/src/shop/shop_properties.dart` |
| a class-level constraint | `ValidOpeningHours` |
| groups (`Catalogued`: what the supplier's books must have) | `NewBook`, `lib/src/advanced/import_batch.dart` |
| messages by Spring's codes (`NotBlank.newBook.title`), in English and Japanese | `lib/resources/messages/` |
| SpEL in `@Value`, in `@PreAuthorize` / `@PostFilter` / `@PostAuthorize`, and in cache keys | `StartupAnnouncement`, `OrderService`, `CatalogService` |

Tests: `test/validation_spel_test.dart`, and the 400s of `test/web_test.dart`.
More: [the root Guide](../../README.md#validation-and-data-binding),
[SpEL](../../README.md#spel).

## 11. Logging

| Feature | Where |
|---|---|
| `logging.level.*`, a log group (`shop`), the console pattern | `application.properties` |
| a log file in prod (`logging.file.name`, rollover) | `application-prod.yml` |
| fields on every line of a request or an order (`SpringLog.withFields`) | `RequestIdFilter`, `OrderService.place` |
| the `LogBuffer` behind `/api/admin/logs` (filters by level, logger and text) | `lib/src/admin/log_service.dart` |

Try: `LOGGING_LEVEL_WEB_CLIENT=info dart run bin/main.dart` (no request log);
`curl -b $J 'localhost:8080/api/admin/logs?level=warn'` when logged in as
root.

Tests: `test/logging_test.dart`. More:
[`spring_boot_starter_logging`](../../framework/starters/spring_boot_starter_logging/README.md).

## 12. Testing

| Feature | Where |
|---|---|
| `springBootTest` with the `test` profile (`test/resources/application-test.properties`) | `test/support/app.dart`, every test |
| `@SpringBootTest` test classes (`@ActiveProfiles`, `@TestEnvironment`, `@TestBean`, `@Autowired`, `@Value`, `@CapturedOutput`, `@Nested`, `@Tag`) | `test/shop_class_test.dart` |
| the order in which a test class's annotations run (`@BeforeAll`, `@DynamicPropertySource`, `@ContextInitializer`, `@TestPropertySource`, `@DirtiesContext`, `@Disabled`, `@TestOptions`) | `test/lifecycle_class_test.dart` |
| `MockMvc` with `user()` / `csrf()`, and a client that keeps cookies as the app does | `test/web_test.dart`, `test/security_test.dart`, `ApiClient` |
| `webEnvironment: randomPort` over real sockets (tag `integration`) | `test/server_integration_test.dart` |
| `BeanOverride` | `test/supplier_test.dart`, `test/cache_scheduling_test.dart`, `test/data_access_test.dart` |
| `ApplicationContextRunner` | `test/configuration_test.dart` |
| `captureLogs` | `test/events_aop_test.dart`, `test/security_test.dart` |
| `MockHttpTransport` for HTTP service clients | `test/supplier_test.dart` |
| `MockMvc.webSocket` | `test/websocket_test.dart` |

More: [`spring_boot_starter_test`](../../framework/starters/spring_boot_starter_test/README.md),
[docs/testing.md](../../docs/testing.md).

## 13. Advanced

Extension points that a bookstore does not need every day, in
`lib/src/advanced/`. Their beans carry `@AdvancedTour()`, a subclass of
`@Profile` for the `advanced` profile, which the server never activates.
`bin/advanced.dart` starts the application's beans with that profile and
without the web server, and logs what each one did.

| Feature | Where |
|---|---|
| a `BeanPostProcessor` (initialization times) | `bean_init_timer.dart` |
| a `BeanFactoryPostProcessor` registering a custom scope; a scoped bean through `ObjectProvider` | `import_batch.dart` |
| a registry post-processor with a hand-written `BeanDefinition` | `alarm_registrar.dart` |
| every lifecycle callback in order (the Aware interfaces, `InitializingBean`, `DisposableBean`, init and destroy methods), a `DestructionAwareBeanPostProcessor`, `stop()` / `start()` | `lifecycle_probe.dart` |
| `@Configurable` + `autowireBean` | `stock_report_printer.dart` |
| parent and child contexts, the startup failure report (a missing bean, a cycle), `SpelExpressionParser` and `SimpleEvaluationContext`, `DataBinder` and `BeanWrapper` | `demos.dart` |

Try: `dart run bin/advanced.dart`. Tests: `test/advanced_test.dart`.

## 14. Release builds

`tool/release_check.dart` starts the whole application compiled to
minified JavaScript, and checks what depends on generated metadata rather
than on names: the sample data read by the `ObjectMapper`, `@Cacheable`,
`@PreAuthorize`, the `@Timed` advice, the `@Scheduled` methods, a JSON
round trip with `@JsonValue` enums and `@JsonProperty`, messages, and
SpEL's arithmetic.

```bash
dart compile js -O4 -o /tmp/release_check.js tool/release_check.dart
node -e 'globalThis.self = globalThis; require("/tmp/release_check.js")'
```

Code that needs `dart:io` (creating the covers' directory) sits behind a
conditional import (`lib/src/catalog/directories.dart`), as the
framework's own packages do it.
