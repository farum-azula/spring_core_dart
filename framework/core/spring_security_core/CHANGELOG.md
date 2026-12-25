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

- `hmacSha256(key, message)`: the HMAC-SHA256 of a message under a key (RFC 2104, checked against the vectors of RFC 4231), for a value two sides compute with a secret they share, as the Supabase starter's endpoint of pg_cron checks the signature of each call; compare it with `constantTimeEquals`. Spring (Java): `Mac.getInstance("HmacSHA256")`.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- `@PreAuthorize`, `@PostAuthorize`, `@PreFilter` and `@PostFilter`: a property of a value whose type the build did not know (`principal.username`) is compiled to a read by name through the property accessors of the interpreter's context, which `MethodSecurityExpressionHandler.evaluateCall` makes once per call and keeps for the interpreter when the compiled function throws (spring_core_dart's `SpelInput.properties`): a call through `@PreAuthorize('principal.username == #owner')` takes 3.6 µs compiled, 4.3 interpreted, where it took 115 interpreted before spring_core_dart's evaluation contexts stopped making their types again (AOT, `benchmark/spel_benchmark.dart` on a throttled core).
- `SecurityEvaluationContextExtension` (Spring Security's, of `spring-security-data`), an `EvaluationContextExtension` of spring_core_dart: the expressions of repository queries (`:#{...}` in a `@Query` or a store's query such as `@PostgrestQuery`), of the cache annotations and of the rate limit keys read the current user with the names of `@PreAuthorize`: `authentication`, `principal`, `hasRole`, `hasAnyRole`, `hasAuthority`, `isAuthenticated()`, `hasPermission` and the others. Its id is `security`; its root is the `MethodSecurityExpressionRoot` of the application's `MethodSecurityExpressionHandler`, so the `RoleHierarchy`, `GrantedAuthorityDefaults`, `PermissionEvaluator` and `EvaluationContextExtension` beans apply (Spring Boot's bean takes the defaults), made at each evaluation and reading the security context of that call, or the `authentication:` given to it. The auto-configuration registers it as the bean `securityEvaluationContextExtension` (a bean of that type replaces it), as Spring Boot's `SecurityDataConfiguration` does: without a `MethodSecurityExpressionHandler` (`springSecurityCoreAutoConfiguration` excluded) there is none. Method security does not apply it, its root having these names. `MethodSecurityExpressionHandler.customizeEvaluationContext(context)` adds the property accessors, the method resolvers and the extensions of `@PreAuthorize` to an evaluation context of another root.
- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).
- **Breaking:** `SecurityExpressionContextCustomizer` is removed: an `EvaluationContextExtension` bean (spring_core_dart's, the one extension point of the framework's SpEL) adds to method security expressions what the customizer added, and the same to the cache keys, the queries and the rate limit keys. Its `customize(StandardEvaluationContext context)` is the customizer's; its `properties`, `functions` and `rootObject` give bare names, its `extensionId` reaches it alone, and its `@SpelContributes` tells the build which names are its own. `class AccountExpressions implements SecurityExpressionContextCustomizer` becomes `class AccountExpressions extends EvaluationContextExtension` with `String get extensionId => 'account';`. `MethodSecurityExpressionHandler(customizers:)` and `customizers` are `extensions:` and `extensions`, read the first time an expression needs them (`lazyEvaluationContextExtensions`). An extension may not give a name of Spring Security's (`MethodSecurityExpressionHandler.reservedNames`: `hasRole`, `principal`, `returnObject`, `this`...): the build refuses one it sees, and the start one only the run time shows (the handler is a `SmartInitializingSingleton`).
- The build compiles the expressions of `@PreAuthorize`, `@PostAuthorize`, `@PreFilter` and `@PostFilter` to Dart with the method's types (spring_core_dart's `SpelAttribute`): `authentication`, `principal`, `returnObject`, `filterObject`, `hasRole`, `hasAuthority` and the `is*()` checks are calls on the `MethodSecurityExpressionRoot`, a misspelled argument or member is a build error, as is a member that gives a `Future` (`this.owner()` on an HTTP client or a repository, which the run time refuses without calling it), and the other functions (`hasAnyRole`, `hasPermission`...) are interpreted. `MethodSecurityExpressionHandler.evaluateCall(text, compiled, root, signature, args)` runs the compiled form of an expression, or one written by hand, and interprets the text when there is none, or when it throws or gives no `bool`: what the interpreter answers (grant, deny or its error) is final, so compiled and interpreted expressions grant, deny and fail alike. `Authentication`, `UserDetails` and `GrantedAuthority` say which of their members expressions may read (`@SpelMembers`): a member the interpreter cannot read either (`password`) is a build error. A call through `@PreAuthorize("hasRole('USER')")` takes about 0.4 µs where it took 24.5, one through `@PreAuthorize('#owner == authentication.name')` 0.25 µs where it took 19 (AOT, `benchmark/spel_benchmark.dart`).

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- `@AuthenticationPrincipal` and `@CurrentSecurityContext` are in this package (they were in spring_boot_starter_security, which exports them still): handlers that are not web handlers, a bot's, take them too.
- `FactorGrantedAuthority` and `FactorGrantedAuthorityBuilder`, Spring Security 7's multi-factor authorities (`withAuthority`, `withFactor`, `fromAuthority`, `fromFactor`, `issuedAt`, the `FACTOR_*` constants; equal by name and time; `toString` as Spring's).
- **Breaking:** `DaoAuthenticationProvider` adds `FACTOR_PASSWORD` (a `FactorGrantedAuthority` issued at the login) to the authorities of the user it authenticates, as Spring Security 7's `AbstractUserDetailsAuthenticationProvider`: code that compares the whole list of authorities sees one more.
- **Breaking:** `Authentication.toBuilder()` and `AuthenticationBuilder` (Spring Security 7's `Authentication.Builder`): a changed copy of an authentication. `AbstractAuthenticationBuilder`, `AbstractAuthenticationToken.fromBuilder`, and the builders of `UsernamePasswordAuthenticationToken`, `PreAuthenticatedAuthenticationToken` and `TestingAuthenticationToken` keep the token's type; `AbstractAuthenticationToken` and `AuthenticationBuilder.of` build a plain authentication with the same values (Spring's `SimpleAuthentication`). A class that implements `Authentication` directly must implement `toBuilder()` (return `AuthenticationBuilder.of(this)`).
- JSR-250 method security: `@RolesAllowed`, `@PermitAll` and `@DenyAll` on bean methods and classes, with Spring's `Jsr250AuthorizationManager` rules: the method's own annotation wins over its class's, the three are one family (two on one member or class fail the startup), `@RolesAllowed` roles get the `GrantedAuthorityDefaults` prefix put before them as written, the `RoleHierarchy` bean applies, and an empty `@RolesAllowed` denies. On as soon as the package is a dependency, like the other annotations (Spring needs `jsr250Enabled = true`). Checked after `@PreAuthorize` and `@Secured`, as Spring orders its interceptors.
- `hasAllAuthorities(...)` and `hasAllRoles(...)` in security expressions, and `AllAuthoritiesAuthorizationManager` (`hasAllAuthorities`, `hasAllRoles` with a `rolePrefix`), as Spring Security 7.0's: every authority is needed, with the role hierarchy; an `Authentication` whose `isAuthenticated` flag is `false` has none; the decision lists the missing authorities; an empty list is refused.
- `RoleHierarchyImpl.withDefaultRolePrefix()` and `withRolePrefix(prefix)` return a `RoleHierarchyBuilder`: `.role('ADMIN').implies(['STAFF', 'USER']).build()`, the prefix put before every name as written, as Spring's builder does. `fromHierarchy` stays.
- **Security fix, breaking:** each kind of security annotation is now found on its own, method first, then the nearest class, as Spring's scanners do, and every one that applies must grant. A method with its own `@Secured`, `@PermitAll` or `@PreFilter` used to drop every annotation of its class, so a class `@PreAuthorize("hasRole('ADMIN')")` did not apply to it; it now applies next to the method's. A class annotation is taken from the nearest class that has one of that kind (a superclass's no longer clashes with the class's own).
- **Security fix, breaking:** `hasRole('A', 'B')`, `hasAuthority('a', 'b')` and `isAuthenticated('x')` were accepted (the first two as any-of); a function called with arguments Spring has no method for now fails the call. `hasRole('ROLE_ROLE_ADMIN')`, still prefixed after the one prefix `hasRole` takes off, was looked for as written; it now fails the call, as in Spring.
- **Breaking:** the any-of checks refuse an empty list and a name listed twice, as Spring's `AuthorityAuthorizationManager` does: `hasAnyRole()`, `hasAnyAuthority({})` and `hasAnyAuthority('a', 'a')` in an expression fail the call (they were `false`, or `true` for the user), `AuthorityAuthorizationManager.hasAnyRole([])` and `hasAnyAuthority([])` throw an `ArgumentError`, and a `@Secured` naming an authority twice fails the startup. An empty `@Secured([])` still denies every call (Spring lets the call through).
- **Breaking:** a `RoleHierarchyImpl.fromHierarchy` line whose `>` has no space or tab on each side (`ROLE_A>ROLE_B`) fails with an `ArgumentError`: Spring skips such a line, so the rule was applied here and not there. Spaces and tabs around `>` and blank lines are read as Spring reads them; each authority name is kept once, and every authority without a name is kept.
- The README's method security section explains roles, authorities, the prefix and the role hierarchy, and lists where the port's checks are stricter than Spring Security 7.2. Tests compare every case with Spring's classes: `test/authorities_test.dart` (managers, hierarchy, expressions) and `test/authorities_app_test.dart` (generated proxies of `test/authorities/`).

## 0.11.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.11.0.

## 0.10.1

- `AuthenticationException` and `AccessDeniedException` are `NonRetryableException`s (never retried by `@Retryable` or a `RetryTemplate`) and `NestedException`s. `methodSecurityAdvisorOrder` is `AdvisorOrder.methodSecurity` (the same value): method security comes before the retries, so a denied call is checked once and never retried, unlike Spring.

## 0.10.0

- `SecurityCallerContext` (`CallerContexts`), `ZoneSecurityContextHolderStrategy.captureCaller` and `runAsCaller`: code captured in a scope runs later with that scope's context, code captured outside every scope with the program-wide one, even when it runs inside another user's scope.
- **Security fix:** the current user and every method security decision are reported to `CallerBoundReads`, so what keeps a value knows whose it is; a change of the program-wide user is told.
- `@PostFilter` and `@PreFilter` on a `Map` filter a typed copy in code built by the generator, and no longer edit a value someone keeps. **Differs from Spring**, which filters a `Map` in place; a hand-written signature without `MapTypes` still does.
- `MethodSecurityValidator` fails the start when a secured method has no signature in the bean's proxy, instead of letting it run unchecked.
- **Security fix, breaking:** a `Future` read from a bean or compared with `==` or `!=` in a security expression fails the call, also an argument or an element of a collection (`#f != false`, `#list[0] != false`). `this.isOwner(#id) != false` on a repository or `@FeignClient` compared the `Future` itself, so it held for every user and the call went through. A method described as asynchronous is no longer called from the expression, so a refused call makes no query or request.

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

- `ZoneSecurityContextHolderStrategy.onProgramWideAuthentication` is told, with the place, each time an authentication is set outside every scope (into the one context of the whole program), and `programWideAuthentication` is who is there now. In a Flutter app that is the login; on a server it is how one user's identity outlives the work it was for, and the security starter logs it. Nothing is told by default, and nothing is refused.
- `testing.dart`: `withMockUsersAtOnce(usernames, body, rounds:)` runs a body as several users at the same time, the calls overtaking each other at their `await`s, and returns what each got: the test of "one user never sees another's" (a bean that remembers the user in a field, a cache key without the user, a shared result). `programWideAuthentication()` is the authentication left outside every scope, to expect `null` of after a test.
- `OAuth2Token`: what every OAuth 2.0 token has (`tokenValue`, `issuedAt`, `expiresAt`), Spring's `OAuth2Token`; the OAuth2 client's `AbstractOAuth2Token` and the security starter's `Jwt` implement it.
- `LoginSession`: the login of the current user of a client application, whatever the provider (`authentication`, `isLoggedIn`, `authenticationChanges`, `accessToken()`, `restore()`, `logout()`); an interface only.
- `SecretStore` and `InMemorySecretStore`, moved here from `spring_boot_starter_flutter_security` (which still exports them): a provider's login can keep its tokens without depending on Flutter.
- `AuthorizationWindow` and `AuthorizationCancelledException`, moved here from `spring_boot_starter_flutter_security` (which still exports them).
- `sha256Digest(bytes)` and `pkceS256Challenge(verifier)`: SHA-256 and the `S256` code challenge of PKCE (RFC 7636), for a login that is not built on the OAuth2 client.

## 0.7.4

- `SecurityContextChangedEvent` names itself (`eventName`), readable in a release build.

## 0.7.3

- No changes of its own; released with the family version 0.7.3.

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- The package's page on pub.dev links its documentation, [farum-azula.org](https://farum-azula.org) (`documentation` in `pubspec.yaml`).

## 0.7.1

- No changes of its own; released with the family version 0.7.1.

## 0.7.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.7.0.

## 0.6.3

### Changes

- The editor metadata of `spring.security.password-checks.*` is made from code and the package reads the same class: `PasswordChecksProperties` is bound by the Binder. The hand-written `spring_metadata_additional.json` is gone.

## 0.6.2

- No changes of its own; released with the family version 0.6.2.

## 0.6.1

- No changes of its own; released with the family version 0.6.1.

## 0.6.0

### Changes

- The PBKDF2 derivation (HMAC-SHA-1, -256 and -512) is checked against Project Wycheproof's vectors (Apache-2.0, `test/fixtures/wycheproof/`): all match.
- Debug and trace lines in Spring Security's words: `Authenticating request with UsernamePasswordAuthenticationToken (1/1)` (trace), `Failed to find user 'ada'` and `Failed to authenticate since password does not match stored value` (debug; the user name goes through `LogFormatUtils`, the password is never logged), `Failed to authenticate since Bad credentials`, and a denied method call (`@PreAuthorize`, `@Secured`). The old debug text for a wrong password is now Spring's.

## 0.5.0

### Changes

- `PasswordCheckLimiter`: the password checks of `DaoAuthenticationProvider` run at most half the processors at once (`spring.security.password-checks.max-concurrent`) with eight times that waiting (`spring.security.password-checks.max-queued`); another one fails at once with `PasswordChecksBusyException`, without hashing. Each check had an isolate of its own without a bound, so a flood of logins with wrong passwords took every core of the machine and more memory with each request. The auto-configured manager uses the `passwordCheckLimiter` bean; providers made in code use `PasswordCheckLimiter.shared` unless given one. Not in Spring.

## 0.4.3

- `PreAuthenticatedAuthenticationToken` (Spring's, of `spring-security-web`): a login another system has checked, such as the server of a Flutter web app (`spring_boot_starter_flutter_security`).
- `GrantedAuthoritiesMapper` and `NullAuthoritiesMapper` (Spring's `org.springframework.security.core.authority.mapping`), for logins through other systems such as OAuth 2.0 (`spring_boot_starter_oauth2_client`).

## 0.4.2

- Docs (#9)

## 0.4.1

- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs

## 0.4.0

- Initial version: Spring Security's core for servers and Flutter apps. `SecurityContextHolder` kept per `Zone` (with one global context outside every scope), `Authentication` and its tokens, users (`UserDetails`, `User.withUsername`, `UserDetailsService`, `InMemoryUserDetailsManager`), `AuthenticationManager`, `ProviderManager` and `DaoAuthenticationProvider` (no user enumeration by message or timing, hashes upgraded at login, hashing on another isolate), authentication events. Password encoders on Bouncy Castle's Dart port (`pointycastle`): Argon2 (the default), PBKDF2, scrypt and the delegating encoder, in Spring Security's formats (hashes checked both ways against Spring Security 7.1). Method security: `@PreAuthorize`, `@PostAuthorize`, `@Secured`, `@PreFilter` and `@PostFilter` on bean methods with SpEL (`hasRole`, `principal`, arguments, `returnObject`, `hasPermission`, beans), always on, every expression parsed at startup, run before `@Cacheable`; `RoleHierarchy`, `GrantedAuthorityDefaults`. Tests: `withMockUser`, `withAuthentication`, `withAnonymousUser`.
