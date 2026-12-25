## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Added:** a Cloudflare Worker's build bundles the application's compiled modules: every `lib/resources/**/*.wasm` is copied to `modules/` and `modules.js` imports them as modules of the Worker, compiled by wrangler at deploy, and registers them by their sha256 under `Symbol.for("spring.wasm.modules")` (`wasmModulesScript`); `worker.mjs` imports it before the application. `spring_ffi_core` runs such a module, where a Worker may not compile one at run time. Tested in workerd (`wrangler dev`) with the JavaScript and the WebAssembly target.

## 0.12.4

- No changes of its own; released with the family version 0.12.4.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- Tests: the build of a function for another platform stops when the AI starter's Supabase embedding model (`spring.ai.model.embedding: supabase`) is in it, naming the bean and the property.
- The build of a function compiles its platform in: `-Dspring.main.cloud-platform=<platform>` (`supabase`, `cloudflare`, `aws-lambda` for `--platform aws`, `deno-deploy` for `deno`, `netlify`, `vercel`), unless a definition of the same property is given, so `CloudPlatform.getActive` and `@ConditionalOnCloudPlatform` know the platform on every one; `EdgePlatform.cloudPlatform` is that platform and `EdgeBuild.compiledDefines` the definitions the compiler gets.
- Before it compiles, the build checks the function against its platform and reports every problem at once, compiling and writing nothing (`EdgeBuildCheckException` with `problems`, and exit code 1 of `dart run spring_boot_starter_edge:build`): `spring.main.cloud-platform` of another platform in the function's configuration (the files below `lib/resources/`, with the profiles the build's definitions activate) or in a `-D` definition, naming both; and a bean of the application, or of a starter module its build keeps (`autoConfigurations` of its `spring_metadata.json`), that requires another platform (`@RequiresCloudPlatform`) and that the configuration brings in, naming the bean, its source, the platforms, the settings that select it and what to change. Its profiles and its `@ConditionalOnProperty`, `@ConditionalOnBooleanProperty` and `@ConditionalOnCloudPlatform` decide; other conditions count as met. What the build cannot decide is a warning (`EdgeBuildResult.warnings`, printed by the command).
- A `FetchApplication` on a platform's runtime (`aws`, `supabase`, ...) starts with that platform's `spring.main.cloud-platform`, as the built function does.
- **Breaking:** `EdgeRuntime.platform` is the `CloudPlatform` the function runs on (`CloudPlatform.getActive` of the environment: `CloudPlatform.awsLambda` on AWS), no longer the entry's name, which is now `EdgeRuntime.runtime` (`supabase`, `aws`, ..., `null` on a server); `isFunction` reads `runtime`. The constructor is `EdgeRuntime(runtime, platform: ...)`. Code that read `runtime.platform` as a string reads `runtime.runtime`.
- On Supabase (`spring.edge.runtime: supabase`), the start-up warning about a `@Scheduled` method on timers says to set `spring.supabase.scheduling.mode: pg-cron` of the Supabase starter, which has pg_cron call the method; elsewhere it still says to use the platform's cron. Methods handed to pg_cron are not listed.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- Docs: the README lists what the starters hand to the `BackgroundWorkTracker` in a function: the records of a `BatchLogAppender` bean, the purge of the SQL rate limit store, a background session compaction and the Telegram discussion menu; the CSRF token is saved before the response is complete.

