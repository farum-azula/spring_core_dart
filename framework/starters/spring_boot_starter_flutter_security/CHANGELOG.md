## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Changed:** the repository is now `farum-azula/spring_dart`; the package's `repository` and the links of its README point there. Nothing in the code changed.

## 0.12.4

- No changes of its own; released with the family version 0.12.4.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- No changes of its own; released with the family version 0.12.2.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- **Added:** a screen's `@PreAuthorize` runs the compiled form the build writes for it, and `RouteSecurity.preAuthorize(expression, compiled:)` takes one in Dart configuration; when it throws or gives no `bool` (a `Future`), the text is interpreted, and the interpreter's answer is final, so a compiled and an interpreted guard decide alike.
- **Breaking:** `OAuth2LoginService.login` completes with an `OAuth2LoginResult`, a sealed class of two: an `OAuth2LoginCompleted` with the user's authentication (a phone or a desktop), or an `OAuth2LoginRedirected` when the page left for the login (a browser: the server's login, or the provider's page in spa mode), where it completed with the authentication or with `null`; a `switch` over it covers both, or does not compile. `NativeOAuth2LoginService.login` gives an `OAuth2LoginCompleted<OAuth2AuthenticationToken>`, `ServerOAuth2LoginService.login` and `SpaOAuth2LoginService.login` an `OAuth2LoginRedirected`. `OAuth2LoginButton` and the providers' buttons call `onSuccess` with the user only once they are logged in (a `ValueChanged<Authentication>`), where they called it with `null` when the page left for the login; a `login:` action returns an `OAuth2LoginResult`.
- The web login in server mode reads the user endpoint's answer and the logout's `logoutUrl` strictly in their charset: a user whose JSON is not valid UTF-8 is nobody restored (logged with the size and the place, never the answer), and such a logout answer sends the page to no provider, where the name or the URL got replacement characters.
- **Breaking:** `LoginForm.authenticate` returns a `LoginFormResult`, a sealed class of two: a `LoginFormCompleted` with the user's authentication, or a `LoginFormPending` when no error happened but nobody is logged in yet (a sign-up that waits for the email's confirmation), where it returned the authentication or `null`; a `switch` over it covers both, or does not compile. `LoginForm` calls `onSuccess` with the user only once they are logged in (a `ValueChanged<Authentication>`), where it called it with `null` after a login that logged nobody in; a pending login leaves the form ready again, with no `onSuccess`, no `onError` and no error shown.
- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).
- **Breaking:** the Windows store (DPAPI) deletes a file that does not decrypt only when the error code of `CryptUnprotectData` says it never can, by anyone: damaged, or sealed for another key (`ERROR_INVALID_DATA`, `ERROR_INVALID_PARAMETER`, their HRESULT forms, `NTE_BAD_DATA`); it is deleted with a warning and reads as missing. On any other code the file is kept and `read` throws a `PlatformSecretStoreException` (`dpapi`) naming the Windows error code, never the value, where every failure deleted the file and read as missing: `NTE_BAD_KEY_STATE` (a master key Windows cannot decrypt now: a local user's password reset by an administrator, readable again once it is set back, a domain controller out of reach, and also a file of another user or computer), a profile not loaded yet (`ERROR_FILE_NOT_FOUND`), low memory, an unknown code. A value Windows can decrypt later is never lost, and no caller takes it for missing and writes a new one over it; writing the key replaces a file that never decrypts (a login does), deleting it removes it (a logout deletes an unreadable login record unread). The codes, and the Microsoft documentation behind them, are listed in the store's source (`windows_dpapi_secret_store.dart`).
- **Breaking:** `NativeOAuth2LoginService.restore()` returns `null` with a warning, and removes nothing, when the secret store cannot give the login record, the tokens or the DPoP key a refresh needs now (it throws: a keyring locked on Linux, a file Windows cannot decrypt now), where the store's exception failed `restore()`; the next start reads them again. A login no longer fails when the record of the last login cannot be read now: the new record replaces it, with a warning. A login of a registration that uses DPoP loads the key before the user goes to the provider (`PlatformDPoPKey.loadOrReplace()`, new): a desktop key the store cannot give (a profile moved to another Windows computer) is deleted and a new one made, with a warning naming the store's error (the Windows error code, never the key), so the login works again; proofs, refreshes and `restore()` never replace it. `logout()` deletes a login record the store cannot read unread, with the stored tokens and the DPoP key, so the login does not come back at the next start, and logs a warning saying that what needs the record is skipped (the tokens are not revoked at the provider, the provider's session is not ended), where it rethrew the store's exception and kept the record.
- `SecretStoreDPoPKey` logs a warning when the store cannot read the stored key now; the key is kept, never replaced except by a login, and the next proof reads it again. The Windows store's `PlatformSecretStoreException` reads `CryptUnprotectData failed (Windows error <code>)`. The documentation of `PlatformSecretStore.read`, `SecretTemplate.read`, `PlatformDPoPKey.load` and `SecretStoreOAuth2AuthorizedClientService` says that such a value stays and the call fails with the store's exception.

## 0.11.2

- Docs: the README's JSON examples are pretty-printed.

## 0.11.1

- **Breaking:** `NativeOAuth2LoginService` and `SpaOAuth2LoginService` verify the ID token's signature with the provider's JWK Set by default (a `JwkSetOidcIdTokenDecoder`; the package's beans take the OAuth2 client's `oidcIdTokenDecoder`, which does the same), as Spring's `OidcIdTokenDecoderFactory`; they trusted the token endpoint's TLS before. In a browser (`spa` mode) the provider's JWK Set endpoint must allow the app's origin.
- **Breaking:** the OAuth 2.0 logins' authentication has `FACTOR_AUTHORIZATION_CODE` (a `FactorGrantedAuthority` issued at the login), as Spring Security 7's `oauth2Login()`; `NativeOAuth2LoginService.restore()` brings it back with the time of the login (the login record keeps it; records written before keep none).
- The renamed OAuth2 token response clients (`RestClient*TokenResponseClient`, see spring_boot_starter_oauth2_client).

## 0.11.0

- **Security:** `webServerAllowedAddresses` allows the app's server on its port only (`http://localhost:5050` opens `localhost:5050`), where it allowed every port of its host. The documentation says that a browser checks the host and the port of a URL.

## 0.10.1

- **Breaking: no Feign.** The package no longer depends on `spring_boot_starter_feign`: Spring Cloud OpenFeign is feature-complete and Spring points to its HTTP service clients, so the family no longer supports Feign. An app declares its APIs as HTTP service interfaces (`@HttpExchange`, `@ClientRegistrationId` for the access token) or calls them with a `RestClient`, both re-exported through the OAuth2 client and the RestClient starter.
- In a browser logged in by its server (`spring.flutter.security.web.mode=server`), the `httpTransport` bean (the CSRF token, the server's cookies) is the transport of every `RestClient` and HTTP service of the app; the module comes before the RestClient starter's, whose transport backs off. **Security:** it now calls only the addresses of that starter's allow list (`spring.http.clients.allowed-addresses`; in a browser the hosts of the URLs), which `webServerAllowedAddresses` opens to the app's server, and takes its connect timeout from `spring.http.clients.connect-timeout`. `ServerCredentialsHttpTransport.forPage` takes `allowedAddresses`.
- `OAuth2TokenRevocationClient` and `ServerOAuth2LoginService` send their requests with a `RestClient` on the transport they are given; their exceptions and results stay. A revocation endpoint that cannot be reached is an `OAuth2AuthorizationException` whose cause is the `RestClient`'s `ResourceAccessException`.

## 0.10.0

- **Security:** `CsrfCookieHttpTransport` keeps the request's `sensitiveHeaders`. It lost them, so with a custom `headerName` a browser could carry a Feign client's `sensitive-headers` through a redirect to another origin.

## 0.9.0

- Its code names the introspection classes by their new names (`Introspector`, `Introspection`, `IntrospectedProperty`, `IntrospectedMethod`, `IntrospectedConstructor`, `IntrospectedParameter`; spring_core_dart's renames); nothing changes for its users.

## 0.8.4

- No changes of its own; released with the family version 0.8.4.

## 0.8.3

- No changes of its own; released with the family version 0.8.3.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- No changes of its own; released with the family version 0.8.1.

## 0.8.0

- **Breaking: Flutter 3.50 and no design library.** `LoginForm` and `OAuth2LoginButton` import neither Material nor Cupertino. In an app of type `material` or `cupertino` they are drawn by the controls of the app's design starter (`DesignControls` of `spring_boot_starter_flutter`) and look as before; so do they below a `MaterialApp` or `CupertinoApp` the app builds itself, when the application has that design's starter. In an app without a design library they are the plain widgets, as before. `LoginDesign` is `app` (the controls of the app's design library) or `widgets`; `LoginDesign.material` and `LoginDesign.cupertino` are gone. Requires Flutter 3.50.
- The Android part builds with the Android Gradle Plugin 9.3.1, the version of Flutter 3.50's template (Flutter 3.50 refuses an app on less than 9.1.1); its Kotlin is compiled by the plugin's built-in Kotlin support. An app on Flutter 3.50 needs AGP 9.1.1 or later anyway; Flutter recommends Gradle 9.5.0.
- `SecretStore`, `InMemorySecretStore`, `AuthorizationWindow` and `AuthorizationCancelledException` moved to `spring_security_core` (no Flutter code in them); this package's import still exports them, so applications change nothing.

## 0.7.4

- No changes of its own; released with the family version 0.7.4.

## 0.7.3

- No changes of its own; released with the family version 0.7.3.

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- The package's page on pub.dev links its documentation, [farum-azula.org](https://farum-azula.org) (`documentation` in `pubspec.yaml`).

## 0.7.1

- **Breaking:** the Feign starter no longer comes through this import (the OAuth2 client stopped re-exporting it): an app with Feign clients lists `spring_boot_starter_feign` and imports it. The package itself now depends on it directly (the web app's transport reads the Feign clients' connect timeout).
- `package:spring_boot_starter_flutter_security/testing.dart`: re-exports `spring_security_core`'s test helpers (`withMockUser`, `withAuthentication`, `withAnonymousUser`), so an app's tests need no other dependency.
- Guards of the routes of `spring_boot_starter_flutter_navigation`, which this package now brings and re-exports: `@PreAuthorize` on a screen and `RouteSecurity.preAuthorize(...)` among the filters of routes in Dart configuration, evaluated by the application's `MethodSecurityExpressionHandler` (the `routeSecurity` bean, a `RouteAuthorizationFilter`). Nobody logged in goes to `spring.flutter.navigation.login` and, after the next login however it happens, back to the address kept in `RouteRequestCache` (Spring's `RequestCache`); a logged-in user the expression is `false` for gets the route's error screen (`AccessDeniedException`); a logout opens the screen on top again through the guards (`RouteSecurityNavigator`). On the device this hides screens; the server still checks every request.

## 0.7.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.7.0.

## 0.6.3

### Changes

- The editor metadata of `spring.flutter.security.*` is made from code: the new `FlutterSecurityProperties` (`application-id`, `ephemeral-session`) and `FlutterWebSecurityProperties` (the `mode` values come from `WebLoginMode`); the hand-written `spring_metadata_additional.json` is gone. Both are bound by the Binder (`lib/src/properties/`, module `flutterSecurityConfigBeans`) and no key is read as a string any more: the `bind` factories and `rawMode` are gone, and `FlutterSecurityProperties.web` with them. `FlutterWebSecurityProperties` is a `@Profile(['web'])` bean, so a bad `spring.flutter.security.web.*` value stops an app in a browser only, never one on a phone. Keys and defaults are unchanged; a bad value fails the start with the standard `Binding to target properties under '...' failed` report (a `ConfigurationPropertiesBindException`, not an `ArgumentError`), same texts for the URL and endpoint checks. Values are not trimmed any more and a blank endpoint is an error (it used to be the default); a blank `server-url` is still "not set".
- Windows: the first move of the 0.4.x secret files tries the files that are in use in rounds, each one once per round, so the one-second budget is shared by all of them; a busy file listed first can no longer use it up and leave another (the login token) behind until the next start.
- macOS: the legacy login keychain is asked without a prompt through an `LAContext` with `interactionNotAllowed` instead of the deprecated `kSecUseAuthenticationUIFail`; same behaviour, no deprecation warning in the app's build.

## 0.6.2

- No changes of its own; released with the family version 0.6.2.

## 0.6.1

- No changes of its own; released with the family version 0.6.1.

## 0.6.0

- Data starter (#17)

## 0.5.0

### Breaking

- Linux: while the keyring is locked, a call that needs a value throws a `PlatformSecretStoreException` (`libsecret_locked`) instead of reading as "no value" or doing nothing: `read` of a stored key and `write` when the unlock prompt is dismissed, `delete` and `deleteAll` when there is a value to delete (a logout kept the tokens).
- Windows and Linux: the app's values are kept under an application id, `spring.flutter.security.application-id` when set, else the app's own (`<CompanyName>\<ProductName>` of `Runner.rc` on Windows, the GTK `APPLICATION_ID` on Linux), else the executable's name (a blank id counts as unset); on Windows in `%LOCALAPPDATA%\spring_secret_store\<app id>`. The values 0.4.x kept under the executable's name (on Windows in `%LOCALAPPDATA%\<executable>\spring_secret_store`) are moved there once, at the first call after the update, and the old place is never searched again, so another app of the same executable name no longer mixes its values in.
- iOS: a reinstalled app starts logged out. Keychain items outlive the app, so at the first start after a reinstall (found by an install id kept in a file of the app's container) the secret store's values and the DPoP key are removed; an update or cleared preferences keep them.

### Changes

- The plugin declares `dartFileName` for its desktop class (APK, iOS and macOS builds of an app using the plugin failed).
- Web server mode with the server on another origin: `ServerCredentialsHttpTransport` sends the cookies only with the requests to the server's origin, so a public API answering `Access-Control-Allow-Origin: *` keeps working and never sees them; an app with its own transport builds one with `ServerCredentialsHttpTransport.forPage(page: ..., server: ...)`.
- Android: a login whose window is destroyed (a `singleTask` main activity, a `CLEAR_TOP` intent) ends as cancelled instead of staying busy until the app restarts; a hot restart cancels a login the old code left running, and a window's answer reaches only its own login.
- Android's redirect activity and the Windows and Linux loopback server end the login only for the redirect carrying its `state`: another site sending the browser to the redirect URI no longer ends a running login (the loopback answers 400 and keeps waiting).
- Android's redirect matcher no longer takes an opaque redirect URI (`books.neon.app:callback`, which no link can match) or an authority that is no valid host as a match.
- `restore()` brings the user back with the authorities of their login, those an application's own `OAuth2UserService` added included (kept in the login record); the `SCOPE_` ones follow the current access token.
- A login record of a registration removed from the configuration, or one that cannot be read, is removed with its tokens.
- `logout()` clears the context and publishes the `LogoutSuccessEvent` even when the store cannot delete the stored login, then throws the store's error.
- The stored tokens of two registrations can no longer share a key (`a.b` + `c` and `a` + `b.c`); tokens stored by 0.4.x are read and moved to the new key.
- The loopback window keeps a redirect URI's `localhost` (or `[::1]`) for providers that want it exact, listening on 127.0.0.1 and ::1 with the same port.
- spa mode: every login, the silent one too, makes a new WebCrypto DPoP key, and a key read back from IndexedDB is used only while it still is a non-extractable P-256 signing key.
- Windows: keys longer than 64 bytes are stored under their SHA-256, each file is written under a unique temporary name, and the 0.4.x move never fails a call: a file in use or read-only is tried again at later starts, and a value deleted meanwhile never comes back.
- `SecretTemplate` gives its errors in the returned `Future` (it threw some synchronously).
- Every bean decides "a browser" the same way (the `web` profile), so no platform bean exists next to the web's.
- The iOS and macOS privacy manifest states that the plugin uses no "required reason" API (the install id is a file, not `UserDefaults`), and a test fails when the Swift code starts using one.
- The Android build uses Kotlin 2.4.21 and fixed versions of BouncyCastle, Guava, jose4j, jdom2 and commons-lang3 for the Gradle plugins (advisories on the build machine only; nothing of them is in the APK).
- The docs say what each platform's store protects from: DPAPI and the Secret Service separate users, not apps; Keychain items survive the app's deletion and are in encrypted backups; a software Keychain DPoP key is in the app's memory while it signs.

## 0.4.3

- The Windows (DPAPI) and Linux (libsecret) secret stores are tested against the real systems (`test/desktop_secret_store_test.dart`, CI's "Secret stores on Windows and Linux" jobs): reading, writing, `keys()`, `deleteAll()`, apps kept apart, the DPoP key kept across restarts.
- The web login, spa mode (`spring.flutter.security.web.mode=spa`: the browser logs in by itself, for apps without a server of their own; `server` stays the default). `SpaOAuth2LoginService`: `login` builds the registration's authorization request (PKCE `S256`, `state`, `nonce`; `dpop_jkt` with DPoP), keeps it in `sessionStorage` for the round trip only and navigates the page to the provider; `restore` finishes the login when the page comes back with `code` and `state` (the `state`, RFC 9207 `iss` and `error` checks of the native login, the code exchanged as a public client, the ID token and `nonce` checked, the user loaded), removes the answer from the address bar (`history.replaceState`) and the request from `sessionStorage`; an answer the tab did not ask for, or older than 10 minutes, logs nobody in; after a reload or in a new tab a top-level `prompt=none` trip to the provider brings back a user who logged in in this browser (a hint in `localStorage`, the registration id only; `spring.flutter.security.web.silent-restore`, `true` by default), `login_required` meaning nobody; `logout` forgets the tokens, revokes them (best effort) and ends the provider's session at its `end_session_endpoint`. Tokens in the tab's memory only (`TabOAuth2AuthorizedClientService`, which warns when a refresh did not rotate the refresh token). `WebCryptoDPoPKey`, the app's `DPoPKey` in spa mode (`webCryptoDPoPKey`): an ECDSA P-256 WebCrypto key made with `extractable: false`, its `CryptoKey` handles kept in IndexedDB, made at the first proof (`LoadableDPoPKey`); `BrowserKeyVault` and `BrowserKeyPair` put WebCrypto behind interfaces. `SpaBrowserPage` (the base address, `history.replaceState`, `sessionStorage` and `localStorage` as `BrowserStorage`; `InMemoryBrowserStorage`), all through `dart:js_interop`, no package. A registration with a client secret is refused (a browser cannot keep it); an unreachable token endpoint names CORS. Beans: `spaBrowserPage`, `tabAuthorizedClientService`, `webCryptoDPoPKey`, `spaOAuth2LoginService`; the start fails in spa mode without a registration. `browserPage` is a server-mode bean now.
- DPoP keys that survive a restart (RFC 9449): `PlatformDPoPKey`, the app's `DPoPKey` bean (`platformDPoPKey`, wherever a registration is configured, not on the web), ordered before the OAuth2 client's key of one run, which backs off. An EC P-256 key in the Secure Enclave on iOS and macOS (a Keychain key where there is no usable Secure Enclave), in the Android Keystore (StrongBox when there is one), signing in the platform (DER turned into `R || S`); on Windows and Linux `SecretStoreDPoPKey`, a key made in Dart and kept as a private JWK in the `SecretStore` (`oauth2.dpop-key`). Made at the first proof; a key gone (`PlatformDPoPKeyException`, `no_key`) is replaced at the next. `DPoPKeyStorage` says where the key is. The channel `spring_boot_starter_flutter_security/dpop_key` (`dpopPublicJwk`, `dpopSign`, `dpopDelete`).
- `SecretStoreOAuth2AuthorizedClientService` keeps DPoP tokens (it read `Bearer` only): the token type, and with its new `dPoPKey` the thumbprint of the key a DPoP token is bound to; tokens bound to another key (lost, deleted, replaced) are dropped when loaded, so the user logs in again at once. Records without a type read as `Bearer`.
- `NativeOAuth2LoginService.logout()` deletes the `PlatformDPoPKey` (new `dPoPKey`), so the next login gets a new key; `restore()` treats `invalid_dpop_proof` at the refresh as a refused login.
- The web login, server mode (backend-for-frontend, `spring.flutter.security.web.mode=server`, the default): `OAuth2LoginService` keeps its calls in a browser, where the app's server logs the user in with `oauth2Login()` and the page holds only an `HttpOnly` session cookie. `ServerOAuth2LoginService`: `login` navigates the page to the server's `/oauth2/authorization/{registrationId}` (and returns `null`), `restore` asks the server's user endpoint (`{"name", "authorities", "registrationId", "attributes"}`) and puts an `OAuth2AuthenticationToken` or a `PreAuthenticatedAuthenticationToken` into the context, `logout` posts the server's logout with the CSRF token and follows a `{"logoutUrl"}` answer or a `Location` on a `2xx` (`http(s)` only). `CsrfCookieHttpTransport` copies the `XSRF-TOKEN` cookie into `X-XSRF-TOKEN` on unsafe requests to the server only; in a browser the package declares it as the `httpTransport` bean around `fetch` (with `FetchCredentials.include` for a server on another origin), before Feign's, and backs off for an application's own `HttpTransport`. `BrowserPage` (address, cookies, navigation; a bean, faked in tests), `FlutterWebSecurityProperties` (`spring.flutter.security.web.mode`, `server-url`, `user-endpoint`, `logout-url`, `authorization-base-uri`). Outside a browser nothing changes.
- Breaking: `OAuth2LoginService` is an interface (`login` returns `Future<Authentication?>`, `restore` `Future<Authentication?>`, `authentication` an `Authentication?`); the login of phones and desktops is `NativeOAuth2LoginService` (its constructor, `user`, `sessionKey` and the narrower `OAuth2AuthenticationToken` types are those of the former class). The module now comes before Feign's too.
- First version: the login of an app with OAuth 2.0 / OpenID Connect and the platform code of logins and secrets (a Flutter plugin with its own platform code, no community plugins), on the registrations, token endpoint clients and authorized clients of `spring_boot_starter_oauth2_client`:
  - `OAuth2LoginService`, the app login: `login` (authorization code with PKCE in the `AuthorizationWindow`, the `state`, `iss`, ID token and user info checks), `restore` at startup from the stored tokens, `logout` with token revocation (`OAuth2TokenRevocationClient`, RFC 7009) and RP-initiated logout. In a web page the server logs in (see above).
  - `AuthorizationWindow` and `AuthorizationCancelledException`. `PlatformAuthorizationWindow`, the window of Android, iOS and macOS: `ASWebAuthenticationSession` (custom schemes; `https` redirects on iOS 17.4 / macOS 14.4; `preferEphemeralSession`) and Custom Tabs with the redirect caught by the package's `RedirectReceiverActivity`, which an app that logs in declares with its scheme in its `AndroidManifest.xml`; one login at a time; other failures are `AuthorizationWindowException`s. `LoopbackAuthorizationWindow`, the window of Windows and Linux: the default browser and a one-shot server on `127.0.0.1` (RFC 8252 §7.3).
  - `SecretStore` and `InMemorySecretStore`. `PlatformSecretStore`, the app's `SecretStore` bean: the Keychain on iOS and macOS (generic passwords, this device only, not synced; the login keychain for macOS builds without a team), an AES-256-GCM key of the Android Keystore with the values in a private preferences file, DPAPI files on Windows and the Secret Service through libsecret on Linux (both through `dart:ffi`, nothing native to build). None on the web (an `InMemorySecretStore` that the login and the template never fill). Errors are `PlatformSecretStoreException`s.
  - `SecretStoreOAuth2AuthorizedClientService`, the app's `OAuth2AuthorizedClientService`: the tokens as JSON in the `SecretStore`, so the login survives a restart.
  - `SecretTemplate`, the app's own secrets as JSON objects under a namespace; it throws on the web.
  - The beans are registered unless the application declares its own, before the OAuth2 client's auto-configuration, so the authorized client service replaces the client's in-memory one.
- Depends on and re-exports `spring_boot_starter_flutter`, `spring_boot_starter_oauth2_client` and `spring_security_core` (the Windows and Linux stores use `dart:ffi` alone, no `package:ffi`).
