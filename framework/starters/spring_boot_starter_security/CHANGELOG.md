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

- Fix: `CsrfFilter` waits for the save of a token it created, where it started the save and went on: a repository that saves asynchronously (a session or database kept token) could lose it when a function stopped its instance after the response. The save is finished before the filter returns, that is before the response is complete, as Spring saves the token before the response is committed; a failing save fails the request (it was an unhandled error), and the failure of the request itself is not hidden by it. A cookie repository, which writes synchronously, is unchanged.

- Fix: a non-nullable `@AuthenticationPrincipal()` parameter no longer fails with a cast error (a `500`) for an anonymous caller, as the arguments are bound before method security runs: with no user, an anonymous user or no principal the call throws `AuthenticationCredentialsNotFoundException` (a `401` through the filter chain's entry point, so `@PreAuthorize` next to it answers as a rule does), and with a principal of another type `AccessDeniedException` (a `403`); a nullable parameter still gets `null`.

- The default JWK Set fetcher (`defaultJwkFetcher`, and the OpenID Connect metadata of an `issuer-uri`) fails with a `JwtException` naming the size and the place for an answer that is not valid UTF-8 (or not valid in the charset it declares), where it read the keys with the bad bytes replaced.

- `CookieCsrfTokenRepository(cookieCustomizer: ...)` changes the cookie before it is written, as Spring Security's `setCookieCustomizer`: it gets a `ResponseCookieBuilder` holding the token, `Path`, `Domain`, `HttpOnly`, `SameSite` and the `Secure` of an HTTPS request, so a cookie can be `Secure` behind a proxy that ends TLS and sends no forwarded headers, or get a `Max-Age`; the cookie that removes a token keeps `Max-Age=0` whatever the customizer sets. `CookieCsrfTokenRepository.withHttpOnlyFalse` takes `parameterName`, `cookiePath`, `cookieDomain` and `cookieCustomizer`, as the main constructor does.
- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).
- **Breaking:** `JwtExpressionCustomizer` (the bean `jwtExpressionCustomizer`) is `JwtEvaluationContextExtension` (the bean `jwtEvaluationContextExtension`), an `EvaluationContextExtension` of spring_core_dart whose id is `jwt`, as spring_security_core's `SecurityExpressionContextCustomizer` is gone: a JWT's members (`principal.subject`, `principal.claims['tenant']`, `authentication.token`) are readable in every expression that applies the extensions and reads the user so (method security, the cache keys, the `:#{...}` of queries), not only in method security. Its `@SpelContributes` declares those members, so the build interprets the expressions that read them and compiles the others.

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- `Customizer<HttpSecurity>` beans, Spring Security 7's modular configuration: the `httpSecurity` bean applies them, in their order, before the chain's own configuration, so a library adds its filter or its CSRF exemption to every chain (the default one too). The Telegram starter's Mini App uses it.
- `CsrfConfigurer.ignoringRequestMatchersOf(matchers)`: exempts the requests some `RequestMatcher`s match from the CSRF check (Spring's `ignoringRequestMatchers(RequestMatcher...)`).

- `@AuthenticationPrincipal` and `@CurrentSecurityContext` moved to spring_security_core, which this package exports: an import of this package keeps working.
- **Breaking:** the Problem Details of the security errors (401, 403) no longer carry the request's path as `instance`, as Spring Framework 7.1 no longer fills it.
- **Breaking:** DPoP-bound tokens are opt-in, as in Spring Security 7.1: `oauth2ResourceServer((s) => s.jwt().dPoP())`, with `DPoPConfigurer.dPoPProofVerifierFactory` (Spring Security 7.2), else the `DPoPProofJwtDecoderFactory` bean, else a default. A chain without `dPoP()` (the default chain of the `issuer-uri` / `jwk-set-uri` properties included) has no `DPoPAuthenticationFilter`, answers a `DPoP` request as one without a token, and exempts only `Bearer` requests from CSRF; a DPoP-bound token sent as `Bearer` is still refused.
- **Breaking:** `JwtAuthenticationConverter` adds `FACTOR_BEARER` (a `FactorGrantedAuthority`) to the authorities of every token, and `oauth2Login()` adds `FACTOR_AUTHORIZATION_CODE` to the authenticated user (OAuth 2.0 and OpenID Connect; Spring Security 7.2.0 leaves out the latter, spring-security issue 19140).
- **Breaking:** `spring.security.oauth2.resourceserver.jwt.authorities-claim-name` (`JwtGrantedAuthoritiesConverter.authoritiesClaimName`) is a top-level claim only, as in Spring: a name with dots is no longer a path into nested objects. Use `spring.security.oauth2.resourceserver.jwt.authorities-claim-expressions` (Spring Boot 4.1; `[realm_access][roles]` for `realm_access.roles`), which makes an `ExpressionJwtGrantedAuthoritiesConverter` per expression (SpEL over the claims, evaluated read-only), combined by a `DelegatingJwtGrantedAuthoritiesConverter`; it is not set together with `authorities-claim-name` or `authorities-claim-delimiter` (the start fails, as Spring Boot's mutually exclusive properties). `authorities-claim-delimiter` has no default value any more (a space when unset).
- `JwtAuthenticationToken.toBuilder()` and `JwtAuthenticationTokenBuilder` (Spring Security 7's `JwtAuthenticationToken.Builder`: `token`, `name`).
- The request cache does not save the requests browsers make in the background (`/favicon.*`, `/apple-touch-icon*.png`, `/manifest.json`, `/manifest.webmanifest`, `/browserconfig.xml`, `/.well-known/appspecific/com.chrome.devtools.json`; `HttpSessionRequestCache.ignoredBackgroundRequestPatterns`) nor WebSocket upgrades, as Spring Security 7.2's `RequestCacheConfigurer`.
- `oauth2Login()` takes the `OidcIdTokenDecoder` bean whatever it is (the OAuth2 client's default now checks signatures too).
- The renamed OAuth2 token response clients (`RestClient*TokenResponseClient`, see spring_boot_starter_oauth2_client).
- `hasAllRoles(...)` and `hasAllAuthorities(...)` rules in `authorizeHttpRequests`, as Spring Security 7.0's `AuthorizeHttpRequestsConfigurer`: every authority is needed, with the `RoleHierarchy` bean and, for roles, the `GrantedAuthorityDefaults` prefix.
- The role rules find the `RoleHierarchy` and `GrantedAuthorityDefaults` beans as Spring does (`getIfAvailable`): two beans of one type without a primary one fail instead of being ignored.
- **Breaking:** a rule Spring refuses is refused when the chain is built: `hasAnyRole([])`, `hasAnyAuthority([])` and an any-of rule naming an authority twice throw an `ArgumentError` (they denied every request).
- `spring.security.oauth2.resourceserver.jwt.authorities-claim-expressions`, as in Spring Boot: SpEL expressions over the map of a token's claims (`[realm_access][roles]`) give its authorities, each with `authority-prefix`; several are joined. Set together with `authorities-claim-name` or another `authorities-claim-delimiter`, the start fails. Behind it, `ExpressionJwtGrantedAuthoritiesConverter` and `DelegatingJwtGrantedAuthoritiesConverter`, as Spring Security 7.2's: map entries are not properties, an expression that fails on a token gives no authorities; a value that is not a string, or a blank one, gives none (Spring fails the request, or gives an authority named by the prefix alone).
- **Breaking:** `JwtAuthenticationConverter.authoritiesConverter` is a `JwtGrantedAuthoritiesSource`, the interface `JwtGrantedAuthoritiesConverter` and the two new converters implement (Spring's `Converter<Jwt, Collection<GrantedAuthority>>`), so an application can give its own; code that read the field as a `JwtGrantedAuthoritiesConverter` casts it.
- Tests: `test/authority_rules_test.dart` (the rules through the filter chain with a role hierarchy, the prefix, case and factor authorities; JWT authorities from `scope`, from `authorities-claim-name` or `authorities-claim-expressions` with `authority-prefix`, with a hierarchy, in the rules and in method security), `test/jwt_authorities_expressions_test.dart` and a group of the differential test that compares the authority checks, URL and method, with Spring Security 7.2 (`tool/security_reference`, profile `authorities`).

## 0.11.0

- **Security:** `defaultJwkFetcher` (a decoder built by hand without a fetcher, the `oidcIdTokenDecoder` bean and `oauth2Login()` without a transport bean) calls the host of the URL it is given on its port only, where it called every port of that host (spring_web_dart's `RestClient` without a transport). `resourceServerAllowedAddresses` already gives the URL of `jwk-set-uri` or `issuer-uri`, now its host on its port (a URL entry of `AllowedAddresses`).
- **Security:** the `jwks_uri` an issuer's metadata names joins the allow list on its own port only (the scheme's when it writes none), where a host not on the list joined on every port (spring_boot_starter_oauth2_client's `OAuth2ProviderAllowedAddresses.allowDiscovered`).

## 0.10.1

- **Security:** the resource server's keys and its issuer's metadata come through the `httpTransport` bean (the RestClient starter's, which the OAuth2 client brings, with its allowed addresses), with a `RestClient`, as the OAuth2 client's calls do; before, the auto-configured `jwtDecoder` opened a platform transport of its own for each fetch, which called any address and was never closed. `resourceServerAllowedAddresses` allows the host of `jwk-set-uri`, or of `issuer-uri`; the host of the `jwks_uri` the issuer's metadata names joins the list once discovered, by host name only (`JwtDecoders.fromIssuerLocation(allowedAddresses:)`). A provider on a private network needs its block on `spring.http.clients.allowed-addresses`.
- `transportJwkFetcher` and `defaultJwkFetcher` send their `GET` with a `RestClient`; `defaultJwkFetcher` (a decoder built by hand without a fetcher) calls only the host of the URL it is given instead of any address. A key server that cannot be reached is the `RestClient`'s `ResourceAccessException` (inside the `JwtException`, as before). The `oidcIdTokenDecoder` bean and `oauth2Login()` without a transport bean use that default instead of a platform transport.

## 0.10.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.10.0.

## 0.9.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.9.0.

## 0.8.4

- No changes of its own; released with the family version 0.8.4.

## 0.8.3

- No changes of its own; released with the family version 0.8.3.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- No changes of its own; released with the family version 0.8.1.

## 0.8.0

- An authentication set outside a request (by a `@Scheduled` method, a timer, a listener of a stream opened at startup) is the one of the whole program and stays: a WARN on `spring.security.context.ProgramWideAuthentication` says so once per place in the code, with the place and without the user (`ProgramWideAuthenticationMonitor`; nothing is refused). With `management.health.securityContext.enabled=true` the health has `securityContext`: whether there is such an authentication now and how many times one was set, always `UP`. Off by default, so the health is Spring Boot's.
- `spring.security.oauth2.resourceserver.jwt.authorities-claim-name` (`JwtGrantedAuthoritiesConverter.authoritiesClaimName`) may be a path into nested objects (`realm_access.roles`): a claim of exactly that name wins, the path is walked only without one, and a missing or non-object part gives no authorities.
- `spring.security.oauth2.resourceserver.jwt.required-claims.<claim>`: claims every bearer token must have with exactly the given value (a number or a boolean as its text), on every auto-configured decoder; otherwise a 401 `invalid_token`.
- Every `OAuth2TokenValidator<Jwt>` bean is added to the validators of the auto-configured `jwtDecoder`, as in Spring Boot; `JwtDecoders.fromIssuerLocation` takes a `validator` run after its own checks.
- `spring.security.oauth2.resourceserver.jwt.secret-key`: a resource server for tokens signed with a shared secret (its UTF-8 bytes; `jws-algorithms` one of `HS256`, the default, `HS384`, `HS512`), with the same claim checks; `issuer-uri` beside it is only compared with `iss`. Startup fails with `jwk-set-uri` beside it, another or more than one algorithm, or a secret shorter than the hash. For a server only, never in a client application.
- `Jwt` implements `OAuth2Token` of `spring_security_core`.
- `spring.security.oauth2.resourceserver.jwt.require-expiry` (`JwtTimestampValidator(requireExpiry: true)`): a bearer token without an `exp` claim is refused; off by default, as in Spring Security.
- A decoder of a shared secret (`secret-key`, `NimbusJwtDecoder.withSecretKey`) no longer refuses a token whose header has a `kid`: there is one secret and no key set to choose from, the signature decides.

## 0.7.4

- The modules are only where a server can run (`ModulePlatform.native`): a browser build has none of their code.

## 0.7.3

- No changes of its own; released with the family version 0.7.3.

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- Docs: the default CSRF repository is described as it is, the `XSRF-TOKEN` cookie (HttpOnly, SameSite=Lax, not signed) read from `X-XSRF-TOKEN`; the session repository is the alternative. `maximumSessions` and the session registry are no longer listed as missing.
- The package's page on pub.dev links its documentation, [farum-azula.org](https://farum-azula.org) (`documentation` in `pubspec.yaml`).

## 0.7.1

### Changes

- **Breaking:** the Feign starter no longer comes through this import (the OAuth2 client stopped re-exporting it): an application with Feign clients lists `spring_boot_starter_feign` and imports it.
- `EndpointRequest.toAnyEndpoint()`, `.to(...)`, `.toLinks()`, `.excluding(...)` and `.excludingLinks()`: request matchers of the actuator's endpoints for a `SecurityFilterChain`, as Spring Boot's; they match the requests the actuator starter recorded as endpoint requests, so they follow its base path and exposure.
- `AuthenticationRoleChecker` (the `authenticationRoleChecker` bean, unless the application declares a `PrincipalRoleChecker`): the roles of the request's `Authentication` for the actuator's `show-details=when-authorized` (`ROLE_ADMIN` is the role `ADMIN`).
- The starter now depends on `spring_boot_actuator` (the endpoints' model only: no endpoint and no auto-configuration come with it).

## 0.7.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.7.0.

## 0.6.3

### Changes

- The editor metadata of `spring.security.*` is made from code and the starter reads the same class: `SecurityProperties` is bound by the Binder. The hand-written `spring_metadata_additional.json` is gone.

## 0.6.2

- feat: 0.6.2 — the theme (typed keys and messages, states, every component, a theme from a URL), (#20)

## 0.6.1

- No changes of its own; released with the family version 0.6.1.

## 0.6.0

### Changes

- Checked against Project Wycheproof's test vectors (Apache-2.0, `test/fixtures/wycheproof/`): the JWS verifier on 3 200 ECDSA (ES256, ES384, ES512), RSA PKCS#1 v1.5 (RS256, RS384, RS512), RSA-PSS (PS256, PS384, PS512) and HMAC cases, and the JWK parser and the DPoP proof's `jwk` header on the invalid-curve points of the ECDH vectors: no invalid signature or key is accepted, no valid one is refused. An RSA PKCS#1 signature whose DigestInfo lacks the NULL after the hash OID (Wycheproof's `acceptable` `MissingNull`) verifies, as in pointycastle.
- The chain logs its main steps with Spring Security's texts, so `logging.level.root=debug` shows what security decides. Debug: `Will secure <matcher> with filters: ...` (when a chain is built), `Securing GET /api/books`, `Secured GET /api/books`, `Set SecurityContextHolder to UsernamePasswordAuthenticationToken [Principal=ada, Credentials=[PROTECTED], ...]` (form, Basic, bearer, DPoP and OAuth 2.0 logins), `Failed to process authentication request: Bad credentials`, `Sending AnonymousAuthenticationToken [...] to authentication entry point since access is denied`, `Failed to authorize GET /x with ...`, `Invalid CSRF token found for /login`, `Changed session id`, `Logging out [...]`, `Authenticated token` (resource server), the DPoP proof accepted or rejected with its reason, the redirect to the provider, the callback received, the ID token validated, the JWK Set fetched. Trace: `Invoking <Filter> (n/m)`, `Authorizing GET /x`, `Checking authorization on GET /x using ...`, `Set SecurityContextHolder to anonymous SecurityContext`, the context stored and retrieved. Nothing at the default level. Never logged at any level: passwords, tokens, DPoP proofs, session ids, CSRF tokens, the signed cookies, `code`, `state`, `nonce`, the PKCE verifier, client secrets, `Authorization` and `Cookie` values; the credentials of an authentication always show as `[PROTECTED]`, and paths are logged without the query. Values that come from a client go through `LogFormatUtils` (line breaks and control characters replaced). `test/log_secrets_test.dart` runs the heavy scenarios at trace and checks the whole log for every secret they use.
- The unreadable-JWK debug line names the exception type only: its message could quote the key.

## 0.5.0

### Breaking

- Access tokens must have the `typ` `JWT` (in any case) or none, as Spring Security 7's `JwtTypeValidator.jwt()`, in every default decoder and validator (`JwtValidators.createDefault`, `createDefaultWithIssuer`, the `spring.security.oauth2.resourceserver.jwt.*` decoder): `at+jwt`, `logout+jwt`, `secevent+jwt` and `dpop+jwt` tokens signed with the same keys are refused. For a provider that types its access tokens as RFC 9068 says, start the validator with `JwtTypeValidator(['at+jwt', 'JWT'], allowEmpty: true)`. The `oauth2Login()` ID token decoder checks the same.
- A token bound to a client certificate (`cnf.x5t#S256`, RFC 8705) is refused with either scheme: the web starter does not hand client certificates to the security filters, so the binding cannot be checked (Spring refuses it without the certificate too).
- `DefaultBearerTokenResolver` with `allowUriQueryParameter` reads `access_token` in `GET` requests only, as in Spring.
- The CORS filter uses only the bean named `corsConfigurationSource`, as Spring Security does (another name is ignored; a bean of another type under that name stops the start), and `CorsFilter.configurationFor` returns a `FutureOr`. It applies that bean's rules alone where the bean has some: `@CrossOrigin` and the `WebMvcConfigurer` mappings no longer widen them. Elsewhere it applies the rules of the handler the router would call, chosen with its `consumes`, `produces` and `headers` too, as Spring's `HandlerMappingIntrospector` chooses it; a WebSocket handshake gets the bean's rules or none, no longer the `WebMvcConfigurer` mappings.
- The CORS filter answers a pre-flight that has no configuration with a 200 without CORS headers (was a 403), as Spring's `CorsFilter`, and checks an actual request's own method: a `HEAD` or `DELETE` the rules do not list is a 403 before the security checks.
- Only a login makes a session. Before it, the CSRF token is the `XSRF-TOKEN` cookie (`CookieCsrfTokenRepository`, `HttpOnly`, `SameSite=Lax`), the page to come back to is the signed `REDIRECT_URI` cookie (`CookieRequestCache`, Spring's) and the OAuth 2.0 authorization request of `oauth2Login()` the signed `OAUTH2_AUTHORIZATION_REQUEST` cookie (`CookieOAuth2AuthorizationRequestRepository`), so clients that are not logged in cannot fill the session store. Spring Security keeps the three in the session; `HttpSessionCsrfTokenRepository`, `HttpSessionRequestCache` and `HttpSessionOAuth2AuthorizationRequestRepository` can still be set. The cookies are signed by `CookieSigner` with `spring.security.cookie.secret` (32 characters or more, the same on every instance), else with a random key of the process. A `response_mode=form_post` login needs HTTPS (its cookie is `SameSite=None; Secure`). The CSRF token's header is now `X-XSRF-TOKEN` (the cookie repository's, as in Spring; it was `X-CSRF-TOKEN`); pages that take the name from the token (`CsrfToken.headerName`) need no change.
- `RequestCache.removeRequest` takes the response too, as in Spring.
- A login refused because too many password checks run and wait (`PasswordChecksBusyException`, `spring.security.password-checks.*`) is answered `503` with `Retry-After: 1`, never as a failed login (no event, no challenge); a warning is logged at most once a minute. The chain's own provider uses the `PasswordCheckLimiter` bean.
- Each user holds at most 10 sessions by default: a new login ends the user's least recently used one, so one account cannot fill the session store by logging in again and again. `sessionManagement((s) => s.maximumSessions(n))` or `spring.security.session.maximum-sessions` changes it (`-1`: no limit, Spring's default), `.maxSessionsPreventsLogin(true)` or `spring.security.session.max-sessions-prevents-login=true` refuses the new login instead (`SessionAuthenticationException`); the properties are not in Spring Boot, apply only to chains with sessions (form login, `oauth2Login()`), and a chain's own setting wins. Spring's `SessionRegistry`, `SessionRegistryImpl` (over the session repository: it holds ids only and asks the repository which live), `SessionInformation`, `ConcurrentSessionControlAuthenticationStrategy` and `RegisterSessionAuthenticationStrategy`. Users are told apart by name and by where the login came from.
- DPoP: a proof's `jti` is kept until `iat` + clock skew + 5 seconds, so a `DPoPProofJtiCache` gets an `expiresAt` 5 seconds later, and must refuse a recorded id until it drops it, whatever its expiry says.

### Changes

- With `oauth2ResourceServer()`, a request that carries a token in a header (`Authorization: Bearer`, or `DPoP` with a proof) is exempt from CSRF, as Spring's `registerDefaultCsrfOverride` (which exempts `Bearer` only): POST, PUT and DELETE API calls got a 403. A token in the `access_token` query never exempts a request, and the chain's logout and login URLs keep their CSRF check (Spring exempts them).
- DPoP: the proof's key is compared with the token's `cnf.jkt` before its `jti` is recorded, so proofs of made-up keys cannot fill the replay cache; a token without `cnf.jkt` is refused before the proof is read.
- DPoP: a proof can no longer be replayed at exactly `iat` + clock skew.
- A DPoP-bound token sent as `Bearer` publishes one failure event, never a success first (`UnboundBearerTokenAuthenticationProvider`).
- A failed fetch of the JWK Set or of the issuer's metadata is made again 30 seconds later at the earliest, never once per token.
- The key cache's lifetime, the refetch pause and the DPoP replay cache's purges are measured on a monotonic clock, so a wall clock set back stretches none of them.
- `JwtTypeValidator`, Spring's validator of the `typ` header.
- `StrictHttpFirewall` refuses `.` and `..` segments with path parameters (`..;x`) also with `allowSemicolon`.
- `oauth2Login()`: a callback with another method than `GET` or a form `POST` (`HEAD`, `PUT`, ...) fails with `invalid_request` and leaves the login in progress alone.

## 0.4.3

- `JwtDecoders.fromIssuerLocation` finds the issuer's metadata with the OAuth2 client's discovery (`ClientRegistrations.configurationForIssuerLocation`): the same locations and issuer check. A location the fetcher cannot read (a 404 of `transportJwkFetcher` included) now moves to the next, so the RFC 8414 metadata is found behind a missing OpenID Connect document. `oauth2Login()` is in the differential test against Spring Security 7.1.
- `oauth2Login()`: single sign-on with OAuth 2.0 and OpenID Connect providers (Spring Security's `OAuth2LoginConfigurer`, `OAuth2AuthorizationRequestRedirectFilter`, `OAuth2LoginAuthenticationFilter`, `OidcAuthorizationCodeAuthenticationProvider`, `HttpSessionOAuth2AuthorizationRequestRepository`, the authorized client repositories, `OidcClientInitiatedLogoutSuccessHandler`); ID token signatures checked with the provider's JWK Set (`OidcIdTokenDecoderFactory`, also the `oidcIdTokenDecoder` bean); the default chain logs browsers in through the `spring.security.oauth2.client.*` registrations. The starter depends on and re-exports `spring_boot_starter_oauth2_client`, whose `OAuth2Error`, `OAuth2AuthenticationException`, `OAuth2TokenValidator`, `OAuth2TokenValidatorResult` and `DelegatingOAuth2TokenValidator` replace the starter's own (same signatures). `defaultSuccessUrl`, failure and logout URLs may be absolute (`http://localhost:5050/`). `transportJwkFetcher`.

## 0.4.2

- Docs (#9)

## 0.4.1

- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs
- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs

## 0.4.0

- Initial version: Spring Security for `spring_boot_starter_web`, secure by default like Spring Boot (every request needs a login; form login for browsers, HTTP Basic for other clients; one user from `spring.security.user.*` or a generated password; CSRF, security headers, logout). `SecurityFilterChain` beans built with `HttpSecurity` (`authorizeHttpRequests` on the router's path patterns, a request no rule matches is denied; `httpBasic`, `formLogin`, `oauth2ResourceServer`, `csrf`, `cors`, `headers`, `sessionManagement`, `exceptionHandling`, `logout`, `securityMatcher`), `FilterChainProxy` with a `StrictHttpFirewall`, sessions with a new id at login, JWT resource servers (RS, PS, ES and HS algorithms on Bouncy Castle's Dart port, JWK sets with key rotation, issuer discovery, `spring.security.oauth2.resourceserver.jwt.*`), errors as `ProblemDetail` with Spring's challenges, `@AuthenticationPrincipal` and `@CurrentSecurityContext` arguments. Tests: `user()`, `jwt()`, `csrf()`, `httpBasic()`, `anonymous()` for `MockMvc`. Compared with Spring Security 7.1 request by request; the differences are listed in the README.