- Fix: in a function (`spring.edge.runtime` is set), the work of an `@Async` `@EventListener` and of an `async` `@EventListener` that returns a `Future` is no longer cut off after the response: the starter registers `applicationTaskExecutor` (alias `taskExecutor`), an `EdgeTaskExecutor` that runs tasks as `SimpleAsyncTaskExecutor` does and gives each task's `Future` to the platform's `waitUntil` of the request that handed it over, and `edgeBackgroundWorkTracker` (`EdgeBackgroundWorkTracker`), which does the same for the `Future` a listener returns; a failure is logged. Outside a request the work just runs. An application's own `TaskExecutor` or `BackgroundWorkTracker` is used instead; the scheduling starter's executor backs off in a function. Without `spring.edge.runtime` nothing changes.
- Breaking: a Supabase Edge Function sees the address the client called rather than the Edge Runtime's own (`http://127.0.0.1:8081/<name>/...` behind the Supabase CLI's gateway): the entry takes the scheme from `X-Forwarded-Proto` (`https` without one), the host and port from `X-Forwarded-Host` and `X-Forwarded-Port` (else the host the request came with), each read at its last value, the gateway's, after any a client sent, and puts `/functions/v1` in front of the path. The host must be one the function is called at: the project's (`SUPABASE_URL`), the machine's own when `SUPABASE_URL` is a local stack (plain `http`, or the machine's own or an internal host: the Supabase CLI's gateway; on a hosted project `localhost`, `127.0.0.1` and `[::1]` are a client's claim too) or one of the function's secret `SPRING_EDGE_PUBLIC_HOSTS` (a custom domain); another is a client's claim, which would point the links the application builds (a password reset, a confirmation) at its site, and the application sees the project's address instead; `SERVER_CONTEXT_PATH` defaults to `/functions/v1/<name>` instead of `/<name>`. So `request.isSecure` is true behind HTTPS (the session and CSRF cookies get `Secure`), the links an application builds point at the function, and the session cookie's path, the context path, is one the browser sends it back to (it was `/<name>`, under which no page of the function lies). A function whose own environment sets `SERVER_CONTEXT_PATH` to `/<name>` sets it to `/functions/v1/<name>` or removes it; the mappings stay what they were. A host that is no host is answered 400.
- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- The README links its page on farum-azula.org, as the other packages do.
- The warning about what an instance keeps in memory leaves out a bean that keeps nothing (an empty `IsolateLocalState.isolateLocalState`: an MCP transport without sessions).

## 0.11.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.11.0.

## 0.10.1

- `NOTICE` names this package (it named another one); the documentation says HTTP clients where the application's clients are meant.
- `ConcurrencyLimitEdgeWarning` (bean `concurrencyLimitEdgeWarning`): each bean with a `@ConcurrencyLimit` is among what works differently in a function, as the limit counts the calls of one instance.

## 0.10.0

- The edge build is a release build for the build switches (`-Ddart.vm.product=true`, which `dart compile js` and `wasm` do not define): the debug part (the startup checks, the statement logging a profile could turn on, the hot-reload entry points) is left out. `--debug` (`EdgeBuild.debug`) keeps it.
- The warning list is left out when `spring.main.startup-checks.enabled=false` at run time.
- Tests of `SupabaseAnonKeyFilter`.

## 0.9.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.9.0.

## 0.8.4

- **The warning list is a startup check:** `edgeWarnings` and its contributors (`rateLimitStoreEdgeWarning`, `timerWorkEdgeWarning`, `instanceStateEdgeWarning`) are in a module of their own, `springBootStarterEdgeStartupChecksAutoConfiguration`, in the build by `spring.main.startup-checks.enabled`: not set, in debug and profile builds only, so a release build (`dart compile exe`, a Flutter release) ships none of their code; `true` in `application.yml` or `application.properties` keeps them in every build, `false` in none. A function compiled by `dart compile js` or `wasm` does not define `dart.vm.product`, so it keeps the list unless the key is `false`. `spring.edge.warnings: false` still turns the list off where the module is in.

## 0.8.3

- No changes of its own; released with the family version 0.8.3.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- No changes of its own; released with the family version 0.8.1.

## 0.8.0

