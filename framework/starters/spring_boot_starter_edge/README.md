# spring_boot_starter_edge

**Documentation:** [farum-azula.org/components/spring-boot-starter-edge](https://farum-azula.org/components/spring-boot-starter-edge)

The same Spring Boot for Dart application as a **function**: on Supabase
Edge Functions, Cloudflare Workers, AWS Lambda, Deno Deploy, Netlify Edge
Functions and Vercel Functions. The application is compiled to JavaScript
(or WebAssembly) and answers through the platform's fetch API
instead of a socket; controllers, filters, Spring Security, HTTP clients
and the other starters are those of a server.

Spring's counterparts: the serverless Java container
(`SpringBootLambdaContainerHandler`) and the adapters of Spring Cloud
Function.

```yaml
dependencies:
  spring_boot_starter_edge: ^0.12.6   # brings and exports the web starter
```

```dart
import 'package:spring_boot_starter_edge/spring_boot_starter_edge.dart';

import 'spring_gen/main.spring.dart';

@RestController()
class BooksController {
  @GetMapping('/books')
  Future<List<Book>> list() => books.all();
}

@SpringBootApplication()
void main() => runFetchApplication(() => springApplication);
```

```bash
dart run build_runner build
dart run spring_boot_starter_edge:build --platform supabase --name api
```

Run with `dart run bin/main.dart`, the same `main` starts an ordinary
server on `server.port`: that is how a function is developed and debugged.

## Building

`dart run spring_boot_starter_edge:build` compiles the application
(`dart compile js -O2 -DSPRING_ALL_PLATFORMS=true -Ddart.vm.product=true
-Dspring.main.cloud-platform=<platform>`) and writes the entry file of the
platform next to it. `dart.vm.product`
makes it a release build for the build switches, as `dart compile exe`
and `flutter build --release` are: the debug part of the application (the
startup checks, the statement logging a profile could turn on, the
hot-reload entry points) is left out. `--debug` keeps it. A plain
`dart compile js` or `wasm` defines no `dart.vm.product`: for the build
switches it is a debug build. Nothing of it is written by hand, and
nothing of it is committed.

The platform is compiled in as `spring.main.cloud-platform`: `supabase`,
`cloudflare`, `aws-lambda` (for `--platform aws`), `deno-deploy` (for
`deno`), `netlify`, `vercel`. So `CloudPlatform.getActive`,
`@ConditionalOnCloudPlatform` and `EdgeRuntime.platform` know it on every
platform, where most set no variable to detect it by.

Before it compiles, the build checks the function against its platform
and stops with one report of every problem (exit code 1; an
`EdgeBuildCheckException` from `EdgeBuild.run`), nothing compiled:

- `spring.main.cloud-platform` set to another platform in the function's
  configuration (the files below `lib/resources/`, with the profiles a
  `-DSPRING_PROFILES_ACTIVE=...` activates) or in a `-D` definition;
- a bean that requires another platform (`@RequiresCloudPlatform`), of
  the application or of a starter module its build keeps
  (`spring_metadata.json`), when the configuration brings it in: its
  profiles and its `@ConditionalOnProperty`, `@ConditionalOnBooleanProperty`
  and `@ConditionalOnCloudPlatform` decide, the other conditions count as
  met. A bean with nothing that leaves it out is a problem too: put
  `@ConditionalOnCloudPlatform` on it.

```text
The function cannot be built for cloudflare:
- 'edgeEmbeddings' (package:app/src/edge_embeddings.dart:9) works only on
  supabase (@RequiresCloudPlatform), and the function is built for
  cloudflare (--platform cloudflare), where app.embeddings=edge brings it
  in: change that for this build (in a profile of its own, say), or build
  for supabase (--platform supabase).
```

The platform's variables are not known at build time, so a placeholder
counts with its default; what a variable decides is checked when the
function starts (`CloudPlatformRequirementException`). What the build
cannot decide (a condition whose arguments are no literals, a
configuration it cannot read) is printed as a warning.

| `--platform` | Written to | Files | Deploy |
|---|---|---|---|
| `supabase` | `supabase/functions/<name>/` | `index.ts`, `main.js`, `prelude.js` | `supabase functions deploy <name>` |
| `cloudflare` | `build/cloudflare/` | `worker.mjs`, `main.js`, `prelude.js`; `modules.js` and `modules/` with compiled modules; `wrangler.toml` in the application's directory (once) | `npx wrangler deploy` |
| `aws` | `build/aws/` | `index.mjs`, `main.cjs`, `prelude.js` | zip the directory; runtime Node.js 22, handler `index.handler` |
| `deno` | `build/deno/` | `main.ts`, `main.js`, `prelude.js` | Deno Deploy with `main.ts` as the entry point; anywhere else `deno run -A main.ts` (`PORT`) |
| `netlify` | `netlify/edge-functions/<name>/` | `index.js`, `main.js`, `prelude.js` | Netlify's build runs the command |
| `vercel` | `build/vercel/` | `index.mjs`, `main.cjs`, `prelude.js` | the function of a Vercel project (its `fetch` export) |

| Option | |
|---|---|
| `--name`, `-n` | The function's name, `api` by default. On Supabase and Netlify its directory, on Supabase also the first segment of its paths; the Worker's name in a new `wrangler.toml` |
| `--target`, `-t` | `js` (the default) or `wasm` |
| `--entry` | The Dart file with `main`, `bin/main.dart` by default |
| `--output`, `-o` | The function's directory |
| `--optimization` | The `-O` level of the compiler, 0 to 4, 2 by default |
| `--dart` | The `dart` that compiles; `dart` on the PATH by default. WebAssembly for Supabase needs that of Dart 3.13 |
| `--streaming` | AWS: a response-streaming handler (see below) |
| `--path` | Netlify: the paths the function answers, `/*` by default |
| `--debug` | Keeps the debug part of the application (no `-Ddart.vm.product=true`): the startup checks and the other modules a release build leaves out |
| `-D<name>=<value>` | A definition for the compiler; `-DSPRING_PROFILES_ACTIVE=...` activates profiles for the checks too |

A function with the web and security starters is about 1.8 MB of
JavaScript (0.6 MB gzipped); its context starts in 50 to 250 ms,
depending on the platform.

`package:spring_boot_starter_edge/build.dart` has the same build as code
(`EdgeBuild`), for build scripts and tests.

[A function from an empty directory to Supabase](doc/first-function.md)
is the whole way, step by step. [Deploying a function](doc/deploying.md) has the steps for Supabase,
Cloudflare and AWS, by hand and from GitHub Actions.

### WebAssembly

`--target wasm` compiles with `dart compile wasm` (WasmGC): `app.wasm`
(about 1.7 MB) with its `app.mjs`, and a small loader in place of the
script; the entry file is the same. The code of the application does not
change. The loader gives the module stand-ins for the JavaScript string
builtins (`wasm:js-string`), which Dart 3.14's module needs and the V8 of
Cloudflare's workerd does not have.

| Platform | WebAssembly |
|---|---|
| Supabase | compiled by Dart 3.13 only, until Supabase updates its Edge Runtime: it is Deno 2.1, whose V8 (13.0) lacks the WebAssembly exception handling (`exnref`) that `dart compile wasm` uses from Dart 3.14 on. Build with `--dart <the dart of a Dart 3.13 SDK>` (the build itself runs on any Dart; a later Dart is refused, saying so), and list the module in `config.toml`: `[functions.<name>] static_files = ["./functions/<name>/*.wasm"]` |
| Cloudflare | yes: wrangler compiles the module at deploy (a Worker may not at run time) |
| AWS Lambda (Node.js 22) | yes |
| Deno Deploy | yes |
| Netlify, Vercel | not checked |

### A deploy workflow

```bash
dart run spring_boot_starter_edge:workflow --platform supabase --name api
```

writes `.github/workflows/deploy-<name>.yml` into the repository of the
application: on every push to `main` (`--branch`) it runs the generator,
builds the function (`--target`) and deploys it. For `supabase`
(`supabase functions deploy`), `cloudflare` (`wrangler deploy`) and `aws`
(`aws lambda update-function-code`, with GitHub's OIDC). What it needs is
named in its first lines and comes from the repository's secrets and
variables; nothing secret is written. The file is yours afterwards
(`--force` replaces it). Deno Deploy, Netlify and Vercel deploy from the
repository themselves: give them the build command.

## The platforms

### Supabase Edge Functions

- The platform hands the function its requests at an address of its own
  (`https://<project>.supabase.co/functions/v1/api/books` arrives as
  `http://127.0.0.1:8081/api/books` behind the Supabase CLI's gateway).
  The entry gives the application the address the client called, from
  the headers the gateway sets, each read at its last value (the
  gateway's, after any a client sent): the scheme of `X-Forwarded-Proto`
  (`https` without one), the host and port of `X-Forwarded-Host` and
  `X-Forwarded-Port`, and the path with `/functions/v1` in front. The
  host must be one the function is called at: the project's (of
  `SUPABASE_URL`), on a local stack the machine's own (`localhost`,
  `127.0.0.1`, `[::1]`: the Supabase CLI's gateway; a local stack is one
  whose `SUPABASE_URL` is plain `http`, or on the machine's own host or
  an internal one, without a dot or under `.local`, `.localhost` or
  `.internal`; on a hosted project these hosts are a client's claim
  too), or one listed in the function's secret
  `SPRING_EDGE_PUBLIC_HOSTS` (comma-separated hosts, with a port when it
  is not the scheme's: a custom domain, `api.example.com`). Another host
  is a client's claim, which would point the links the application builds
  (a password reset, a confirmation) at its site: the application sees
  the project's address instead. The entry reads the secret before the
  application starts, so it is set in the function's environment
  (`supabase secrets set SPRING_EDGE_PUBLIC_HOSTS=api.example.com`), not
  in `application.yaml`. It sets `SERVER_CONTEXT_PATH` to
  `/functions/v1/<name>`, so the mappings are those of a server
  (`@GetMapping('/books')`) while `request.isSecure` (the `Secure`
  attribute of the session and CSRF cookies), the links the application
  builds and the paths of its cookies are those of the public address.
- The context starts while the instance loads.
- The function's environment is the application's environment: a secret
  `GREETING` is `${GREETING}`, and `SPRING_SUPABASE_AUTH_ISSUER` is
  `spring.supabase.auth.issuer`.
- With [`spring_boot_starter_supabase`](../spring_boot_starter_supabase/README.md):
  `spring.supabase.url`, `anon-key` and `service-role-key` default to
  `SUPABASE_URL`, `SUPABASE_ANON_KEY` and `SUPABASE_SERVICE_ROLE_KEY`, so
  the repositories (the REST path), Storage and the resource server need
  no configuration. Only the REST path: a function has no sockets, so no
  `spring.supabase.db.url`, no `@Transactional`.
- Set `verify_jwt = false` for the function in `supabase/config.toml`: the
  application checks the tokens itself (the resource server), and can then
  have endpoints open to everyone.
- **The anon key as a bearer token is no token.** The Supabase clients
  send the project's anon key as the bearer token of everyone who is not
  signed in. The key is public and names nobody, so such a request goes on
  without its `Authorization` header (`supabaseAnonKeyFilter`): an open
  endpoint answers it, a protected one answers 401. Nothing is gained by
  sending the key. `spring.edge.supabase.anon-key-as-anonymous: false`
  lets the resource server refuse it instead. The service role key is
  never a user's token: 401.
- On the local stack the functions reach the project at
  `http://kong:8000` while the tokens name `http://127.0.0.1:54321`: set
  `SPRING_SUPABASE_AUTH_ISSUER = "http://127.0.0.1:54321/auth/v1"` under
  `[edge_runtime.secrets]` of `config.toml`. Not needed on a hosted
  project.
- The address of the client is the address of the connection, which is
  the platform's gateway. A rate limit by address needs
  `spring.web.rate-limit.trusted-proxies`; a limit by user does not.

[`example/supabase/function`](../../../example/supabase/function) is such a
function.

### Cloudflare Workers

- The Worker's `env` arrives with a request, so the context starts with
  the first one. Its string values (`[vars]`, secrets) are the
  application's environment; bindings that are objects (KV, D1) are not
  properties.
- The address of the client is `CF-Connecting-IP`, which Cloudflare's
  network sets itself and replaces when a client sends it.
- `wrangler.toml` is written once into the application's directory, with
  the name, the built `worker.mjs` as `main` and today's compatibility
  date; after that it is yours (bindings, routes, cron triggers).
- **Compiled modules.** A Worker may not compile WebAssembly at run
  time. The build copies every `lib/resources/**/*.wasm` to `modules/`
  and writes `modules.js`, which imports them as modules of the Worker
  (wrangler compiles them at deploy) and registers them by their sha256
  under `Symbol.for("spring.wasm.modules")`; `worker.mjs` imports it
  first. [`spring_ffi_core`](../../core/spring_ffi_core/README.md) takes
  a module of its `resources:` location from there. Its bytes must be
  the bytes it runs, so the module declares its own memory maximum of at
  most its `memory` limit (Rust: `RUSTFLAGS="-C
  link-arg=--max-memory=<bytes>"`); a module fetched at run time cannot
  run on a Worker.
- **Bindings.** The bean `cloudflareBindings` gives the Worker's KV
  namespaces and D1 databases by the names of their bindings:

  ```dart
  Future<String?> theme() => bindings.kv('SETTINGS').get('theme');

  Future<List<Map<String, Object?>>> orders(String user) => bindings
      .d1('DB')
      .query('select id, total from orders where user = ?1', [user]);
  ```

  They arrive with a request: use them while one is handled, not in a
  constructor. Other kinds of bindings (queues, R2, Durable Objects) have
  no API here yet.
- **The rate limiter in D1.** With
  `spring.edge.cloudflare.rate-limit.database: DB` (the binding of a D1
  database) the rate limiter's counters are in that database
  (`D1RateLimitStore`: one atomic statement, the table created when it is
  missing), shared by every instance of the Worker. KV is no place for
  counters: its writes are not atomic.
- **Cron triggers** (`[triggers] crons` of `wrangler.toml`) run the
  application's `EdgeScheduledHandler` beans (see below).

### AWS Lambda

The entry answers the four HTTP triggers: a function URL and an API
Gateway HTTP API (payload 2.0), an API Gateway REST API (payload 1.0) and
an Application Load Balancer.

- The event becomes a request, the response the result the trigger
  expects: text as text, anything else as base64, cookies where the
  trigger wants them.
- The address of the client is the event's `sourceIp`; behind a load
  balancer, the last address of `X-Forwarded-For`, which the balancer
  adds itself.
- `process.env` is the application's environment.
- Behind a load balancer, turn on multi-value headers for the target
  group: without them the balancer reads one value per header, and a
  response with several cookies delivers only the last.
- A response is buffered by default: an event stream arrives when it
  ended. `--streaming` writes a response-streaming handler for a function
  URL with `InvokeMode: RESPONSE_STREAM`; then the body is sent while it
  is written.

### Deno Deploy, Netlify, Vercel

- `deno`: `main.ts` serves with `Deno.serve`; the address of the client
  is the address of the connection. Run by Deno in the starter's tests.
- `netlify`: an Edge Function for every path (`--path`); the address of
  the client is `context.ip`, the environment `Netlify.env`.
- `vercel`: a function with the web `fetch` export on the Node.js
  runtime; the address of the client is `x-real-ip`, which Vercel sets.

The entries of Netlify and Vercel are checked under the same runtimes
(Deno, Node) with stand-ins for what those platforms give a function,
not on the platforms themselves.

A container platform (Google Cloud Run, Azure Container Apps, Fly) needs
none of this: the application runs there as the ordinary server it is.

## What a function does differently

| | On a server | In a function |
|---|---|---|
| Start | once, when the process starts | once per instance, with its first request (Supabase, AWS: while it loads) |
| TLS, HTTP/2, compression, connection limits | `server.*` | the platform |
| `server.max-http-request-body-size`, `server.request-timeout` | applied | applied |
| A target with `%2F`, `%5C` or `%00` | 400 | 400 (`requestTargetProblem`, the same check) |
| A target with `.` or `..` segments | 400 | resolved by the platform before the function sees it (`/a/../b` arrives as `/b`), then routed and secured as that path; a rule in front of the function (a gateway route, a WAF) must be written with that in mind |
| `server.max-connections`, `server.max-concurrent-requests` | applied | not applied: the platform decides how many requests an instance takes |
| The address of the client | the peer of the socket | what the platform names; never a header a client can set |
| Server-sent events, downloads | streamed | streamed (AWS: with `--streaming`) |
| WebSocket endpoints | yes | no: `UnsupportedError` |
| Multipart uploads | on disk above a threshold | in memory |
| `dart:io`, isolates, a database driver | yes | do not compile to JavaScript: the compiler says so |
| Sessions | in memory | per instance: use tokens (`SessionCreationPolicy.stateless`) |

### Work after the answer

A platform may stop an instance as soon as its response is sent.
`EdgeRuntime.waitUntil` keeps it until the work ends:

```dart
@PostMapping('/orders')
Order place(@RequestBody() Order order) {
  runtime.waitUntil(mail.confirm(order)); // after the response
  return order;
}
```

`EdgeRuntime.waitUntil` on Supabase, `ctx.waitUntil` on Cloudflare,
Netlify and Vercel; on AWS the invocation ends when the work did. On a
server, and on Deno Deploy, the work just runs. `EdgeRuntime.runtime` is
the name the entry gave the function (`supabase`, `cloudflare`, `aws`,
`deno`, `netlify`, `vercel`), or `null` on a server; `EdgeRuntime.platform`
is the `CloudPlatform` the function runs on (`CloudPlatform.awsLambda` for
`aws`), the same as `CloudPlatform.getActive` everywhere in the
application.

### Listeners and `@Async` in a function

An event listener that is `async`, with or without `@Async`, goes on after
`publishEvent` returned, which in a function can be after the response
went out. In a function the starter keeps the instance until it ends: the
executor of `@Async` listeners (`applicationTaskExecutor`, an
`EdgeTaskExecutor`) and the tracker of the `Future` a listener returns
(`edgeBackgroundWorkTracker`) hand the work to `waitUntil` of the request
that published the event, and a failure is logged. Outside a request the
work just runs. Declaring your own `TaskExecutor` or
`BackgroundWorkTracker` bean replaces them; without
`spring.edge.runtime` the scheduling starter's executor is used as ever.

The starters hand their own background work to the same tracker: the
records a `BatchLogAppender` bean queues, the purge of the SQL rate limit
store, a background session compaction (`SessionAdvisors.of(workTracker:)`)
and the discussion menu of the Telegram commands. A token the CSRF filter
creates is saved before the response is complete, so it needs no tracker.

```dart
@Component()
class Cleanup {
  // After the response; the instance is kept until it ends.
  @EventListener()
  @Async()
  Future<void> onIssued(SomethingIssued event) async {
    await remove(event);
  }

  // The same without @Async: the rest of the method runs after
  // publishEvent returned, and is kept just as well.
  @EventListener()
  Future<void> onRevoked(SomethingRevoked event) async {
    await remove(event);
  }

  Future<void> remove(Object event) async {}
}

@RestController()
class IssueController {
  IssueController(this.events);
  final ApplicationEventPublisher events;

  @PostMapping('/issue')
  String issue() {
    events.publishEvent(const SomethingIssued());
    return 'accepted';
  }
}

final class SomethingIssued {
  const SomethingIssued();
}

final class SomethingRevoked {
  const SomethingRevoked();
}
```

### Work by a schedule

A timer does not outlive a request, so `@Scheduled` methods do not run
between requests. The platform's schedule does that work: it runs the
function, and the function calls every `EdgeScheduledHandler` bean.

```dart
@Component()
class NightlyReport implements EdgeScheduledHandler {
  NightlyReport(this.reports);
  final Reports reports;

  @override
  Future<void> onScheduled(EdgeScheduledEvent event) async {
    if (event.schedule == '0 3 * * *') {
      await reports.send();
    }
  }
}
```

- Cloudflare: a cron trigger; `event.schedule` is its expression.
- AWS: an EventBridge rule or schedule with the function as its target;
  `event.schedule` is the rule's ARN.
- Supabase: `pg_cron` calls an endpoint of the function over HTTP, which
  is an ordinary request. The Supabase starter does this for the
  `@Scheduled` methods themselves with `spring.supabase.scheduling.mode:
  pg-cron` (its README, "Scheduling on Supabase"): a migration its
  `schedules` command writes has pg_cron call each method at its times.

A handler that fails fails the run, after the other handlers ran.

### The warning list

What compiles but works differently is said once, when a function starts:

```
WARN  Running as a function; these work differently here:
  - the rate limiter counts in memory: every instance has its own counters, ...
  - @Scheduled Rates.refresh (PeriodicTrigger(fixedRate: 1:00:00.000000)): timers do not outlive a request; ...
  - cached values (bean 'cacheManager'): kept in the memory of each short-lived instance, ...
  - sessions (bean 'httpSessionRepository'): kept in the memory of each short-lived instance, ...
  - @ConcurrencyLimit (bean 'reports'): counts the calls of each short-lived instance, not of all of them; ...
```

Each line comes from an `EdgeWarningContributor` bean. The starter has
four: an in-memory rate limiter; every `@Scheduled` method (the beans
that are a `TimerDrivenWork`); every bean that keeps its state in the
memory of its instance (the beans that are an `IsolateLocalState`: the
in-memory caches and sessions; a cache kept elsewhere is not listed);
every bean with a `@ConcurrencyLimit` method (the limit counts the calls
of one instance). On Supabase, the line of a `@Scheduled` method names
`spring.supabase.scheduling.mode: pg-cron`; with that mode on, the
methods run on pg_cron's calls and are not listed.
Those two interfaces are `spring_core_dart`'s, and say nothing about a
platform: a pool of isolates warns about the same beans. A bean of the
contributor's type adds its own lines. `spring.edge.warnings: false`
turns the list off.

The list is a startup check: `edgeWarnings` and the four contributors
are in a module of their own
(`springBootStarterEdgeStartupChecksAutoConfiguration`), which the
generator puts into the build by `spring.main.startup-checks.enabled`:
`true` in every build, `false` in none (no code, so no list), not set in
debug builds only. The build is a release build unless
`--debug`, so a function has no list unless the key is `true`;
`spring.edge.warnings` (or `spring.main.startup-checks.enabled: false` at
run time) turns it off where it is in the build.

### The rate limiter

`spring.web.rate-limit.*` and `@RateLimiter` work as on a server, but an
instance's memory is not a place to count: use a shared store. With the
Supabase starter the default store is the project's database function
(`rate_limit_acquire`, called as the service role); in a Worker, a D1
database (`spring.edge.cloudflare.rate-limit.database`); elsewhere declare
a `RateLimitStore` bean. When the store fails, the request is refused
(`on-store-failure: deny`, the default).

The store is checked when the function starts, which is the first
request of an instance: the database function of the Supabase project is
called once, the D1 binding is asked for and its table created. A
function that was never migrated (`sql/rate_limit.sql` of the Supabase
starter) or a binding missing from `wrangler.toml` fails the start: the
request is answered 500, the log says what to run, and the next request
tries again. It costs one call to the store per cold start;
`spring.web.rate-limit.verify-store: false` skips it.

## Properties

| Property | Default | |
|---|---|---|
| `spring.edge.runtime` | — | The name of the platform's entry (`EdgeRuntime.runtime`), set by the entry file; read it, do not write it |
| `spring.main.cloud-platform` | the `--platform` of the build | The cloud platform (`EdgeRuntime.platform`), compiled in by the build; a configuration of another platform stops the build |
| `spring.edge.warnings` | `true` | The warning list at start, where the build has it (`spring.main.startup-checks.enabled`) |
| `spring.main.startup-checks.enabled` | debug builds | Read by the generator: `true` keeps the warning list in every build, `false` in none |
| `spring.edge.supabase.anon-key-as-anonymous` | `true` | The anon key as a bearer token is a request without a token |
| `spring.edge.cloudflare.rate-limit.database` | — | The binding of the D1 database the rate limiter counts in |
| `spring.edge.cloudflare.rate-limit.table` | `rate_limit` | The table of its buckets, created when it is missing |

## Testing

`FetchApplication` is the application as a platform's entry calls it,
without a platform:

```dart
final function = FetchApplication(() => springApplication);
final response = await function.fetch(
  FetchRequest('GET', Uri.parse('https://example.com/books')),
  environment: {'GREETING': 'hello'},
);
expect(response.status, 200);
await function.close();
```

`function.scheduled(EdgeScheduledEvent(time: ...))` runs the scheduled
handlers the same way.

`FetchApplication` tests the entry a platform calls. The controllers
behind it are those of a server, and without `spring.edge.runtime` the
application is one, so the web starter's tests work as they are. As
functions, with `springBootTest` and `MockMvc`:

```dart
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../bin/spring_gen/main.spring.dart'; // the generated springApplication

void main() {
  final app = springBootTest(springApplication);

  test('lists the books', () async {
    await app.mockMvc.get('/books').andExpect(status: 200);
  });
}
```

The same as a test class:

```dart
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'spring_gen/books.test.spring.dart'; // generated from test/books_test.dart

@SpringBootTest()
class BooksTest {
  @Autowired()
  late MockMvc mvc;

  @Test()
  Future<void> listsTheBooks() => mvc.get('/books').andExpect(status: 200);
}

void main() => runSpringTests();
```

The starter's own tests run a test function (`tool/edge_checks` of the
repository; [`example/`](example) is the example)
with one set of checks ([`test/platform_checks.dart`](test/platform_checks.dart))
in every runtime it can have on a developer's machine, as JavaScript and
as WebAssembly:

| Where | What runs the function |
|---|---|
| the Dart VM | `FetchApplication` |
| AWS Lambda | Node with the entry called by events (function URL, API Gateway, load balancer, EventBridge), and AWS's Lambda runtime image |
| Cloudflare Workers | `workerd` (`wrangler dev`), with a KV namespace, a D1 database and a cron trigger |
| Supabase | the Edge Runtime of the Supabase CLI's stack, behind its gateway |
| Deno Deploy, Netlify | Deno |
| Vercel | Node |

Not run there: the platforms themselves (a deployed function). The
response-streaming handler of AWS is checked with a stand-in for the
runtime's `awslambda`: AWS's emulator does not stream.

## Not yet

- Cloudflare's other bindings (queues, R2, Durable Objects).
- Azure Functions and Google Cloud Functions (their own request types;
  their container platforms run the ordinary server).
- Deploy workflows for Deno Deploy, Netlify and Vercel.
