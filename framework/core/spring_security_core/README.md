# spring_security_core

**Documentation:** [farum-azula.org/components/spring-security-core](https://farum-azula.org/components/spring-security-core)

The part of security that does not depend on HTTP: who is logged in,
users and their password hashes, and access rules on bean methods
(`@PreAuthorize`, `@PostAuthorize`, `@Secured`, `@PreFilter`,
`@PostFilter`, and the JSR-250 `@RolesAllowed`, `@PermitAll` and
`@DenyAll`).

Use it when an application must know its user and check what that user
may do, wherever the call comes from: a web request, a scheduled job, a
button in a Flutter app. The rules sit on the methods they protect, in one
line each, instead of `if` checks spread over the code. Passwords are
stored as slow, salted hashes in the same formats as Spring Security, so a
Dart and a Java service can share a user table.

On a server, list
[`spring_boot_starter_security`](../../starters/spring_boot_starter_security/README.md)
instead: it brings this package and adds the filter chain that logs in
the user of each request. In a Flutter app, or a program without HTTP,
this package alone is enough.

```yaml
dependencies:
  spring_security_core: ^0.12.0
```

It brings and re-exports `spring_boot_dart` and the logging starter, so an
application lists it (or the security starter) alone. Method security
needs the proxies that `spring_core_dart_generator` writes, so the
application also has the generator and `build_runner` as dev
dependencies.

*In the guides:* [server, 4. Security](https://github.com/farum-azula/spring_core_dart/tree/main/example/server_guide#4-security), [app, 7. Login & roles](https://github.com/farum-azula/spring_core_dart/tree/main/example/flutter_guide#7-login--roles).

## Method security

An annotation on a bean method says who may call it. The check runs
before (or after) every call, whatever the caller is:

```dart
@Service()
class OrderService {
  // Admins cancel any order, other users only their own.
  @PreAuthorize("hasRole('ADMIN') or #order.owner == principal.username")
  Future<void> cancel(Order order) async { ... }

  // Whether the caller may see the order depends on what was loaded.
  @PostAuthorize('returnObject.owner == authentication.name')
  Future<Order> find(String id) => orders.load(id);

  // A plain list of roles is the whole rule.
  @Secured(['ROLE_SUPPORT'])
  Future<void> refund(String id) async { ... }

  // Each user gets only their own orders out of the list.
  @PostFilter('filterObject.owner == authentication.name')
  Future<List<Order>> all() => orders.all();
}
```

Spring (Java):

```java
@PreAuthorize("hasRole('ADMIN') or #order.owner == principal.username")
public void cancel(Order order) { ... }
```

| Annotation | What it does |
|---|---|
| `@PreAuthorize(expression)` | runs the method only when the expression is `true` |
| `@PostAuthorize(expression)` | hands the result (`returnObject`) to the caller only when the expression is `true`; the method has already run, so use it for reads, not changes |
| `@Secured([...])` | runs the method only when the user has one of the listed authorities, written in full (`ROLE_ADMIN`, `books:write`) |
| `@PreFilter(expression)` | removes from a collection argument the elements (`filterObject`) for which the expression is `false`; with several collection parameters, `filterTarget` names one |
| `@PostFilter(expression)` | removes from the returned `List`, `Set` or `Map` the elements for which the expression is `false`; any other result type fails the call |
| `@RolesAllowed([...])` | JSR-250: runs the method only when the user has one of the listed roles, written without the prefix (`ADMIN` is `ROLE_ADMIN`) |
| `@PermitAll()`, `@DenyAll()` | JSR-250: every caller may / no caller may run the method |

What happens on a call:

- no authentication in the security context at all: the call fails with
  `AuthenticationCredentialsNotFoundException`, before any expression
  runs;
- an expression that says no: `AccessDeniedException`;
- an expression that fails or does not give a `bool`: `ArgumentError`, and
  the method does not run.

A synchronous method throws; an `async` method returns a failed `Future`,
and with `@PreAuthorize` its body never runs. This package knows nothing
of HTTP: in a web application, `spring_boot_starter_security` turns these
exceptions into `401` and `403` answers.

What an expression can use:

| In the expression | Is |
|---|---|
| `hasRole('ADMIN')`, `hasAnyRole('A', 'B')`, `hasAllRoles('A', 'B')` | the user has `ROLE_ADMIN` / one of the roles / all of them; a `RoleHierarchy` bean applies |
| `hasAuthority('SCOPE_read')`, `hasAnyAuthority(...)`, `hasAllAuthorities(...)` | the user has the authority / one of them / all of them |
| `isAuthenticated()`, `isFullyAuthenticated()`, `isAnonymous()` | how the user logged in |
| `permitAll`, `denyAll` | always / never |
| `principal`, `authentication` | the user (`principal.username`), the `Authentication` (`authentication.name`) |
| `#order`, `#p0`, `#a0` | the arguments, by name and by position |
| `returnObject`, `filterObject` | the result (`@PostAuthorize`), the element (`@PreFilter`, `@PostFilter`) |
| `hasPermission(#order, 'cancel')` | asks the `PermissionEvaluator` bean; denies when there is none |
| `@shop.isOpen()` | a bean, whose class must be `@Introspected` |

Classes of the bean's own package used by the method (`Order` above) are
readable in expressions without `@Introspected`. The password of a `User`
and the credentials of an `Authentication` are never readable.

How the checks run:

- **Through the bean's proxy**, as in Spring: a call from inside the bean
  (`this.cancel(...)`) is not checked.
- **Always on.** Spring needs `@EnableMethodSecurity`, and
  `securedEnabled = true` and `jsr250Enabled = true` for `@Secured` and
  the JSR-250 annotations; here the dependency is enough for all of them,
  so an annotation is never silently ignored. A bean with such annotations
  that cannot be proxied (a `final` class, for example) fails the startup
  instead of running unchecked.
- **Compiled by the build.** Each expression is compiled to Dart with the
  method's types (`#order.owner` reads the argument as an `Order`): a
  misspelt argument or member (`#ordr`, `#order.ownr`) is a build error
  with a suggestion, and the check runs as plain Dart. A property of a
  value the build sees as `Object` (`principal.username`, the `principal`
  being any object) is read by its name through the property accessors of
  the interpreter's context, so it reads what the interpreter would read
  and fails as it fails. What the build does not compile (`hasAnyRole`,
  `hasPermission`, a method of a value of type `Object`) is interpreted at
  each call and parsed at startup, so a typo there stops the application
  instead of opening the method. A compiled check that throws is evaluated again by the
  interpreter, whose answer is final: compiled and interpreted checks
  grant, deny and fail alike.
- **Before every other advice.** `@Cacheable`, `@Validated` and the
  application's aspects run only for an authorized call, so a cached result
  is never returned to a caller who may not call the method. `@Retryable`
  too: a denied call is checked once and never retried (Spring retries
  first), and an `AuthenticationException` or `AccessDeniedException` the
  method throws is never retried either.
- **On the class**, an annotation applies to every method without one of
  the same kind (not to getters and setters). Each kind is found on its
  own, the method's first, then the nearest class's, as in Spring, and
  every one that applies must grant: a class `@PreAuthorize` still applies
  to a method that has only a `@Secured` or a `@PermitAll`. `@RolesAllowed`,
  `@PermitAll` and `@DenyAll` are one kind, so a `@PermitAll` method opens
  one method of a `@RolesAllowed` or `@DenyAll` class; two of them on one
  method fail the startup.
- **In order:** `@PreFilter`, `@PreAuthorize`, `@Secured`, the JSR-250
  annotation, the method, `@PostFilter`, `@PostAuthorize`.

### Names of your own in expressions

An `EvaluationContextExtension` bean (spring_core_dart's) adds names to the
expressions of method security, and to every other expression of the
framework: the cache keys, the queries, the rate limit keys. Its
`properties` are read and its `functions` called by a bare name, the
members of its `rootObject` are bare names too, and its `customize` makes
the members of other classes readable (your principal class, say):

```dart
import 'package:spring_security_core/spring_security_core.dart';

/// The tenant of the current request; a filter of the application sets it.
@Component()
class TenantHolder {
  String current = 'default';
}

/// Every expression reads `tenant`, the tenant of the current request.
@Component()
class TenantExtension extends EvaluationContextExtension {
  TenantExtension(this.holder);

  final TenantHolder holder;

  @override
  String get extensionId => 'tenancy';

  @override
  Map<String, Object?> get properties => {'tenant': holder.current};
}

class Document {
  Document(this.tenant, this.title);

  final String tenant;
  final String title;
}

@Service()
class DocumentService {
  final archived = <String>[];

  /// Archives a document of the current tenant only.
  @PreAuthorize('#document.tenant == tenant')
  Future<void> archive(Document document) async =>
      archived.add(document.title);
}
```

The same handler built by hand takes the extensions in its constructor:

```dart
final handler = MethodSecurityExpressionHandler(
  extensions: [TenantExtension(TenantHolder())],
);
```

The build reads from the extension's code that `tenant` is its own (the
literal keys of `properties`): an expression that uses it is interpreted
at each call, the others are still compiled, and a misspelt `tenat` is
still a build error. Keys the code cannot show (read from the
configuration) are declared with `@SpelContributes`; without it, every name
the build does not know is left to the interpreter. Its id here is
`tenancy`, not `tenant`: as in Spring Data, a bare name that is an
extension's id is the extension itself, before any property. An extension may not give
a name of Spring Security's (`hasRole`, `principal`, `returnObject`, `this`
and the others of `MethodSecurityExpressionHandler.reservedNames`): the
build refuses one it sees, and the start one only the extension's values
show. The extensions are read when the first expression needs them, so the
beans they depend on are still advised.

### Roles, authorities and the role hierarchy

An authority is a name, compared exactly (`role_admin` is not
`ROLE_ADMIN`); a role is an authority with the prefix `ROLE_`.
`hasRole('ADMIN')`, `hasAnyRole`, `hasAllRoles` and
`@RolesAllowed(['ADMIN'])` add the prefix; `hasAuthority`, the any- and
all-of forms and `@Secured` take full names. For authorities named
without it (plain `ADMIN` from a directory), declare a
`GrantedAuthorityDefaults('')` bean, or another prefix.

| Written | Looks for (default prefix) |
|---|---|
| `hasRole('ADMIN')`, `hasRole('ROLE_ADMIN')` | `ROLE_ADMIN` (as in Spring, `hasRole` and `hasAnyRole` take a written prefix off once) |
| `hasRole('ROLE_ROLE_ADMIN')`, `hasAllRoles('ROLE_ADMIN')` | an error that fails the call: still prefixed (`hasAllRoles` takes nothing off) |
| `@RolesAllowed(['ROLE_ADMIN'])` | `ROLE_ROLE_ADMIN`: the prefix is put before the name as it is |
| `hasAnyRole()`, `hasAnyAuthority('a', 'a')`, `hasAllAuthorities()`, `hasRole('A', 'B')` | an error that fails the call, as Spring refuses them |

A `RoleHierarchy` bean says which authorities a role brings, for every
check (expressions, `@Secured`, `@RolesAllowed`, and the web starter's
rules). The names are any authorities, so a role can bring permissions
that are no roles. A rule works one way: `books:write` gives nobody
`ROLE_ADMIN`. A cycle fails the startup.

```dart
@Bean()
RoleHierarchy roleHierarchy() => RoleHierarchyImpl.fromHierarchy('''
  ROLE_ADMIN > ROLE_EDITOR
  ROLE_EDITOR > ROLE_READER
  ROLE_ADMIN > books:write
''');

// The same roles with the builder, which adds the prefix to every name
// (also to one that has it: role('ROLE_ADMIN') is ROLE_ROLE_ADMIN).
@Bean()
RoleHierarchy roleHierarchy() => RoleHierarchyImpl.withDefaultRolePrefix()
    .role('ADMIN').implies(['EDITOR'])
    .role('EDITOR').implies(['READER'])
    .build();
```

Spring (Java):

```java
@Bean
static RoleHierarchy roleHierarchy() {
  return RoleHierarchyImpl.withDefaultRolePrefix()
      .role("ADMIN").implies("EDITOR")
      .role("EDITOR").implies("READER")
      .build();
}
```

`RoleHierarchyImpl.withRolePrefix('')` builds rules between names of any
kind. In `fromHierarchy` text every `>` needs a space or tab on each side:
`ROLE_A>ROLE_B` fails the startup (Spring skips such a line without a
word).

## Who is logged in

Every check reads the user from the current security context, so code
never passes the user around:

```dart
final authentication = SecurityContextHolder.getContext().authentication;
```

The context is kept per `Zone`, Dart's counterpart of Java's thread-local
storage. On a server the security starter gives each request its own
scope, so a request sees only its user, also after an `await`. Outside
every scope there is one context for the whole program: in a Flutter app,
that is the logged-in user.

```dart
// A Flutter app logs the user in and keeps the result.
final result = await authenticationManager.authenticate(
  UsernamePasswordAuthenticationToken.unauthenticated(name, password),
);
SecurityContextHolder.setContext(SecurityContextImpl(result));
```

`SecurityContextHolder.runWithContext(body, context)` runs work as a given
user, in a scope of its own: a nightly job that calls secured services as
a system user, or a test. The context stays current in `body` and in
everything it starts, and is gone afterwards.

The strategy behind the holder can be replaced
(`setContextHolderStrategy`), but rarely needs to be. Note that with
`GlobalSecurityContextHolderStrategy`, `runWithContext` puts the previous
context back as soon as `body` returns, so for an `async` body at its
first `await`.

**How the user logged in.** The logins add a factor authority, Spring
Security 7's `FactorGrantedAuthority`, to the user's authorities:
`FACTOR_PASSWORD` for a password (`DaoAuthenticationProvider`),
`FACTOR_BEARER` for a bearer token and `FACTOR_AUTHORIZATION_CODE` for an
OAuth 2.0 login (the security and Flutter security starters). Each knows
when it was issued (`issuedAt`), and a rule asks for it as for any
authority:

```dart
@PreAuthorize("hasAuthority('FACTOR_PASSWORD')")
Future<void> changeEmail(String email) async { ... }
```

```dart
http.authorizeHttpRequests((auth) => auth
    .requestMatchers('/account/**').hasAuthority('FACTOR_PASSWORD')
    .anyRequest().authenticated());
```

**A changed copy of the authentication.** `Authentication.toBuilder()`
(Spring Security 7) gives a builder that starts from the current one: add
a factor the user just proved, change the details, and build. The
built-in tokens keep their type (a `UsernamePasswordAuthenticationToken`
builds a `UsernamePasswordAuthenticationToken`, and so do
`PreAuthenticatedAuthenticationToken`, `TestingAuthenticationToken`, the
OAuth2 client's `OAuth2AuthenticationToken` and the security starter's
`JwtAuthenticationToken`); any other builds a plain authentication with
the same values (`AuthenticationBuilder.of`, Spring's
`SimpleAuthentication`).

```dart
final current = SecurityContextHolder.getContext().authentication!;
final withOtt = current
    .toBuilder()
    .authorities(
      (all) => all.add(
        FactorGrantedAuthority.fromAuthority(
          FactorGrantedAuthority.ottAuthority,
        ),
      ),
    )
    .build();
SecurityContextHolder.setContext(SecurityContextImpl(withOtt));
```

To hear about logins and logouts, wrap the strategy in a
`ListeningSecurityContextHolderStrategy` with
`SecurityContextChangedListener` instances (Spring Security's names): each
`setContext` and `clearContext` hands them a `SecurityContextChangedEvent`
with the contexts before and after. `spring_boot_starter_flutter_security`
does this so that widgets follow the logged-in user.

## The user in repository queries

With [`spring_boot_starter_data`](../../starters/spring_boot_starter_data/README.md)
in the application too, the expressions of repository queries (`:#{...}`
in a `@Query`, or in a store's own query such as the Supabase starter's
`@PostgrestQuery`) read the current user with the names of `@PreAuthorize`:
`authentication`, `principal`, `hasRole(...)`, `hasAuthority(...)`,
`isAuthenticated()` and the other functions of the table above. This is
Spring Security's `SecurityEvaluationContextExtension` (of
`spring-security-data`), which Spring Boot registers when Spring Data is
there too. This package's auto-configuration registers it, the bean
`securityEvaluationContextExtension`, as an `EvaluationContextExtension`
of spring_core_dart: the cache keys (`@Cacheable('notes', key:
'authentication?.name')`) and the rate limit keys read the user the same
way. Neither package depends on the other.

```dart
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_security_core/spring_security_core.dart';

@Table('notes')
class Note {
  Note({required this.owner, required this.text, this.id});

  @Id()
  int? id;

  String owner;
  String text;
}

abstract interface class NoteRepository
    implements ListCrudRepository<Note, int> {
  /// The notes of the current user.
  @Query('select * from notes where owner = :#{authentication?.name}')
  Future<List<Note>> findMine();

  /// Every note for an editor, their own for anyone else.
  @Query(
    "select * from notes where :#{hasRole('EDITOR')} "
    'or owner = :#{principal.username}',
  )
  Future<List<Note>> findVisible();
}

@Service()
class NightlyReport {
  NightlyReport(this.notes);

  final NoteRepository notes;

  /// The notes the report user sees, whoever started the job.
  Future<List<Note>> run(Authentication reporter) =>
      SecurityContextHolder.runWithContext(
        notes.findVisible,
        SecurityContextImpl(reporter),
      );
}
```

Each call reads the user of its own security context (see
[Who is logged in](#who-is-logged-in)): two requests at once each get
their own rows, and nothing is kept from one call to the next. With no
user, `authentication` and `principal` are `null` and
`isAuthenticated()` is `false`. The functions decide as in
`@PreAuthorize`, with the same `RoleHierarchy`, `GrantedAuthorityDefaults`,
`PermissionEvaluator` and `EvaluationContextExtension` beans (Spring
Boot's extension uses the defaults).

The build compiles `authentication`, `principal`, `hasRole`,
`hasAuthority`, `isAuthenticated()`, `isFullyAuthenticated()`,
`isAnonymous()` and `isRememberMe()` into Dart, and a property of the
`principal` (an `Object` to the build: `principal.username`) into a read
by its name through the interpreter's property accessors; the any- and
all-of functions, `hasPermission` and the methods of the `principal` are
interpreted at each call. A misspelt name is a
build error with a suggestion (`'principl'; did you mean 'principal'?`).
`authentication` is `null` without a user: `authentication?.name` is
`null` then, and `authentication.name` fails the call with the
interpreter's error, as in Spring. Without this package, the build error
says that `authentication` is Spring Security's and which dependency gives
it.

The extension is a plain object, whose handler is asked for when an
expression first needs it. A `RepositoryFactory` built by hand takes it in
its `extensions`, and an expression evaluated by hand sees the same names:

```dart
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_security_core/spring_security_core.dart';

RepositoryFactory notesFactory(
  RelationalMappingContext mappingContext,
  MethodSecurityExpressionHandler expressionHandler,
) => RepositoryFactory(
  mappingContext: mappingContext,
  converter: EntityConverter(),
  extensions: [SecurityEvaluationContextExtension(() => expressionHandler)],
);

Object? evaluate(String expression) {
  final extension = SecurityEvaluationContextExtension(
    MethodSecurityExpressionHandler.new,
  );
  final context = StandardEvaluationContext(extension.rootObject);
  extension.customize(context);
  return SpelExpressionParser().parseExpression(expression).getValue(context);
}
```

`SecurityEvaluationContextExtension(() => handler, authentication: user)`
gives every evaluation that user instead of the current one, as Spring's
constructor with an `Authentication` does. The bean goes with this
package's auto-configuration, as Spring Boot's goes with
`SecurityAutoConfiguration`: with `springSecurityCoreAutoConfiguration`
left out (`spring.autoconfigure.exclude`), there is no extension, and a
query compiled for it stops the start, naming it (the data starter's
startup checks; without them, its call fails with the interpreter's
error).

## The login of a client application

A client application (a Flutter app, a command-line tool) has one user,
logged in by some provider: an OAuth 2.0 / OpenID Connect provider, a
backend-as-a-service (Supabase, say), a login of your own. How the user
logs in differs; what the rest of the application needs does not. This
package has that common part as interfaces only, without any provider or
platform code, so they can be used anywhere Dart runs:

| Interface | What it is |
|---|---|
| `LoginSession` | The current login: `authentication`, `isLoggedIn`, `authenticationChanges` (a stream), `accessToken()` (a token that is not about to expire, refreshed when needed; `null` when logged out), `restore()` after a restart, `logout()` |
| `SecretStore` | Where the login's tokens are kept between runs: strings by key. `InMemorySecretStore` is the one for tests and for platforms without secure storage |
| `AuthorizationWindow` | The provider's login page in the system's login window, and the redirect back; throws `AuthorizationCancelledException` when the user closes it |
| `OAuth2Token` | What every token has: `tokenValue`, `issuedAt`, `expiresAt` (Spring's `OAuth2Token`); the OAuth2 client's tokens and the security starter's `Jwt` implement it |

```dart
// Written once, for any provider: the user's token on a request.
Future<Map<String, String>> userHeaders(LoginSession session) async {
  final token = await session.accessToken();
  return {if (token != null) 'authorization': 'Bearer $token'};
}
```

`spring_boot_starter_flutter_security` has the platform implementations
(the Keychain and the Keystore behind `SecretStore`, the system's login
windows behind `AuthorizationWindow`) and re-exports these types. Spring
has no `LoginSession`, `SecretStore` or `AuthorizationWindow`: Spring
Security logs in the users of a server.

## Users and passwords

| Type | What it is | Spring |
|---|---|---|
| `UserDetails`, `User.withUsername(...).password(...).roles([...]).build()` | a user: name, password hash, authorities, account flags | `User` |
| `UserDetailsService`, `InMemoryUserDetailsManager` | loads a user by name; you write one over your user table | the same |
| `AuthenticationManager`, `ProviderManager`, `DaoAuthenticationProvider` | checks a login and returns the authenticated user | the same |
| `PasswordEncoderFactories.createDelegatingPasswordEncoder()` | the recommended encoder: writes `{argon2}` hashes, reads every supported one | the same, with BCrypt as default there |
| `Argon2PasswordEncoder`, `Pbkdf2PasswordEncoder`, `SCryptPasswordEncoder` | one algorithm each, Spring's formats and defaults | the same |

With a `UserDetailsService` bean, the auto-configuration builds the
`AuthenticationManager`: a `DaoAuthenticationProvider` over it, with the
`PasswordEncoder` bean or, without one, the delegating encoder. With
`AuthenticationProvider` beans, it is a `ProviderManager` over all of
them. An application that declares its own `AuthenticationManager` keeps
it.

```dart
// Registration: store the hash, never the password.
final encoder = PasswordEncoderFactories.createDelegatingPasswordEncoder();
final stored = encoder.encode(form.password); // {argon2}$argon2id$v=19$...
```

What `DaoAuthenticationProvider` guarantees, as Spring's does:

- an unknown user and a wrong password fail the same way
  (`BadCredentialsException`), and an unknown user still checks the
  password against a dummy hash, so neither the answer nor its time tells
  whether the user exists;
- locked, disabled and expired accounts fail before the password check,
  an expired password after it;
- a stored hash that no encoder understands (such as `{bcrypt}`) fails as
  a wrong password, with a warning in the log; it never logs in;
- a hash made with older settings (another `{id}`, weaker parameters) is
  re-hashed after a successful login and stored through a
  `UserDetailsPasswordService` bean, or the user service itself when it is
  one;
- the authenticated user has their authorities and `FACTOR_PASSWORD`,
  issued at the login, as in Spring Security 7.

Hashing a password takes hundreds of milliseconds of CPU. On the Dart VM
the login's password check runs on another isolate, so a login does not
stop the server's other requests; on the web it runs in place. The
re-hash of an upgraded password runs on the main isolate.

**Events:** every login publishes `AuthenticationSuccessEvent` or a
failure event (`AuthenticationFailureBadCredentialsEvent`,
`AuthenticationFailureLockedEvent`, ...) as an application event. Listen
to them to lock accounts or slow clients down: the packages do not count
attempts themselves.

## Tests

`package:spring_security_core/testing.dart` runs code as a given user, in
a scope of its own, so tests running at the same time do not see each
other's user. The checks run in the bean's proxy, so the tests call the
`OrderService` bean of the application. As functions, with
`springBootTest`:

```dart
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_security_core/spring_security_core.dart';
import 'package:spring_security_core/testing.dart';
import 'package:test/test.dart';

import '../bin/spring_gen/main.spring.dart'; // the generated springApplication

void main() {
  final app = springBootTest(springApplication);

  test('admins cancel any order', () async {
    final orders = app.getBean<OrderService>();
    await withMockUser(() => orders.cancel(order), roles: ['ADMIN']);
  });

  test('users cannot cancel orders of others', () async {
    final orders = app.getBean<OrderService>();
    await expectLater(
      withMockUser(() => orders.cancel(othersOrder)), // user, ROLE_USER
      throwsA(isA<AccessDeniedException>()),
    );
  });
}
```

The same as a test class:

```dart
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_security_core/spring_security_core.dart';
import 'package:spring_security_core/testing.dart';
import 'package:test/test.dart';

import 'spring_gen/orders.test.spring.dart'; // generated from test/orders_test.dart

@SpringBootTest()
class OrdersTest {
  @Autowired()
  late OrderService orders;

  @Test()
  Future<void> adminsCancelAnyOrder() =>
      withMockUser(() => orders.cancel(order), roles: ['ADMIN']);

  @Test()
  Future<void> usersCannotCancelOrdersOfOthers() => expectLater(
    withMockUser(() => orders.cancel(othersOrder)), // user, ROLE_USER
    throwsA(isA<AccessDeniedException>()),
  );
}

void main() => runSpringTests();
```

`withMockUser` takes `username`, `roles` or `authorities`;
`withAuthentication(body, authentication)` takes any `Authentication`
(your own `UserDetails`, a JWT); `withAnonymousUser(body)` runs as the
anonymous user a web request without a login has. Spring's counterparts
are the `@WithMockUser`, `@WithSecurityContext` and `@WithAnonymousUser`
annotations.

### One user never sees another's

A server runs every request on one event loop: at each `await` another
request goes on. A user is kept apart from the others only while
everything that knows the user lives in the request's scope. A bean that
remembers the user in a field, a cache whose key has no user in it, a
result shared between callers: each of them hands one user what belongs
to another, and only when two requests overlap.
`withMockUsersAtOnce` makes them overlap:

```dart
test('everybody gets their own orders', () async {
  final found = await withMockUsersAtOnce(
    ['ada', 'bob', 'eve'],
    (username) => orders.mine(),
  );
  for (final MapEntry(key: username, value: results) in found.entries) {
    for (final orders in results) {
      expect(orders.map((o) => o.owner).toSet(), {username});
    }
  }
  expect(programWideAuthentication(), isNull);
});
```

It runs the body as each user `rounds` times (10 by default), all at
the same time, the calls starting a few turns of the event loop apart
in a changing pattern, and returns what every call gave, by user. With
`MockMvc`, make the request in the body
(`mvc.perform(... ..with_(user(username)))`).
`programWideAuthentication()` is the authentication left outside every
scope: `null` on a server unless the application means otherwise.
Spring's test support has no counterpart: a thread per request hides
what a single event loop shows.

## Differences from Spring Security

- `ZoneSecurityContextHolderStrategy.onProgramWideAuthentication` and
  `programWideAuthentication` report an authentication set outside every
  scope; Spring has no such report (a `ThreadLocal` left set on a pooled
  thread is found there with a debugger). Nothing is refused: setting it
  works as before.

- **BCrypt** (Spring's default `{bcrypt}`) is not available: there is no
  vetted Dart implementation, and cryptography is not written here by
  hand ([docs/security.md](../../../docs/security.md)). New hashes are
  `{argon2}`, which Spring checks too; a `{bcrypt}` hash fails with an
  error saying so.
- **Hashes move between Java and Dart.** Argon2, PBKDF2 and scrypt use
  Bouncy Castle's Dart port (`pointycastle`, a third-party package
  [to be replaced](../../../docs/dependencies.md#pointycastle-third-party-to-be-removed)),
  like Spring's Java encoders, and their hashes verify both ways (checked
  against Spring Security 7.1 by `tool/security_reference`). One
  exception: in the delegating encoder, `{pbkdf2}` means the
  `@SpringSecurity_v5_8` settings here, while Spring 6 and later read it
  with the older v5_5 settings. Java hashes stored as `{pbkdf2}` may
  therefore not verify here; `{pbkdf2@SpringSecurity_v5_8}` hashes do.
- **Method security is always on** (no `@EnableMethodSecurity`, no
  `securedEnabled` or `jsr250Enabled`), and unproxied annotated beans fail
  the startup.
- **Beans called from expressions** (`@shop.isOpen()`) need
  `@Introspected`, since there is no reflection.
- **`SecurityEvaluationContextExtension`** takes the
  `MethodSecurityExpressionHandler`, so the role hierarchy, the role
  prefix, the permission evaluator and the extensions of `@PreAuthorize`
  apply in queries too; Spring Boot's bean of
  `SecurityDataConfiguration` is made with the defaults. Its root is a
  `MethodSecurityExpressionRoot` (Spring: a `SecurityExpressionRoot`), and
  this package's auto-configuration registers it whether the data starter
  is there or not (Spring Boot: `@ConditionalOnClass`), since the cache
  keys and the rate limit keys read it too.
- **Method security expressions are compiled by the build** (Spring
  compiles SpEL to bytecode at run time, and only with its compiler turned
  on: `spring.expression.compiler.mode`, off by default). An
  `EvaluationContextExtension` adds names to them, where Spring customizes
  the `MethodSecurityExpressionHandler` bean; one that gives a name of
  Spring Security's (`hasRole`) fails the build or the start.
- **The context is kept per `Zone`**, not per thread.
- **`Authentication.toBuilder()` has no default** (a Dart interface has
  none): a class that implements `Authentication` directly returns
  `AuthenticationBuilder.of(this)`, as Spring's default does; one that
  extends `AbstractAuthenticationToken` inherits it. The builder's
  `authorities` gets a `Set` (Spring: a `Collection`).
- **Multi-factor authorities**: the logins add their factor as Spring
  Security 7 does (`FACTOR_PASSWORD`, `FACTOR_BEARER`,
  `FACTOR_AUTHORIZATION_CODE`), but a caller who misses a required factor
  is not asked to log in again (Spring's 401 of
  `@EnableMultiFactorAuthentication`): a check for a factor denies (403)
  like any other. A factor authority satisfies only a check for its own
  name, and the role hierarchy adds nothing to it unless a rule says so.

Where an authority check here is **stricter** than Spring Security 7.2
(each one denies, or fails the startup or the call, where Spring lets the
call through); everything else decides as Spring does, which
`test/authorities_test.dart`, `test/authorities_app_test.dart` and the
security starter's differential test (against Spring Security 7.2) show:

- No authentication in the context fails every secured call before any
  check, `permitAll` and `@PermitAll` too; Spring reads it only when a
  check needs it.
- An expression that gives `null` fails the call; Spring abstains, and the
  call goes through.
- An empty `@Secured([])` denies every call; Spring abstains, and the call
  goes through. A `@Secured` naming an authority twice fails the startup;
  Spring fails each call.
- The any-of managers behind `@Secured`, `@RolesAllowed` and the web
  rules (`hasRole`, `hasAuthority` and their `Any` forms in
  `authorizeHttpRequests`) deny an `Authentication` whose
  `isAuthenticated` flag is `false`; Spring 7 checks only its authorities
  there. The expression functions of the same names (`@PreAuthorize`)
  follow Spring and read the authorities only; the all-of checks
  (`hasAllAuthorities`, `hasAllRoles`) need the flag in both places, as in
  Spring.
- A `fromHierarchy` line with a `>` not between spaces or tabs
  (`ROLE_A>ROLE_B`), or without a `>`, fails the startup; Spring skips it.
- Two annotations of one kind on one member (with those of what it
  overrides or implements) fail the startup; Spring takes the member's own
  over an interface's.

Not there yet (the full list:
[docs/security-spring-comparison.md](../../../docs/security-spring-comparison.md)):

- Annotation templates with parameters, `@AuthorizeReturnObject` and
  `@HandleAuthorizationDenied`.
- **Authorization events** (`AuthorizationDeniedEvent`): only the
  authentication events are published.
- **ACLs**: `hasPermission` needs your own `PermissionEvaluator`.
- **Users in a database or LDAP** (`JdbcUserDetailsManager`, LDAP
  providers): declare your own `UserDetailsService`.
- **Compromised password checking** (`CompromisedPasswordChecker`).

How the packages are shown to be safe: [docs/security.md](../../../docs/security.md) and
[roadmap/security_verification.md](../../../roadmap/security_verification.md).