- The first version: `runFetchApplication`, the `main` of an application that runs as a function behind the fetch API (and as an ordinary server on the Dart VM); `FetchWebServer`, the web starter's `WebServer` without a socket, with the built-in server's checks of the request target, the body size limit and the error answers; complete responses with their length, streamed ones (server-sent events, downloads) when the handler flushes.
- **WebAssembly on Supabase needs Dart 3.13, for now:** Supabase's Edge Runtime is Deno 2.1, whose V8 (13.0) lacks the WebAssembly exception handling (`exnref`) that `dart compile wasm` uses from Dart 3.14 on, so such a function never answered. `--platform supabase --target wasm` compiled by Dart 3.14 or later is refused, saying that Dart 3.13 works until Supabase updates its runtime; `--dart <the dart of a Dart 3.13 SDK>` (new) compiles with it, while the build runs on any Dart. A deploy workflow of such a build installs Dart 3.13.7. `EdgePlatform.newestWasmDart` and `wasmLimit` say it for a platform; every other platform runs WebAssembly of every Dart.
- **Dart 3.14:** the WebAssembly loaders give the module stand-ins for the JavaScript string builtins (`wasm:js-string`): Dart 3.14's `dart compile wasm` needs them and its `app.mjs` no longer brings any, and the V8 of Cloudflare's workerd does not have them, so a Worker compiled to WebAssembly did not start. A runtime that has them uses its own.
- The rate limiter's store is checked when the function starts. `D1RateLimitStore.verify()` asks for the binding and creates the table: a binding the Worker does not have fails the start, naming `[[d1_databases]]` of `wrangler.toml` (a start before any request, where a Worker has no environment yet, asks nothing; the first acquisition finds out). `CloudflareBindings.loaded` says whether the environment is there. A failed start is answered 500 and tried again at the next request.
- `dart run spring_boot_starter_edge:build --platform supabase|cloudflare|aws`: compiles the application to JavaScript and writes the platform's entry file (`index.ts` for Supabase Edge Functions, `worker.mjs` and `wrangler.toml` for Cloudflare Workers, `index.mjs` for AWS Lambda behind a function URL, API Gateway or a load balancer; `--streaming` for a response-streaming handler). `EdgeBuild` is the same as code.
- The platform's environment variables are the application's environment; the address of the client is what the platform names (`sourceIp`, `CF-Connecting-IP`), never a header a client can set.
- `EdgeRuntime` (`platform`, `waitUntil`): work after the answer, kept alive by the platform.
- In a Supabase Edge Function: the function's name is the context path; `spring.supabase.url`, `anon-key` and `service-role-key` default to the function's environment; the anon key as a bearer token is a request without a token (`SupabaseAnonKeyFilter`, `spring.edge.supabase.anon-key-as-anonymous`).
- A warning once at start for what works differently in a function (`EdgeWarningContributor`: an in-memory rate limiter, `@Scheduled` methods, the cache starter; `spring.edge.warnings`).
- `FetchApplication`, `FetchRequest`, `FetchResponse`: the function without a platform, for tests.
- More platforms: `--platform deno` (Deno Deploy), `netlify` (Netlify Edge Functions) and `vercel` (Vercel Functions with the `fetch` export).
- `--target wasm`: the application as a WebAssembly module (`dart compile wasm`) with a loader in place of the script; on Supabase, Cloudflare, AWS Lambda and Deno.
- `dart run spring_boot_starter_edge:workflow`: a GitHub Actions workflow that builds and deploys the function (Supabase, Cloudflare, AWS).
- Work by the platform's schedule: `EdgeScheduledHandler` beans run for a Cloudflare cron trigger and an EventBridge schedule (`EdgeScheduledEvent`, `FetchApplication.scheduled`).
- In a Cloudflare Worker: `CloudflareBindings` (KV namespaces, D1 databases), and the rate limiter's counters in a D1 database (`D1RateLimitStore`, `spring.edge.cloudflare.rate-limit.database`, the store `d1`).
- The warning list names every `@Scheduled` method and every bean with state in memory (`TimerWorkEdgeWarning`, `InstanceStateEdgeWarning`).
- A streamed response is written no faster than the client takes it (`flush` and `addStream` wait for the platform), a `HEAD` of a stream ends its writer at once, several headers that cannot be sent are one 500 with nothing uncaught; the AWS entry answers 400 to what cannot be a request (a Host that is no host, a method the runtime refuses), keeps a `?` of a decoded path in the path, and sends text as text only when it is UTF-8; `:workflow --streaming`.
