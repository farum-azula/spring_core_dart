# Dependencies

Every package the spring_core_dart family uses, who publishes it, what
depends on what, and the rule that decides what may be added.

Why it matters: every package a framework depends on ends up in the
applications built on it, with its bugs, its vulnerabilities and its
maintainers' decisions. Keeping that list short and limited to the Dart
and Flutter teams means an application that adds this family adds
almost nothing else to trust. Read this page when you add a dependency
to a package of the repository, or when you want to know what your
application downloads.

> **The rule: only packages of the Dart and Flutter teams.** The packages
> of this repository use each other, the Dart SDK, the Flutter SDK and
> packages published on pub.dev by the Dart and Flutter teams. Every
> other package is forbidden, transitive dependencies included, unless it
> is listed as an exception with a reason ([section 2](#2-exceptions)). CI
> enforces it.

**Contents**

1. [The rule](#1-the-rule)
2. [Exceptions](#2-exceptions)
3. [The packages of this repository](#3-the-packages-of-this-repository)
4. [Graph of the repository's packages](#4-graph-of-the-repositorys-packages)
5. [What an application gets](#5-what-an-application-gets)
6. [Code generation](#6-code-generation)
7. [Tests](#7-tests)
8. [Lints, the language server and the workspace tools](#8-lints-the-language-server-and-the-workspace-tools)
9. [Every package](#9-every-package)
10. [Outside pub.dev](#10-outside-pubdev)
11. [Adding a dependency](#11-adding-a-dependency)

---

## 1. The rule

**Allowed:**

| Source | What it is |
|---|---|
| This repository | `spring_core_dart`, `spring_boot_dart`, the starters, the generator, the language server, the examples |
| The Dart SDK | `dart:core`, `dart:async`, `dart:io`, ... (no package needed) |
| The Flutter SDK | `flutter`, `flutter_localizations`, `flutter_test` and what the SDK pins (`sky_engine`) |
| pub.dev publisher `dart.dev` | Core Dart team packages: `test`, `path`, `collection`, `async`, `build`, `lints`, ... |
| pub.dev publisher `tools.dart.dev` | Dart team tooling: `analyzer`, `build_runner`, `source_gen`, `yaml`, `dart_style`, ... |
| pub.dev publisher `labs.dart.dev` | Dart team experiments (none used today) |
| pub.dev publisher `flutter.dev` | Flutter team packages: `flutter_lints`, `vector_math`, ... |
| pub.dev publisher `google.dev` | Google packages the Dart team maintains: `json_annotation`, `checked_yaml`, `webkit_inspection_protocol` |

**Forbidden:** any other package. That covers other publishers
(`invertase.io`, `verygood.ventures`, people's own domains), packages
without a verified publisher, and git or path dependencies from outside
this repository. **Transitive dependencies count too**: a Dart team package
that pulls in a third-party package is forbidden, unless that package is
an exception.

**Stricter for what ships in applications.** The packages that end up in
an application's `dependencies` (`spring_core_dart`, `spring_boot_dart`,
`spring_web_dart`, `spring_security_core` and every runtime starter:
logging, scheduling, cache, RestClient, WebSocket, web, OAuth2 client,
security, Flutter, Flutter Material, Flutter Cupertino, Flutter security,
Flutter navigation, Flutter scene, Flutter signals, actuator, AI, Flutter
AI) depend only on packages of this repository. Not even other Dart team
packages are allowed there. The exceptions:

- the Dart team's `yaml`, which parses `application.yml` (Spring Boot uses
  SnakeYAML for this);
- the Dart team's `clock` (no dependencies) for the scheduling starter,
  whose scheduler reads the current time from it: `fake_async` and
  Flutter widget tests fake that time along with their timers;
- the Flutter SDK, for `spring_boot_starter_flutter` and
  `spring_boot_starter_flutter_security`;
- the Flutter team's `path_provider` and its `path_provider_platform_interface`,
  for `spring_boot_starter_flutter`, which gives the SQLite databases of an
  app its own directory;
- the Dart team's `markdown`, for `spring_boot_starter_flutter`, whose
  `MarkdownView` shows Markdown resources (the generator reads the same
  files with it for the site's pages);
- the Flutter team's `material_ui`, for
  `spring_boot_starter_flutter_material` alone, and `cupertino_ui`, for
  `spring_boot_starter_flutter_cupertino` alone: the design libraries that
  replace `package:flutter/material.dart` and `cupertino.dart`.
  `spring_boot_starter_flutter` and the starters built on it depend on
  neither, so an app gets a design library only with its starter;
- `material_color_utilities` (Google's Material team,
  [section 2](#2-exceptions)), for `spring_boot_starter_flutter_cupertino`
  alone: the palette of a theme's seed color, without Material's widgets;
- ⚠️ `pointycastle`, a **third-party** package, for the two security
  packages and the OAuth2 client only, **until it can be removed**
  ([section 2](#pointycastle-third-party-to-be-removed));
- ⚠️ `signals_core`, a **third-party** package (reactive state), for
  `spring_boot_starter_flutter_signals` alone: allowed for that starter
  ([section 2](#2-exceptions));
- ⚠️ `flutter_scene`, a **third-party** package (the 3D engine on Flutter
  GPU), for `spring_boot_starter_flutter_scene` alone, with the `hooks`,
  `path` and `vector_math` of the Dart and Flutter teams it needs beside
  it: allowed for that starter, and an app without the starter gets
  none of it ([section 2](#2-exceptions));
- the Flutter team's A2UI packages (`a2ui_core`, `a2ui_flutter`,
  `a2ui_agent`, `json_schema_builder`, from labs.flutter.dev), for
  `spring_boot_starter_ai` (A2UI without widgets: all but `a2ui_flutter`)
  and `spring_boot_starter_flutter_ai` alone, with ⚠️ the **third-party**
  packages they bring, each listed and reviewed (`brings`:
  [A2UI's third-party packages](#a2uis-third-party-packages)).

**WebAssembly: every package an app can run in a browser compiles to
it.** A Flutter web app built with `flutter build web --wasm` runs its
Dart as WebAssembly, faster than the JavaScript build, and the engine
draws with Skwasm. One library that cannot be compiled to Wasm makes the
whole app fall back to JavaScript, so the rule holds for every package an
app can use there: `spring_core_dart`, `spring_boot_dart`, the logging,
scheduling, cache, RestClient, WebSocket, data and Supabase starters,
`spring_security_core`, `spring_search_core`, `spring_ffi_core`, the
Telegram starter, the AI starter and the Flutter starters (the scene and generative UI ones included), and for
every dependency they bring (a new one is checked the
same way before it is added). The server's packages (the web, actuator,
OAuth2 client and security starters, `spring_boot_actuator`) compile to
it too: a browser build has none of their modules
(`AutoConfigurationModule(platform: ModulePlatform.native)`), but an
application that shares its code between a server and a Flutter web app
lists them, and its generated file imports their libraries. The same
holds for a module of `ModulePlatform.server` (the Supabase starter's
admin API and resource server defaults), which no Flutter app has, on any
platform.

pub.dev shows it, too: `tool/pub_dev_tags` reads each package's tags with
pub.dev's own tagger, and CI fails on a package that misses one of the six
platforms or `is:wasm-ready`, unless `lib/exceptions.dart` of the tool names
the tag and the reason. A dependency that takes a tag from the package
above it does not come in.

- No `dart:html`, `dart:js`, `dart:js_util`, `dart:indexed_db`,
  `dart:svg`, `dart:web_audio`, `dart:web_gl` and no `package:js`: the
  browser is reached with `dart:js_interop` and `dart:js_interop_unsafe`.
- `dart:ffi` only behind a conditional import
  (`if (dart.library.ffi)`), with a stub for the web.
- `dart:io` compiles to Wasm, but its calls throw in a browser: code that
  needs it sits behind a conditional import (`if (dart.library.io)`) or
  runs only where the platform has it.

`tool/check_wasm.dart` compiles every public library of each of these
packages with `dart compile wasm`, and with `--flutter` builds the Flutter
starters in the Flutter guide, the SEO site, the Supabase example's app
and, for the two design starters, the Material and Cupertino theme
showcases with `flutter build web --wasm`. CI runs both; a library that
does not compile fails the build.

**How it is checked.** `tool/check_dependencies.dart` asks pub.dev who
publishes each package the repository reaches, and fails on any package
outside the rule, showing the path to it. CI runs it on every push and
pull request (the `--flutter` run when a Flutter package is affected).
The allowed publishers, the list of runtime packages and the exceptions
are written in that file, which is the source of truth; this page
explains them. CI also checks, with `tool/check_app_dependencies.dart`,
that each starter works as an application's only dependency.

```bash
dart pub get
dart run tool/check_dependencies.dart            # the pub workspace

# The Flutter packages resolve on their own (see section 3):
(cd spring_boot_starter_flutter && flutter pub get)
(cd spring_boot_starter_flutter_material && flutter pub get)
(cd spring_boot_starter_flutter_cupertino && flutter pub get)
(cd spring_boot_starter_flutter_security && flutter pub get)
(cd example/flutter_guide && flutter pub get)
(cd example/themes/neon_ui && flutter pub get)
(cd example/themes/neon && flutter pub get)
(cd example/themes/material && flutter pub get)
(cd example/themes/cupertino && flutter pub get)
dart run tool/check_dependencies.dart --flutter
```

## 2. Exceptions

A package outside the rule is allowed only when it cannot be avoided.
Each exception has a reason and, where possible, the packages of the
repository that may pull it in (`allowedPackages` in
`tool/check_dependencies.dart`). What an exception depends on is allowed
too, but only through it, unless the exception lists what it brings
(`brings:`): then everything below it is checked as usual, and only the
reviewed packages it names skip the publisher check, there and nowhere
else. A new package below it from outside the Dart and Flutter teams
fails the check until it is reviewed and added. The four A2UI exceptions
are checked this way ([below](#a2uis-third-party-packages)).

| Package | Publisher | Why it is allowed | Who may pull it |
|---|---|---|---|
| `very_good_analysis` | `verygood.ventures` (Very Good Ventures) | The lint rules of `analysis_options.yaml`, which CI's `quality` job enforces. Only rules (a YAML file), no code; a dev dependency of the workspace root, never of a package. | `spring_core_dart_workspace` only |
| `melos` | `invertase.io` | Workspace scripts (`dart run melos run check`). It is a dev tool of the workspace root and is never a dependency of a package. | `spring_core_dart_workspace` only |
| `postgres` | ⚠️ `agilord.com` (Istvan Soos) | The PostgreSQL driver; database drivers are allowed, as `sqlite3`. Only a dev dependency of `spring_boot_starter_data`, to test the driver glue the generator writes into applications that list `postgres` themselves; the starter's runtime never depends on it. Also a dependency of `load_bench` (not published), whose database scenarios run on PostgreSQL too, and of `supabase_example_server` (`example/supabase/server`, not published), which shows the Supabase starter's SQL path. Pure Dart: no entry for the workspace root. Its own dependencies (`buffer`, `charcode`, `pool`...) come only through it. | `spring_boot_starter_data` (dev) |
| `sqlite3` | ⚠️ `simonbinder.eu` (Simon Binder) | The SQLite driver; database drivers are allowed. Only a dev dependency of `spring_boot_starter_data`, to test the driver glue the generator writes into applications that list `sqlite3` themselves; the starter's runtime never depends on it (pub has no optional dependencies, and `sqlite3` bundles a native library). | `spring_boot_starter_data` (dev); the workspace root (dev), so tests run from the root build SQLite too; `load_bench` (`tool/load_bench`, not published), the server the load tests measure, for its database scenarios; `debug_tour` (`example/debug_tour`, not published), whose notes are on SQLite; `combination_checks` (`tool/combination_checks`, not published), whose transactions and cached queries run on SQLite |
| `material_color_utilities` | `material.io` (Google's Material team) | The Material 3 color math (pure Dart). `package:flutter` still depends on it in Flutter 3.50 and the Flutter SDK pins its version, so no Flutter package can avoid it. `material_ui` depends on it too, and `spring_boot_starter_flutter_cupertino` lists it itself, for the palette of a theme's seed color. | the Flutter packages only |
| `pointycastle` | ⚠️ `bouncycastle.org` (Legion of the Bouncy Castle) | **Third-party, temporary.** The JWT signatures and the password hashes of the security packages, and the SHA-256 of PKCE and the ES256 DPoP proofs in the OAuth2 client, until a Dart team package covers them: [below](#pointycastle-third-party-to-be-removed). | `spring_security_core`, `spring_boot_starter_oauth2_client`, `spring_boot_starter_security`; the Flutter guide as a dev dependency (its integration test verifies the DPoP proofs of the platform keys) |
| `flutter_scene` | ⚠️ `bdero.dev` (Brandon DeRosier) | **Third-party, allowed for one starter.** The 3D engine on Flutter GPU: WebGL2 in a browser, Impeller elsewhere. `spring_boot_starter_flutter_scene` is built on it; nothing else of the family depends on it, and an app without that starter does not get it. It brings packages of its own, allowed through it only: `scene` and `flutter_gpu_shaders` (`bdero.dev`), `image` and `archive` (`taosengine.com`), `posix` (`onepub.dev`), `flat_buffers` (no publisher on pub.dev), and the Dart team's `data_assets`, `web`, `yaml_edit`; `flutter_gpu` is the Flutter SDK's. | `spring_boot_starter_flutter_scene`; the scene showcase (`example/scene`, not published) |
| `signals_core` | ⚠️ `rodydavis.com` (Rody Davis) | **Third-party, allowed for one starter.** Reactive state: a Dart port of Preact signals. `spring_boot_starter_flutter_signals` is built on its signals, computed values and effects; nothing else of the family depends on it. It brings `preact_signals` (the same publisher), allowed through it only. | `spring_boot_starter_flutter_signals` |
| `a2ui_core` | `labs.flutter.dev` (the Flutter team's labs) | **For the AI starters alone.** A2UI's messages and surfaces: the catalog and the agent of `spring_boot_starter_ai` (behind `spring.ai.a2ui.enabled`), the rendering of `spring_boot_starter_flutter_ai`. ⚠️ Through it **third-party** `preact_signals` (`rodydavis.com`), allowed with the starter's release (`brings`); the rest below it is checked. | `spring_boot_starter_ai`, `spring_boot_starter_flutter_ai`; `spring_boot_starter_telegram` (dev), whose tests read its A2UI catalog |
| `a2ui_flutter` | `labs.flutter.dev` | For `spring_boot_starter_flutter_ai` alone: A2UI's rendering and basic catalog. It brings only packages of the Flutter and Dart teams (`video_player`, `path_parsing`), checked below it (an empty `brings`). The basic catalog, with `video_player`, is behind `a2ui_basic_widgets.dart` alone, so the main library keeps every platform's tag. | `spring_boot_starter_flutter_ai` |
| `a2ui_agent` | `labs.flutter.dev` | For the AI starters alone: the model's prompt and the parsing of its reply. ⚠️ Through it **third-party** `antlr4` (`lingyu.li`), the parser of the Express format (`brings`); the rest below it is checked. Behind each starter's `a2ui_agent.dart` alone: `antlr4` would cost the main libraries `is:wasm-ready`. | `spring_boot_starter_ai`, `spring_boot_starter_flutter_ai` |
| `json_schema_builder` | `labs.flutter.dev` | For the AI starters alone: A2UI's component schemas. ⚠️ Through it **third-party** `decimal`, `rational` and `email_validator`, without a verified publisher, which run in the app or the server when A2UI validates a model's reply (`brings`; [below](#a2uis-third-party-packages)); the rest below it is checked. | `spring_boot_starter_ai`, `spring_boot_starter_flutter_ai`; `spring_boot_starter_telegram` (dev, through `a2ui_core`) |
| `flutter_bloc` | ⚠️ `bloclibrary.dev` (Felix Angelov) | **Third-party, in one example only.** Bloc and Cubit. The Bloc showcase (`example/bloc`, not published) shows them as beans of an app, with no starter for them; no package of the family depends on it, and it brings `bloc`, `provider` and `nested`, allowed through it only. | the Bloc showcase (`example/bloc`) only |
| `node_preamble` | none | `package:test` (Dart team) pulls it for browser tests. It has no publisher on pub.dev. | any package (through `test`) |

### pointycastle: third-party, to be removed

`pointycastle` is the third-party package an application of the family
gets with the security packages and the OAuth2 client (which depends on
`spring_security_core` anyway). The other third-party packages come only
with their own starter: `signals_core` (the signals starter),
`flutter_scene` (the scene starter) and the packages A2UI brings
(`spring_boot_starter_ai` and `spring_boot_starter_flutter_ai`,
[below](#a2uis-third-party-packages)).
`pointycastle` stays until it can be replaced, and the code is arranged so
that replacing it is easy.

**What it is.** The Dart port of Bouncy Castle (the cryptography library
Spring Security's Argon2 and scrypt encoders use in Java), published by
the verified publisher `bouncycastle.org`, code at
[github.com/bcgit/pc-dart](https://github.com/bcgit/pc-dart). It needs only
the Dart team's `collection` and `convert` (→ `typed_data`).

**Why it is here.** The security packages need RSA and ECDSA signature
checks (JWTs of Google, Auth0, Keycloak, ... are RS256 or ES256), and
Argon2, PBKDF2 and scrypt for passwords. No Dart team package has them:
`package:crypto` (`dart.dev`) has only hashes and HMAC. Writing them by
hand is not an option ([security.md](security.md), rule 5).

**The risk.** It is not maintained by the Dart team, and the Dart port is
maintained slowly: one maintainer merges contributions now and then; the
last release (4.0.0) is from February 2025, the last commit from March
2025, with about 70 open issues (checked October 2026). No known
vulnerabilities (OSV, GitHub advisories). It is widely used (about 4
million downloads a month).

**How the risk is kept small:**

- **One file per package uses it**, behind plain functions:
  `framework/core/spring_security_core/lib/src/crypto/kdf_primitives.dart` (Argon2,
  PBKDF2, scrypt),
  `framework/starters/spring_boot_starter_oauth2_client/lib/src/core/crypto_primitives.dart`
  (SHA-256 of the PKCE challenge, the OpenID Connect nonce, RFC 7638
  thumbprints and DPoP's `ath`, where `package:crypto` would be one more
  package; and ECDSA P-256 signing with RFC 6979 nonces and key
  generation for the software DPoP key, `SoftwareDPoPKey`) and
  `framework/starters/spring_boot_starter_security/lib/src/jwt/signature_primitives.dart`
  (RSA PKCS#1 and PSS, ECDSA, HMAC, the NIST curves). Nothing else in
  `lib/` imports it (only the tests' token signing in
  `framework/starters/spring_boot_starter_security/test/app/jwt/keys.dart`).
- **Its results are checked against other implementations**: password
  hashes against Spring Security's Java encoders both ways, signatures
  against the RFC 7515 vectors and Project Wycheproof's (ECDSA, RSA
  PKCS#1 and PSS, HMAC, PBKDF2, invalid curve points: Apache-2.0 test
  data vendored under each package's `test/fixtures/wycheproof/`, never
  published), the DPoP signatures against the RFC 6979
  vectors (and checked by the security starter's verifier), SHA-256
  against the RFC 7636 vector,
  plus fuzz and mutation tests
  ([docs/security-mutation.md](security-mutation.md)). An update that
  changes a result fails them.
- **Known vulnerabilities are checked in CI** (`tool/check_vulnerabilities.dart`,
  OSV database) for every package of the workspace.

**Removing it.** Rewrite the three files on the replacement and keep their
functions; the tests above show whether the replacement computes the same.
Candidates: Google's [`webcrypto`](https://pub.dev/packages/webcrypto)
(`google.dev`, BoringSSL: RSA, ECDSA, HMAC, PBKDF2; not yet: its current
version pulls two third-party build packages and needs CMake, and it has
no Argon2 or scrypt) or Dart team packages, when they cover these
algorithms. Without Argon2 and scrypt, new hashes would be `{pbkdf2}`
(which Spring checks too), and old `{argon2}` and `{scrypt}` hashes would
be upgraded at login before the switch.

What comes **only** through `melos`: `ansi_styles`, `conventional_commit`
(`invertase.io`), `cli_launcher` (`gabriel.terwesten.net`), `xml`,
`petitparser` (`lukas-renggli.ch`), `pub_updater` (`verygood.ventures`),
`prompts` (no publisher), `charcode` (`infimum.dk`), plus the Dart team's
`http`, `platform`, `process`, `yaml_edit` and the Flutter team's
`mustache_template`. None of them reach a package of the repository or an
application. Dropping `melos` (its scripts can run as `tool/*.dart`) would
remove it and the eight third-party packages it brings.

### A2UI's third-party packages

The Flutter team's A2UI packages (`a2ui_core`, `a2ui_flutter`,
`a2ui_agent`, `json_schema_builder`, all `labs.flutter.dev`) are allowed
for `spring_boot_starter_ai` (all but `a2ui_flutter`) and
`spring_boot_starter_flutter_ai` alone, and what they bring is
checked: each lists the reviewed third-party packages below it in
`brings`, and every other package below them must be published by the
Dart and Flutter teams. Reviewed on 2026-11-30 against the resolution of
`framework/starters/spring_boot_starter_flutter_ai/pubspec.lock` and pub.dev's publishers,
and again on 2026-12-16 against the pub workspace's `pubspec.lock` (the
AI starter's), which resolves `rational` 2.3.0, still without a
verified publisher:

| Package | Version | Publisher | Through | What runs in the app |
|---|---|---|---|---|
| `preact_signals` | 7.0.0 | ⚠️ `rodydavis.com` (Rody Davis) | `a2ui_core` | The surfaces' reactive state; the same package `signals_core` brings. |
| `antlr4` | 4.13.2 | ⚠️ `lingyu.li` | `a2ui_agent` | The ANTLR runtime: the parser of the Express format of a model's reply. |
| `decimal` | 3.2.7 | ⚠️ none (no verified publisher) | `json_schema_builder` | The `multipleOf` check of a number when A2UI validates a model's reply against a component schema (`validateSync`). |
| `rational` | 2.2.3 | ⚠️ none (no verified publisher) | `json_schema_builder` → `decimal` | `decimal`'s arithmetic. |
| `email_validator` | 3.0.0 | ⚠️ none (no verified publisher) | `json_schema_builder` | The `format: email` check of the same validation. |

Everything else below them is the Dart and Flutter teams': `video_player`
(and its platform packages), `path_parsing`, `plugin_platform_interface`
and `vector_math` (`flutter.dev`), `http`, `intl`, `args`, `logging` and
the rest of their tree (`dart.dev`, `tools.dart.dev`), and
`material_color_utilities` (`material.io`, an exception of its own).

**Why `decimal`, `rational` and `email_validator` are noted.** They have
no verified publisher: nothing on pub.dev ties them to an organisation,
and whoever holds an uploader account can publish a new version. They
are not test or build tools: A2UI's validator (`a2ui_core`) checks every
reply of the model against the catalog's schemas with
`json_schema_builder`, so their code runs in an app with
`spring_boot_starter_flutter_ai`, or in a server with
`spring_boot_starter_ai` and `spring.ai.a2ui.enabled: true` (without
it none of A2UI's code is in the build), on text a model wrote. What keeps the
risk small: an application's lock file pins their versions, CI looks
them up in the OSV database (`tool/check_vulnerabilities.dart --flutter`,
which reads `framework/starters/spring_boot_starter_flutter_ai/pubspec.lock`), they are
small pure Dart packages without dependencies of their own outside the
Dart team (`decimal` needs `intl` and `rational`), and a new package
below them fails `tool/check_dependencies.dart --flutter`. Review them
again when A2UI's versions change; drop them from `brings` when A2UI no
longer brings them (the check prints the names it no longer meets).

## 3. The packages of this repository

Published packages go to pub.dev with one version for the whole family.
The examples, the language server and the workspace root are not
published. The columns list the direct dependencies of each package, as
in its `pubspec.yaml`.

| Package | What it is | Published | `dependencies` | `dev_dependencies` |
|---|---|---|---|---|
| `spring_core_dart` | Spring Core: dependency injection, configuration, profiles, events, SpEL, validation, AOP | yes | `yaml` | `build_runner`, `spring_boot_dart`, `spring_core_dart_generator`, `coverage`, `test` |
| `spring_core_dart_generator` | The code generator (`build_runner` builder) | yes | `spring_core_dart`, `analyzer`, `build`, `code_builder`, `dart_style`, `glob`, `path`, `pub_semver`, `source_gen`, `yaml` | `spring_boot_dart`, `build_test`, `coverage`, `package_config`, `test` |
| `spring_boot_dart` | Spring Boot: `@SpringBootApplication`, auto-configuration | yes | `spring_core_dart` | `build_runner`, `spring_core_dart_generator`, `test` |
| `spring_web_dart` | Spring Web: `@GetMapping`, `ResponseEntity`, server-sent events, HTTP and WebSocket client transports | yes | `spring_core_dart` | `test` |
| `spring_messaging_core` | Spring Messaging: messages and headers, `@MessageMapping` handlers with `@Payload`, `@DestinationVariable` and `@Header`, `@SendTo`, `ExecutorSubscribableChannel`, `GenericMessagingTemplate`, message converters; the base of every messaging protocol (the Telegram starter's) | yes | `spring_core_dart`, `spring_web_dart` (`ControllerAdvice`) | `build_runner`, `spring_boot_dart`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `spring_search_core` | Full-text search: `SearchService`, documents from `SearchDocumentSource` beans and Markdown resources, analyzers per language, BM25 with prefixes and typos, highlights | yes | `spring_boot_dart` | `build_runner`, `spring_core_dart_generator`, `spring_boot_starter_test`, `test` |
| `spring_ffi_core` | Compiled modules as beans: WebAssembly functions called by name through `FfiTemplate` and `@FfiExchange`, the ABI of framework/rust/'s `spring_ffi` crate, a WASI preview 1 shim, the platform's engine | not yet: a git dependency | `spring_boot_dart` | `build_runner`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `spring_boot_starter_telegram` | Telegram bots: the Bot API as Dart classes and its client (an HTTP service of the RestClient starter), bot controllers (commands, buttons, texts, updates by type, channel posts, inline queries, payments, albums), long polling and the webhook, the bot's security (each update's authentication, `from:`, `isChatAdmin()`), the chat directory, the command menu, the bot's profile and settings, its observations, its actuator health and its rate limits, the A2UI catalog of a Telegram message | not yet: a git dependency | `spring_boot_actuator`, `spring_boot_dart`, `spring_boot_starter_logging`, `spring_boot_starter_restclient`, `spring_messaging_core`, `spring_security_core`, `spring_web_dart` | `a2ui_core` (its A2UI catalog's tests), `build_runner`, `dart_style`, `html`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `spring_boot_starter_logging` | Logging: console, files, `logging.*` properties (the base starter) | yes | `spring_boot_dart` | `build_runner`, `spring_core_dart_generator`, `spring_boot_starter_test`, `test` |
| `spring_boot_starter_scheduling` | `@Scheduled`, `TaskScheduler` | yes | `spring_boot_dart`, `spring_boot_starter_logging`, `clock` | same as logging, plus `fake_async` |
| `spring_boot_starter_cache` | `@Cacheable`, `@CachePut`, `@CacheEvict`, `CacheManager` | yes | `spring_boot_dart`, `spring_boot_starter_logging` | same as logging |
| `spring_boot_starter_data` | Spring Data: entities, repositories, derived queries, transactions, locks, SQL databases (the driver is the application's), migrations | yes | `spring_boot_actuator` (the `db` health indicator), `spring_boot_dart`, `spring_boot_starter_logging` | same as logging, plus `spring_boot_starter_cache`, `postgres`, `sqlite3` |
| `spring_boot_starter_restclient` | `RestClient` from `spring.http.*`: the `RestClientBuilder` bean, HTTP service clients (`@HttpExchange`, `@ImportHttpServices`) in groups, the `httpTransport` bean with its allowed addresses | yes (from 0.10.1) | `spring_boot_dart`, `spring_boot_starter_logging`, `spring_web_dart` | same as logging |
| `spring_boot_starter_ai` | Spring AI 2.1: `ChatClient`, tools, every provider's models (HTTP service clients), embeddings, RAG, sessions, the MCP server and client, A2UI without widgets (the catalog, the agent of a server and its client) | yes (from its first release, the one after 0.10.1) | `a2ui_agent`, `a2ui_core`, `json_schema_builder` (⚠️ [exceptions](#2-exceptions), with third-party packages through them), `spring_boot_dart`, `spring_boot_starter_data` (the JDBC sessions), `spring_boot_starter_logging`, `spring_boot_starter_restclient` | same as logging, plus `spring_boot_starter_web` (the A2UI agent's controller) and `sqlite3` |
| `spring_boot_starter_websocket` | `@WebSocketClient` clients, the Phoenix Channels client (`@PhoenixChannel`); `@WebSocketEndpoint` server endpoints (served by the web starter) | yes | `spring_boot_dart`, `spring_boot_starter_logging`, `spring_web_dart` | same as logging |
| `spring_boot_actuator` | Spring Boot Actuator's endpoints and their model: `@Endpoint` beans, health with indicators and groups, info contributors, mappings; no HTTP (the data and security starters depend on it for the `db` health indicator, `EndpointRequest` and the roles of `when-authorized`) | yes | `spring_boot_dart`, `spring_boot_starter_logging`, `spring_web_dart` | `build_runner`, `spring_core_dart_generator`, `spring_boot_starter_test`, `test` |
| `spring_boot_starter_web` | Spring MVC: `@RestController`, the `dart:io` server, `ProblemDetail`, SSE, filters, CORS | yes | `spring_boot_dart`, `spring_boot_starter_logging`, `spring_web_dart` | `build_runner`, `spring_core_dart_generator`, `spring_boot_starter_test`, `spring_boot_starter_websocket`, `test` |
| `spring_boot_starter_actuator` | The actuator's endpoints over HTTP through the web starter: `/actuator/health` with probes and groups, `/actuator/info`, `/actuator/mappings`, exposure and discovery links | yes | `spring_boot_actuator`, `spring_boot_dart`, `spring_boot_starter_logging`, `spring_boot_starter_web`, `spring_web_dart` | `build_runner`, `spring_core_dart_generator`, `spring_boot_starter_security`, `spring_boot_starter_test`, `test` |
| `spring_security_core` | Spring Security's core: `SecurityContextHolder`, users and password encoders, `AuthenticationManager`, `@PreAuthorize` and the other method security annotations | yes | `spring_boot_dart`, `spring_boot_starter_logging`, `pointycastle` (no web: it works in Flutter apps and HTTP clients without a server) | `build_runner`, `spring_core_dart_generator`, `spring_boot_starter_cache`, `spring_boot_starter_test`, `test` |
| `spring_boot_starter_oauth2_client` | OAuth 2.0 and OpenID Connect clients: registrations from `spring.security.oauth2.client.*`, discovery, the token endpoint of every grant, token refresh, Bearer and DPoP tokens on `RestClient` calls and HTTP service interfaces (pure Dart: no server, works in Flutter apps) | yes | `spring_boot_dart`, `spring_boot_starter_logging`, `spring_boot_starter_restclient`, `spring_security_core`, `spring_web_dart`, `pointycastle` | `build_runner`, `spring_core_dart_generator`, `spring_boot_starter_test`, `test` |
| `spring_boot_starter_security` | Spring Security for the web starter: the filter chain, `HttpSecurity`, HTTP Basic, form login, OAuth 2.0 / OpenID Connect login (`oauth2Login`), JWT resource servers, CSRF, CORS, security headers | yes | `spring_boot_actuator` (`EndpointRequest` and the roles of `when-authorized`), `spring_boot_dart`, `spring_boot_starter_oauth2_client`, `spring_boot_starter_web`, `spring_security_core`, `spring_web_dart`, `pointycastle` | `build_runner`, `spring_core_dart_generator`, `spring_boot_starter_test`, `spring_boot_starter_websocket`, `test` |
| `spring_boot_starter_flutter` | Flutter apps, with no design library: `SpringApplicationWidget`, beans in widgets, the themes of `spring.flutter.theme.*`, a `WidgetsApp` (`spring.flutter.app.type: widgets`, the type when no design starter is in the application; `material` and `cupertino` come with the two starters below, and the one listed sets the type), the directory of the SQLite databases (no platform code of its own) | yes | `flutter`, `flutter_localizations` (SDK), `markdown`, `path_provider`, `path_provider_platform_interface`, `spring_boot_dart`, `spring_boot_starter_logging`, `spring_web_dart` | `build_runner`, `spring_core_dart_generator`, `flutter_test` (SDK), `plugin_platform_interface`, `spring_boot_starter_test`, `lints`; for its tests and tools only, `spring_boot_starter_flutter_material`, `spring_boot_starter_flutter_cupertino`, `material_ui`, `cupertino_ui` |
| `spring_boot_starter_flutter_material` | Material Design for Flutter apps: the `MaterialApp` of `spring.flutter.app.type: material`, the themes of `spring.flutter.theme.*` as Material's `ThemeData` with its component themes, palettes from a seed color, Material's page route for the navigation starter | yes | `flutter` (SDK), `material_ui`, `spring_boot_dart`, `spring_boot_starter_flutter` | `flutter_test` (SDK), `spring_boot_starter_test`, `lints` |
| `spring_boot_starter_flutter_cupertino` | Cupertino for Flutter apps: the `CupertinoApp` of `spring.flutter.app.type: cupertino`, the themes of `spring.flutter.theme.*` as `CupertinoThemeData`, palettes from a seed color (`material_color_utilities`: Material's color math without its widgets), the iOS page route for the navigation starter | yes | `flutter` (SDK), `cupertino_ui`, `material_color_utilities`, `spring_boot_dart`, `spring_boot_starter_flutter` | `flutter_test` (SDK), `material_ui` (the test that the palette of a seed is Material's own), `spring_boot_starter_test`, `lints` |
| `spring_boot_starter_flutter_security` | Security of Flutter apps, a plugin with its own platform code: the app login (`OAuth2LoginService`), `PlatformSecretStore` (Keychain, Keystore, DPAPI, libsecret), `PlatformAuthorizationWindow` and `LoopbackAuthorizationWindow` (the system's login window), `SecretTemplate`, `PrincipalNotifier` and the widgets that follow the user | yes | `flutter`, `flutter_web_plugins` (SDK), `spring_boot_dart`, `spring_boot_starter_flutter`, `spring_boot_starter_flutter_navigation`, `spring_boot_starter_oauth2_client`, `spring_security_core` | `build_runner`, `spring_core_dart_generator`, `flutter_test` (SDK), `spring_boot_starter_test`, `lints` |
| `spring_boot_starter_flutter_navigation` | Navigation of Flutter apps: `@ScreenRoute` screens, shells with a stack per branch, `RouteTemplate` and `context.route`, the browser's addresses, route and branch scopes, `RouteContentView` | yes | `flutter`, `flutter_web_plugins` (SDK), `spring_boot_dart`, `spring_boot_starter_flutter`, `spring_web_dart` | `build_runner`, `spring_core_dart_generator`, `flutter_test` (SDK), `spring_boot_starter_test`, `lints` |
| `spring_boot_starter_flutter_scene` | 3D scenes of Flutter apps on `flutter_scene`: `SpringSceneView` and `SceneBackdrop` (plain widgets where scenes do not draw), the engine's one start with the splash, the models of `spring.flutter.scene.models.*`, the application's scene, the scenes' tab of the debug panel | yes (from its first release, the one after 0.8.0) | `flutter` (SDK), `flutter_scene` (⚠️ third-party, [an exception](#2-exceptions)), `hooks` and `path` (for `build_hooks.dart`), `vector_math`, `clock` (a scene's time without its pauses), `spring_boot_dart`, `spring_boot_starter_flutter` | `build_runner`, `spring_core_dart_generator`, `flutter_test` (SDK), `spring_boot_starter_test`, `lints` |
| `spring_boot_starter_flutter_signals` | Reactive state in the beans of Flutter apps: `@Signal` fields, `@Computed` values (also from a `Future` or a `Stream`), `@Effect` methods, widgets built again for the fields they read, the Signals tab of the debug panel | yes (from its first release, the one after 0.8.0) | `flutter` (SDK), `signals_core` (⚠️ third-party, [an exception](#2-exceptions)), `spring_boot_dart`, `spring_boot_starter_flutter` | `build_runner`, `spring_core_dart_generator`, `flutter_test` (SDK), `spring_boot_starter_test`, `lints` |
| `spring_boot_starter_flutter_ai` | Generative UI on A2UI: components as beans over introspected data, drawn by their widgets; the conversation and its view | yes (from its first release, the one after 0.10.1) | `a2ui_agent`, `a2ui_core`, `a2ui_flutter` (⚠️ [exceptions](#2-exceptions), with third-party packages through them), `flutter` (SDK), `spring_boot_dart`, `spring_boot_starter_ai`, `spring_boot_starter_flutter` | `build_runner`, `spring_core_dart_generator`, `flutter_test` (SDK), `spring_boot_starter_test`, `lints` |
| `spring_boot_starter_supabase` | Supabase: its database through Spring Data (the REST API, or SQL), its Auth through Spring Security, Realtime as streams, Storage as a template and as declared buckets, Edge Functions as declared interfaces; its own client, no third-party package | not yet (after its tests against the whole of Supabase; a git dependency until then) | `spring_boot_dart`, `spring_boot_starter_ai` (optional: an application gets the AI starter's modules only when it depends on it itself), `spring_boot_starter_cache`, `spring_boot_starter_data`, `spring_boot_starter_logging`, `spring_boot_starter_restclient`, `spring_boot_starter_scheduling`, `spring_boot_starter_websocket`, `spring_security_core`, `spring_web_dart` | same as logging |
| `spring_boot_starter_edge` | The application as a function behind the fetch API: Supabase Edge Functions, Cloudflare Workers, AWS Lambda, Deno Deploy, Netlify, Vercel; the build to JavaScript or WebAssembly and the platforms' entry files | not yet (its first release is to be decided) | `spring_boot_dart`, `spring_boot_starter_logging`, `spring_boot_starter_web`, `spring_web_dart` | `build_runner`, `spring_boot_starter_security`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `spring_boot_starter_test` | Tests (`springBootTest`, `@SpringBootTest`) | yes | `spring_boot_dart`, `spring_web_dart`, `matcher`, `test_api` | `test` |
| `dart_spring_language_server` (`extensions/language_server`) | Language server for the editor extensions | no | `spring_boot_dart`, `spring_core_dart`, `analyzer`, `yaml` | `test` |
| `neon_books_server` (`example/server_guide`) | The server guide: a bookstore's server using every feature | no | the web, security, RestClient, WebSocket, cache and scheduling starters (which bring the rest) | `build_runner`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `ai_guide` (`example/ai_guide`) | The AI guide: Spring AI on a local Ollama, a chapter per Spring profile | no | `spring_boot_starter_ai` (which brings the rest) | `build_runner`, `spring_core_dart_generator` |
| `neon_books_app` (`example/flutter_guide`) | The Flutter guide: the bookstore's app, a client of the server guide | no | `flutter` (SDK), `spring_boot_starter_flutter_security` (which brings the Flutter starter, the OAuth2 client and `spring_security_core`), the RestClient, WebSocket, cache and scheduling starters | `build_runner`, `flutter_lints`, `flutter_test`, `integration_test` (SDK), `spring_boot_starter_test`, `spring_core_dart_generator` |
| `neon_ui` (`example/themes/neon_ui`) | The NEON design system: widgets and a YAML theme for apps of type `widgets` | no | `flutter` (SDK), `spring_boot_starter_flutter` | `build_runner`, `flutter_lints`, `flutter_test` (SDK), `spring_core_dart_generator` |
| `theme_showcase_neon` (`example/themes/neon`) | The NEON theme showcase: an app of type `widgets` on `neon_ui` | no | `flutter` (SDK), `neon_ui`, `spring_boot_starter_flutter` | `build_runner`, `flutter_lints`, `flutter_test` (SDK), `spring_core_dart_generator` |
| `theme_showcase_material` (`example/themes/material`) | The Material theme showcase: every part of the theme on a `MaterialApp` | no | `flutter` (SDK), `spring_boot_starter_flutter` | `build_runner`, `flutter_lints`, `flutter_test` (SDK), `spring_boot_starter_test`, `spring_core_dart_generator` |
| `theme_showcase_cupertino` (`example/themes/cupertino`) | The Cupertino theme showcase: the theme on a `CupertinoApp` | no | `flutter` (SDK), `spring_boot_starter_flutter` | `build_runner`, `flutter_lints`, `flutter_test` (SDK), `spring_boot_starter_test`, `spring_core_dart_generator` |
| `static_site_server` (`example/static_site/server`) | The static site's server: the Flutter web build of `static_site_app` as static files and an API, on one port | no | `spring_boot_starter_web` (which brings the rest) | `build_runner`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `static_site_app` (`example/static_site/app`) | The static site: a Flutter web app of a few pages, built and served by `static_site_server` | no | `flutter` (SDK), `spring_boot_starter_flutter_navigation` (which brings the Flutter starter and `spring_web_dart`) | `build_runner`, `flutter_lints`, `flutter_test` (SDK), `spring_boot_starter_test`, `spring_core_dart_generator` |
| `seo_site_app` (`example/seo_site`) | A Flutter web site with a page for search engines per address (`spring.flutter.web.seo.*`) | no | `flutter` (SDK), `spring_boot_starter_flutter_navigation` (which brings the Flutter starter) | `build_runner`, `flutter_lints`, `flutter_test` (SDK), `spring_boot_starter_test`, `spring_core_dart_generator` |
| `scene_showcase` (`example/scene`) | The scene showcase: a model of the properties, the application's scene under the page, a scene behind a widget, the scenes' debug tab | no | `flutter` (SDK), `spring_boot_starter_flutter_scene` (which brings the Flutter starter), `flutter_scene`, `vector_math` | `build_runner`, `flutter_lints`, `flutter_test` and `integration_test` (SDK), `spring_boot_starter_test`, `spring_core_dart_generator` |
| `bloc_showcase` (`example/bloc`) | The Bloc showcase: a Cubit for the app, a Bloc with an injected service, a Cubit of one screen, their events and changes heard with `@EventListener`; no starter for Bloc | no | `flutter` (SDK), `spring_boot_starter_flutter_navigation` (which brings the Flutter starter), `flutter_bloc` (⚠️ third-party, [an exception](#2-exceptions)) | `build_runner`, `flutter_lints`, `flutter_test` (SDK), `spring_boot_starter_test`, `spring_core_dart_generator` |
| `debug_tour` (`example/debug_tour`) | The debug tour: a small notes app with every Flutter-side starter, whose test opens every tab of the debug panel in every debug theme and every debug overlay | no | `flutter` (SDK), `material_ui`, the Flutter, Material, navigation, signals, data, AI, generative UI and logging starters, `sqlite3` (⚠️ [an exception](#2-exceptions)) | `build_runner`, `flutter_lints`, `flutter_test` (SDK), `spring_boot_starter_test`, `spring_core_dart_generator` |
| `supabase_example_server` (`example/supabase/server`) | The Supabase example's server: a REST API for the users of a Supabase project, over SQL as the caller | no | the web, security and Supabase starters (which bring the rest) and `postgres` (the SQL path: the generator wires the driver for an application that lists its package) | `build_runner`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `supabase_example_function` (`example/supabase/function`) | The Supabase example's Edge Function, written in Dart: a REST API over the project's todos as the caller, compiled for Supabase's Edge Runtime | no | the edge, security and Supabase starters (which bring the rest) | `build_runner`, `spring_core_dart_generator`, `test` |
| `supabase_example_app` (`example/supabase/app`) | The Supabase example's app: sign-in, a live list, an avatar and an Edge Function on a Supabase project | no | `flutter` (SDK), `spring_boot_starter_flutter_security` (which brings the Flutter starter and `spring_security_core`), `spring_boot_starter_supabase` | `build_runner`, `flutter_lints`, `flutter_test` (SDK), `spring_boot_starter_test`, `spring_core_dart_generator` |
| `load_bench` (`tool/load_bench`) | The server the load tests measure (`tool/load.dart`, [Load testing](load-testing.md)): one endpoint per scenario | no | the web, security and data starters (which bring the rest), `crypto`, `postgres`, `sqlite3` | `build_runner`, `spring_core_dart_generator` |
| `edge_checks` (`tool/edge_checks`) | The function the edge starter's tests run in every platform's runtime | no | the edge, security, cache and scheduling starters (which bring the rest) | `build_runner`, `spring_core_dart_generator` |
| `ffi_checks` (`tool/ffi_checks`) | The Supabase Edge Function of `spring_ffi_core`'s stack test: a module read from Storage by `supabase-storage:`, compiled to JavaScript and to WebAssembly | no | the edge and Supabase starters, `spring_ffi_core` (which bring the rest) | `build_runner`, `spring_core_dart_generator`, `test` |
| `telegram_security_checks` (`tool/telegram_security_checks`) | An application with the Telegram starter's Mini App and the web security starter: the tests of the Mini App in Spring Security's chains | no | the Telegram, web and security starters (which bring the rest) | `build_runner`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `combination_checks` (`tool/combination_checks`) | An application whose methods carry method security, the cache, `@Transactional` and `@Retryable` together, with an `@Async` listener: the tests of the advice stacked on one method | no | `spring_security_core`, the cache, data and scheduling starters (which bring the rest), `sqlite3` (⚠️ [an exception](#2-exceptions)) | `build_runner`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `spel_attribute_checks` (`tool/spel_attribute_checks`) | An application that declares annotations of its own whose fields hold SpEL (`@SpelAttribute`), with the aspects and the bean post-processor that evaluate them: the tests of an application's own compiled expressions | no | `spring_boot_dart` (which brings the rest) | `build_runner`, `spring_boot_starter_test`, `spring_core_dart_generator`, `test` |
| `spring_inventory` (`tool/spring_inventory`) | The inventory of Spring's public API and configuration properties against the port's ([Spring parity](../roadmap/spring_parity.md)) | no | `analyzer`, `yaml` | `test` |
| `pub_dev_tags` (`tool/pub_dev_tags`) | The check that pub.dev shows every package for all six platforms and as `is:wasm-ready`, with pub.dev's own tagger; outside the workspace | no | `pana` (exact version) | `lints`, `test` |
| `spring_core_dart_workspace` (root) | The pub workspace | no | — | `lints`, `melos`, `path`, `test`, `very_good_analysis`, `yaml` |

Discontinued, no longer part of the family: `spring_boot_starter_feign`,
whose last version is 0.10.1 (see
[discontinued packages](packages.md#discontinued-packages)). Its folder
stays in the repository, outside CI; no package depends on it.

**One resolution per Flutter package.** Everything except the Flutter
packages is one pub workspace, with one `pubspec.lock` at the root. Each
Flutter package (the Flutter starters and the Flutter apps under
`example/`) resolves on its own, with its own `pubspec.lock`, and reaches
the repository's packages by path. The reason:
`flutter_test` pins `test_api`, which would hold the workspace's `test`
and `build_test` on an analyzer older than `build_runner` and
`source_gen` need. Applications are not affected.

## 4. Graph of the repository's packages

The runtime dependencies (`dependencies:`) between the packages of the
repository. An arrow reads "depends on". External packages are shown
only where a dependency leaves the repository.

```mermaid
graph TD
  core[spring_core_dart]
  boot[spring_boot_dart]
  web[spring_web_dart]
  logging[spring_boot_starter_logging]
  scheduling[spring_boot_starter_scheduling]
  cache[spring_boot_starter_cache]
  restclient[spring_boot_starter_restclient]
  websocket[spring_boot_starter_websocket]
  actuator[spring_boot_actuator]
  webStarter[spring_boot_starter_web]
  actuatorStarter[spring_boot_starter_actuator]
  dataStarter[spring_boot_starter_data]
  securityCore[spring_security_core]
  oauth2Client[spring_boot_starter_oauth2_client]
  securityStarter[spring_boot_starter_security]
  flutterStarter[spring_boot_starter_flutter]
  flutterMaterial[spring_boot_starter_flutter_material]
  flutterCupertino[spring_boot_starter_flutter_cupertino]
  flutterScene[spring_boot_starter_flutter_scene]
  flutterSignals[spring_boot_starter_flutter_signals]
  flutterSecurity[spring_boot_starter_flutter_security]
  supabase[spring_boot_starter_supabase]
  aiStarter[spring_boot_starter_ai]
  testStarter[spring_boot_starter_test]
  generator[spring_core_dart_generator]
  lsp[dart_spring_language_server]

  yaml([yaml])
  clock([clock])
  flutterSdk([Flutter SDK: flutter, flutter_localizations, flutter_web_plugins])
  pathProvider([path_provider, path_provider_platform_interface])
  materialUi([material_ui])
  cupertinoUi([cupertino_ui])
  colorUtilities([material_color_utilities])
  testApi([matcher, test_api])
  codegen([analyzer, build, code_builder, dart_style, glob, path, pub_semver, source_gen, yaml])
  analyzer([analyzer, yaml])
  pointycastle(["⚠️ pointycastle (third-party, to be removed)"])
  flutterSceneEngine(["⚠️ flutter_scene (third-party, the scene starter alone)"])
  signalsCore(["⚠️ signals_core (third-party, the signals starter alone)"])

  core --> yaml
  boot --> core
  web --> core
  logging --> boot
  scheduling --> boot
  scheduling --> logging
  scheduling --> clock
  cache --> boot
  cache --> logging
  restclient --> boot
  restclient --> logging
  restclient --> web
  websocket --> boot
  websocket --> logging
  websocket --> web
  actuator --> boot
  actuator --> logging
  actuator --> web
  dataStarter --> boot
  dataStarter --> logging
  dataStarter --> actuator
  webStarter --> boot
  webStarter --> logging
  webStarter --> web
  actuatorStarter --> actuator
  actuatorStarter --> boot
  actuatorStarter --> logging
  actuatorStarter --> webStarter
  actuatorStarter --> web
  securityCore --> boot
  securityCore --> logging
  securityCore --> pointycastle
  oauth2Client --> boot
  oauth2Client --> logging
  oauth2Client --> restclient
  oauth2Client --> securityCore
  oauth2Client --> web
  oauth2Client --> pointycastle
  securityStarter --> actuator
  securityStarter --> boot
  securityStarter --> oauth2Client
  securityStarter --> webStarter
  securityStarter --> securityCore
  securityStarter --> web
  securityStarter --> pointycastle
  flutterStarter --> boot
  flutterStarter --> logging
  flutterStarter --> flutterSdk
  flutterStarter --> pathProvider
  flutterMaterial --> boot
  flutterMaterial --> flutterStarter
  flutterMaterial --> flutterSdk
  flutterMaterial --> materialUi
  flutterCupertino --> boot
  flutterCupertino --> flutterStarter
  flutterCupertino --> flutterSdk
  flutterCupertino --> cupertinoUi
  flutterCupertino --> colorUtilities
  flutterScene --> boot
  flutterScene --> flutterStarter
  flutterScene --> flutterSdk
  flutterScene --> flutterSceneEngine
  flutterSignals --> boot
  flutterSignals --> flutterStarter
  flutterSignals --> flutterSdk
  flutterSignals --> signalsCore
  flutterSecurity --> boot
  flutterSecurity --> flutterStarter
  flutterSecurity --> oauth2Client
  flutterSecurity --> securityCore
  flutterSecurity --> flutterSdk
  supabase --> boot
  supabase --> cache
  supabase --> dataStarter
  supabase --> logging
  supabase --> restclient
  supabase --> scheduling
  supabase -.->|optional| aiStarter
  supabase --> websocket
  supabase --> securityCore
  supabase --> web
  testStarter --> boot
  testStarter --> web
  testStarter --> testApi
  generator --> core
  generator --> codegen
  lsp --> core
  lsp --> boot
  lsp --> analyzer
```

The same as text:

```
spring_core_dart ─────────────── yaml
├── spring_boot_dart
│   ├── spring_boot_starter_logging
│   │   ├── spring_boot_starter_scheduling   (+ spring_boot_dart, clock)
│   │   ├── spring_boot_starter_cache        (+ spring_boot_dart)
│   │   ├── spring_boot_starter_restclient   (+ spring_boot_dart, spring_web_dart)
│   │   ├── spring_boot_starter_websocket    (+ spring_boot_dart, spring_web_dart)
│   │   ├── spring_boot_actuator             (+ spring_boot_dart, spring_web_dart)
│   │   ├── spring_boot_starter_web          (+ spring_boot_dart, spring_web_dart)
│   │   │   ├── spring_boot_starter_actuator (+ spring_boot_actuator)
│   │   │   └── spring_boot_starter_security (+ spring_boot_actuator, the OAuth2 client, spring_security_core, ⚠️ pointycastle)
│   │   ├── spring_security_core             (+ spring_boot_dart, ⚠️ pointycastle)
│   │   │   ├── spring_boot_starter_oauth2_client (+ the RestClient starter, spring_web_dart, ⚠️ pointycastle)
│   │   │   └── spring_boot_starter_supabase (+ the cache, data, RestClient, scheduling and WebSocket starters, spring_boot_dart, spring_web_dart; the AI starter as an optional dependency)
│   │   └── spring_boot_starter_flutter      (+ spring_boot_dart, Flutter SDK, path_provider)
│   │       ├── spring_boot_starter_flutter_material (+ spring_boot_dart, material_ui)
│   │       ├── spring_boot_starter_flutter_cupertino (+ spring_boot_dart, cupertino_ui, material_color_utilities)
│   │       ├── spring_boot_starter_flutter_scene (+ spring_boot_dart, ⚠️ flutter_scene, clock, hooks, path, vector_math)
│   │       ├── spring_boot_starter_flutter_signals (+ spring_boot_dart, ⚠️ signals_core)
│   │       └── spring_boot_starter_flutter_security (+ the OAuth2 client, spring_security_core, flutter_web_plugins)
│   ├── spring_boot_starter_test             (+ spring_web_dart, matcher, test_api)
│   └── dart_spring_language_server          (+ spring_core_dart, analyzer, yaml)
├── spring_web_dart
└── spring_core_dart_generator               (+ the code generation packages, section 6)
```

**Re-exports.** Each package re-exports the packages it builds on, so an
application lists and imports only the starter it chooses:
`spring_boot_dart` exports `spring_core_dart`; the logging starter
exports `spring_boot_dart`; every other starter and
`spring_security_core` export the logging starter; RestClient, WebSocket
and web also export `spring_web_dart`; `spring_boot_starter_actuator` exports
the web starter and `spring_boot_actuator` (which exports
`MappingDescriptions` of `spring_web_dart`); `spring_boot_starter_security`
exports the web starter, `spring_security_core` and the OAuth2 client
(for `oauth2Login()`, so a server lists the security starter alone);
the OAuth2 client exports the RestClient starter and `spring_security_core`;
the Supabase starter exports the cache, data, RestClient, scheduling and
WebSocket starters, `spring_security_core` and `spring_web_dart` (not
the AI starter, an optional dependency of its `ai.dart`);
`spring_boot_starter_flutter_material` and
`spring_boot_starter_flutter_cupertino` export the Flutter starter (not
`material_ui` or `cupertino_ui`: an app lists the design library whose
widgets it uses);
`spring_boot_starter_flutter_security` exports the Flutter starter, the
OAuth2 client and `spring_security_core` (so an app with a login lists
it alone); the test starter exports `spring_boot_dart` and `spring_web_dart`. The
plan behind it: [roadmap/dependencies.md](../roadmap/dependencies.md).

**The WebSocket starter's server side runs on the web starter without
depending on it.** `spring_boot_starter_websocket` registers its
`WebSocketHandlerMapping` as a `HandlerMapping` of `spring_web_dart`, and
the web starter's dispatcher asks every such bean. An application that
wants WebSocket endpoints lists both starters; one with WebSocket clients
only (a Flutter app) lists the WebSocket starter alone and starts no
server. The web and security starters have the WebSocket starter as a
dev dependency only, for their tests.

**Dev dependencies between the repository's packages.** The packages
whose examples or tests use generated code have `build_runner` and
`spring_core_dart_generator` as dev dependencies. The starters and
`spring_security_core` test with `spring_boot_starter_test`.
`spring_core_dart` has `spring_boot_dart` as a dev dependency for its
example, and the generator has it for its tests, because generated code
imports the runtime. Pub allows these cycles because they go through
`dev_dependencies`.

## 5. What an application gets

The external packages an application gets at run time when it lists one
package of the family. Packages of the repository are left out.

| The application lists | External packages at run time |
|---|---|
| `spring_core_dart`, `spring_boot_dart`, `spring_web_dart` or any Dart starter (logging, cache, RestClient, WebSocket, web, actuator) | 6: `yaml` and its dependencies `collection`, `path`, `source_span`, `string_scanner`, `term_glyph` |
| `spring_boot_starter_scheduling` | the 6 above, plus `clock` (no dependencies): 7 |
| `spring_security_core`, `spring_boot_starter_oauth2_client`, `spring_boot_starter_security` or `spring_boot_starter_supabase` (through `spring_security_core`) | the 6 above, plus ⚠️ `pointycastle` (third-party, [to be removed](#pointycastle-third-party-to-be-removed)) and its `convert` and `typed_data` (`dart.dev`): 9 |
| `spring_boot_starter_flutter` | the 6 above, plus the Flutter SDK (`flutter`, `flutter_localizations`, `sky_engine`) and what the SDK pins: `characters`, `clock`, `intl`, `listen`, `material_color_utilities`, `meta`, `vector_math`; and `path_provider` (`flutter.dev`) with its platform packages `path_provider_android`, `path_provider_foundation`, `path_provider_linux`, `path_provider_windows`, `path_provider_platform_interface`, `plugin_platform_interface`, `platform`, `xdg_directories`, the FFI packages `ffi`, `jni`, `jni_flutter`, `jni_util`, `objective_c` and, for their build hooks, `code_assets`, `hooks`, `record_use` (`dart.dev`) |
| `spring_boot_starter_flutter_material` | those of the Flutter starter, plus `material_ui` and the `cupertino_ui` it depends on (`flutter.dev`); what the two need (`collection`, `flutter_localizations`, `intl`, `material_color_utilities`, `vector_math`) is there already |
| `spring_boot_starter_flutter_cupertino` | those of the Flutter starter, plus `cupertino_ui` (`flutter.dev`); the `material_color_utilities` it lists is there already, with `flutter` |
| `spring_boot_starter_flutter_security` | those of the Flutter starter, plus `flutter_web_plugins` (Flutter SDK) and those of the security packages: ⚠️ `pointycastle`, `convert`, `typed_data` |
| `spring_boot_starter_flutter_scene` | those of the Flutter starter, plus ⚠️ `flutter_scene` (third-party, `bdero.dev`) and what it brings: `scene` and `flutter_gpu_shaders` (`bdero.dev`), `image` and `archive` (`taosengine.com`), `posix` (`onepub.dev`), `flat_buffers` (no publisher), `data_assets`, `web`, `yaml_edit` (the Dart team), `flutter_gpu` (Flutter SDK) |
| `spring_boot_starter_flutter_signals` | those of the Flutter starter, plus ⚠️ `signals_core` and its `preact_signals` (third-party, `rodydavis.com`) |

All of them are Dart or Flutter team packages, except
`material_color_utilities` (Google's Material team), which `package:flutter` itself depends on, and ⚠️ `pointycastle`, the security
packages' cryptography: a third-party package, [to be
removed](#pointycastle-third-party-to-be-removed).
An app with the scene starter also gets ⚠️ `flutter_scene` and the
third-party packages it brings (the row above): the 3D engine is the one
[exception](#2-exceptions) made for a starter, and only that starter's
apps have it.

```
yaml                       tools.dart.dev
├── collection             dart.dev
├── source_span            tools.dart.dev
│   ├── collection
│   ├── path               dart.dev
│   └── term_glyph         tools.dart.dev
└── string_scanner         tools.dart.dev
    └── source_span

clock                      tools.dart.dev

pointycastle               ⚠️ bouncycastle.org: third-party, to be removed
├── collection
└── convert                dart.dev
    └── typed_data         dart.dev
        └── collection

flutter                    Flutter SDK
├── characters             dart.dev
├── collection
├── listen                 flutter.dev
│   └── meta
├── material_color_utilities   material.io (exception)
│   └── collection
├── meta                   dart.dev
├── sky_engine             Flutter SDK
└── vector_math            flutter.dev
flutter_localizations      Flutter SDK
├── flutter
├── intl                   dart.dev
│   ├── clock              tools.dart.dev
│   ├── meta
│   └── path
└── path

material_ui                flutter.dev (the Material starter)
├── collection
├── cupertino_ui           flutter.dev (the Cupertino starter)
│   ├── collection
│   ├── flutter
│   ├── flutter_localizations
│   └── intl
├── flutter
├── flutter_localizations
├── intl
├── material_color_utilities
└── vector_math

path_provider              flutter.dev
├── flutter
├── path_provider_platform_interface   flutter.dev
│   ├── flutter
│   ├── platform           dart.dev
│   └── plugin_platform_interface   flutter.dev
├── path_provider_android  flutter.dev
│   ├── jni                dart.dev
│   │   ├── ffi            dart.dev
│   │   └── jni_util       dart.dev
│   └── jni_flutter        dart.dev
├── path_provider_foundation   flutter.dev
│   ├── ffi
│   └── objective_c        dart.dev
│       └── code_assets, hooks, record_use   dart.dev
├── path_provider_linux    flutter.dev
│   ├── ffi
│   ├── path
│   └── xdg_directories    flutter.dev
└── path_provider_windows  flutter.dev
    ├── ffi
    └── path
```

The dev dependencies (`build_runner`, the generator,
`spring_boot_starter_test`, `test`) are build and test tools. They are
never compiled into the application.

## 6. Code generation

`spring_core_dart_generator` and `build_runner` are dev dependencies of
an application: they run on the developer's machine and in CI, never in
the application. Together they reach 50 packages, all from the Dart and
Google teams.

```
spring_core_dart_generator
├── spring_core_dart
├── analyzer          → _fe_analyzer_shared, collection, convert, crypto, glob, meta,
│                       package_config, path, pub_semver, source_span, watcher, yaml
├── build             → analyzer, crypto, glob, logging, package_config, path
├── code_builder      → built_collection, built_value, collection, matcher, meta
├── dart_style        → analyzer, args, collection, package_config, path, pub_semver,
│                       source_span, yaml
├── glob              → async, collection, file, path, string_scanner
├── path
├── pub_semver        → collection
├── source_gen        → analyzer, async, build, dart_style, glob, path, pub_semver,
│                       source_span, yaml
└── yaml              → collection, source_span, string_scanner

build_runner          → analyzer, args, async, build, build_config, build_daemon,
                        built_collection, built_value, collection, convert, crypto,
                        dart_style, glob, graphs, http_multi_server, io, json_annotation,
                        logging, meta, mime, package_config, path, pool, pub_semver,
                        shelf, shelf_web_socket, stream_transform, watcher,
                        web_socket_channel, yaml
├── build_config      → checked_yaml, json_annotation, path, pubspec_parse
├── build_daemon      → built_collection, built_value, crypto, http_multi_server,
│                       logging, package_config, path, pool, pub_semver, shelf,
│                       shelf_web_socket, stream_transform, watcher,
│                       web_socket_channel, yaml
└── pubspec_parse     → checked_yaml, collection, json_annotation, pub_semver, yaml
```

`google.dev` packages on this path: `json_annotation` and `checked_yaml`,
through `build_config` and `pubspec_parse`.

## 7. Tests

| Package | Brings | Used by |
|---|---|---|
| `test` (`dart.dev`) | `test_core`, `test_api`, `matcher`, `coverage`, `analyzer`, `shelf` and its handlers, `web_socket_channel`, `webkit_inspection_protocol` (`google.dev`), `node_preamble` (exception), ... | every Dart package of the repository (dev) |
| `test_api`, `matcher` (`tools.dart.dev`, `dart.dev`) | `async`, `boolean_selector`, `collection`, `meta`, `path`, `source_span`, `stack_trace`, `stream_channel`, `string_scanner`, `term_glyph` | `spring_boot_starter_test` (runtime: the test starter is built on them) |
| `build_test` (`tools.dart.dev`) | `build`, `build_runner`, `test`, `test_core`, `html` → `csslib` | `spring_core_dart_generator` (dev) |
| `coverage` (`tools.dart.dev`) | `vm_service`, `source_maps`, `cli_config`, `cli_util` → `ffi` | `spring_core_dart`, `spring_core_dart_generator` (dev); `test` |
| `flutter_test` (Flutter SDK) | `fake_async`, `leak_tracker`, `leak_tracker_testing`, `leak_tracker_flutter_testing` (`flutter.dev`), `test_api`, `matcher`, `vector_math` | the Flutter packages (dev) |

`spring_boot_starter_test` depends on `test_api` and `matcher` rather than
on `package:test`. That way it works both with `package:test` and with
`flutter_test`, which pins its own `test_api`.

## 8. Lints, the language server and the workspace tools

- **Lints.** `very_good_analysis` (an [exception](#2-exceptions)) for the
  workspace, with the rules switched off listed and explained in
  `analysis_options.yaml`; `lints` (`dart.dev`) for
  `spring_boot_starter_flutter`, `spring_boot_starter_flutter_material`,
  `spring_boot_starter_flutter_cupertino` and
  `spring_boot_starter_flutter_security`,
  which resolve outside the workspace;
  `flutter_lints` (`flutter.dev`, built on `lints`) for the Flutter
  examples.
- **Language server** (`extensions/language_server`). Runtime: `analyzer`
  and `yaml`, plus `spring_core_dart` and `spring_boot_dart`. 18 external
  packages, all from the Dart team.
- **Workspace root.** `path`, `test`, `yaml` for `tool/` and its tests;
  `melos` for the scripts. `melos` is the only third-party package the
  repository asks for directly ([section 2](#2-exceptions)).

## 9. Every package

Every package from outside the repository, in its resolutions (the
pub workspace and the Flutter packages). Columns:

- **Publisher:** the publisher on pub.dev. ⚠️ marks a package outside the
  rule, with the exception that allows it.
- **Needed for:**
  - *app*: an application at run time;
  - *codegen*: the generator and `build_runner`;
  - *tests*: `test`, `flutter_test`, `build_test`, `coverage`, the test starter;
  - *lints*;
  - *language server*;
  - *melos*: the workspace scripts.
- **Depends on** and **Pulled in by:** the edges of the graph. "(dev)"
  marks a dev dependency of a repository package.

| Package | Publisher | Needed for | Depends on | Pulled in by |
|---|---|---|---|---|
| `_fe_analyzer_shared` | `tools.dart.dev` | codegen, tests, language server | `meta` | `analyzer` |
| `a2ui_agent` | `labs.flutter.dev` — an exception (A2UI) | app (the AI starters) | `a2ui_core`, `antlr4`, `meta` | `spring_boot_starter_ai`, `spring_boot_starter_flutter_ai` |
| `a2ui_core` | `labs.flutter.dev` — an exception (A2UI) | app (the AI starters), tests | `collection`, `intl`, `json_schema_builder`, `logging`, `meta`, `preact_signals` | `a2ui_agent`, `spring_boot_starter_ai`, `spring_boot_starter_flutter_ai`, `spring_boot_starter_telegram` (dev) |
| `analyzer` | `tools.dart.dev` | codegen, tests, language server | `_fe_analyzer_shared`, `collection`, `convert`, `crypto`, `glob`, `meta`, `package_config`, `path`, `pub_semver`, `source_span`, `watcher`, `yaml` | `build`, `build_runner`, `dart_spring_language_server`, `dart_style`, `source_gen`, `spring_core_dart_generator`, `test`, `test_core` |
| `ansi_styles` | ⚠️ `invertase.io` — only through `melos` | melos only | — | `melos` |
| `antlr4` | ⚠️ `lingyu.li` — only through `a2ui_agent` | app (the AI starters) | `collection`, `logging` | `a2ui_agent` |
| `args` | `dart.dev` | app, codegen, tests, melos | — | `build_runner`, `cli_config`, `coverage`, `dart_style`, `jni`, `json_schema_builder`, `markdown`, `melos`, `test_core`, `xml` |
| `async` | `dart.dev` | codegen, tests, language server, melos | `collection`, `meta` | `build_runner`, `frontend_server_client`, `glob`, `http`, `http_multi_server`, `matcher`, `melos`, `pool`, `postgres`, `shelf`, `source_gen`, `stream_channel`, `test`, `test_api`, `test_core`, `watcher`, `web_socket_channel` |
| `boolean_selector` | `tools.dart.dev` | codegen, tests | `source_span`, `string_scanner` | `test`, `test_api`, `test_core` |
| `buffer` | ⚠️ `agilord.com` — only through `postgres` | tests (data starter) | — | `postgres` |
| `build` | `dart.dev` | codegen, tests | `analyzer`, `crypto`, `glob`, `logging`, `package_config`, `path` | `build_runner`, `build_test`, `source_gen`, `spring_core_dart_generator` |
| `build_config` | `tools.dart.dev` | codegen, tests | `checked_yaml`, `json_annotation`, `path`, `pubspec_parse` | `build_runner`, `build_test` |
| `build_daemon` | `tools.dart.dev` | codegen, tests | `built_collection`, `built_value`, `crypto`, `http_multi_server`, `logging`, `package_config`, `path`, `pool`, `pub_semver`, `shelf`, `shelf_web_socket`, `stream_transform`, `watcher`, `web_socket_channel`, `yaml` | `build_runner` |
| `build_runner` | `tools.dart.dev` | codegen, tests | `analyzer`, `args`, `async`, `build`, `build_config`, `build_daemon`, `built_collection`, `built_value`, `collection`, `convert`, `crypto`, `dart_style`, `glob`, `graphs`, `http_multi_server`, `io`, `json_annotation`, `logging`, `meta`, `mime`, `package_config`, `path`, `pool`, `pub_semver`, `shelf`, `shelf_web_socket`, `stream_transform`, `watcher`, `web_socket_channel`, `yaml` | `build_test`, `neon_books_app` (dev), `spring_boot_actuator` (dev), `spring_boot_dart` (dev), `spring_boot_starter_actuator` (dev), `spring_boot_starter_cache` (dev), `spring_boot_starter_flutter` (dev), `spring_boot_starter_logging` (dev), `spring_boot_starter_oauth2_client` (dev), `spring_boot_starter_scheduling` (dev), `spring_boot_starter_security` (dev), `spring_boot_starter_web` (dev), `spring_boot_starter_websocket` (dev), `spring_boot_starter_supabase` (dev), `spring_core_dart` (dev), `spring_security_core` (dev), `neon_books_server` (dev) |
| `build_test` | `tools.dart.dev` | tests | `build`, `build_config`, `build_runner`, `built_collection`, `crypto`, `glob`, `html`, `logging`, `matcher`, `package_config`, `path`, `stream_transform`, `test`, `test_core`, `watcher` | `spring_core_dart_generator` (dev) |
| `built_collection` | `dart.dev` | codegen, tests | — | `build_daemon`, `build_runner`, `build_test`, `built_value`, `code_builder` |
| `built_value` | `dart.dev` | codegen, tests | `built_collection`, `collection`, `fixnum`, `meta` | `build_daemon`, `build_runner`, `code_builder` |
| `characters` | `dart.dev` | app, tests | — | `flutter`, `json_schema_builder` |
| `charcode` | ⚠️ `infimum.dk` — only through `melos` and `postgres` | melos, tests (data starter) | — | `postgres`, `prompts` |
| `checked_yaml` | `google.dev` | codegen, tests, melos | `json_annotation`, `source_span`, `yaml` | `build_config`, `pubspec_parse` |
| `cli_config` | `tools.dart.dev` | tests | `args`, `yaml` | `coverage` |
| `cli_launcher` | ⚠️ `gabriel.terwesten.net` — only through `melos` | melos only | `path`, `yaml` | `melos` |
| `cli_util` | `tools.dart.dev` | tests, melos | `ffi`, `meta`, `path` | `coverage`, `melos` |
| `clock` | `tools.dart.dev` | app, tests | — | `fake_async`, `flutter_test`, `intl`, `leak_tracker`, `spring_boot_starter_scheduling` |
| `code_assets` | `dart.dev` | app (Flutter build hooks), tests (data starter) | `collection`, `hooks`, `logging` | `native_toolchain_c`, `objective_c`, `sqlite3` |
| `code_builder` | `tools.dart.dev` | codegen | `built_collection`, `built_value`, `collection`, `matcher`, `meta` | `spring_core_dart_generator` |
| `collection` | `dart.dev` | app, codegen, tests, language server, melos | — | `a2ui_core`, `analyzer`, `antlr4`, `async`, `build_runner`, `built_value`, `code_assets`, `code_builder`, `cupertino_ui`, `dart_style`, `fake_async`, `flutter`, `flutter_test`, `glob`, `graphs`, `hooks`, `http_parser`, `jni`, `json_schema_builder`, `leak_tracker`, `material_color_utilities`, `material_ui`, `melos`, `objective_c`, `petitparser`, `pointycastle`, `postgres`, `pub_semver`, `pubspec_parse`, `record_use`, `shelf`, `source_span`, `sqlite3`, `test`, `test_api`, `test_core`, `typed_data`, `xml`, `yaml`, `yaml_edit` |
| `conventional_commit` | ⚠️ `invertase.io` — only through `melos` | melos only | — | `melos` |
| `convert` | `dart.dev` | app (security), codegen, tests, language server | `typed_data` | `analyzer`, `build_runner`, `pointycastle`, `shelf_static` |
| `coverage` | `tools.dart.dev` | tests | `args`, `cli_config`, `cli_util`, `glob`, `logging`, `meta`, `package_config`, `path`, `source_maps`, `stack_trace`, `vm_service`, `yaml` | `spring_core_dart` (dev), `spring_core_dart_generator` (dev), `test`, `test_core` |
| `crypto` | `dart.dev` | codegen, tests, language server, melos, the load bench, `tool/sqlite_wasm.dart` | `typed_data` | `analyzer`, `build`, `build_daemon`, `build_runner`, `build_test`, `hooks`, `load_bench`, `melos`, `postgres`, `sqlite3`, `web_socket_channel` |
| `csslib` | `tools.dart.dev` | tests | `source_span` | `html` |
| `cupertino_ui` | `flutter.dev` | app (Flutter), tests | `collection`, `flutter`, `flutter_localizations`, `intl` | `material_ui`, `spring_boot_starter_flutter` (dev), `spring_boot_starter_flutter_cupertino` |
| `dart_style` | `tools.dart.dev` | codegen, tests | `analyzer`, `args`, `collection`, `package_config`, `path`, `pub_semver`, `source_span`, `yaml` | `build_runner`, `source_gen`, `spring_core_dart_generator` |
| `decimal` | ⚠️ none — only through `json_schema_builder` | app (the AI starters) | `intl`, `rational` | `json_schema_builder` |
| `email_validator` | ⚠️ none — only through `json_schema_builder` | app (the AI starters) | — | `json_schema_builder` |
| `fake_async` | `dart.dev` | tests | `clock`, `collection` | `flutter_test`, `spring_boot_starter_scheduling` (dev) |
| `ffi` | `dart.dev` | app (Flutter), tests, melos | — | `cli_util`, `jni`, `objective_c`, `path_provider_foundation`, `path_provider_linux`, `path_provider_windows`, `sqlite3` |
| `file` | `tools.dart.dev` | codegen, tests, language server, melos | `meta`, `path` | `glob`, `melos`, `native_toolchain_c`, `process` |
| `fixnum` | `dart.dev` | codegen, tests | — | `built_value` |
| `flutter` | Flutter SDK | app, tests | `characters`, `collection`, `listen`, `material_color_utilities`, `meta`, `sky_engine`, `vector_math` | `cupertino_ui`, `flutter_localizations`, `flutter_test`, `flutter_web_plugins`, `jni_flutter`, `leak_tracker_flutter_testing`, `material_ui`, `neon_books_app`, `path_provider`, `path_provider_android`, `path_provider_foundation`, `path_provider_linux`, `path_provider_platform_interface`, `path_provider_windows`, `spring_boot_starter_flutter`, `spring_boot_starter_flutter_cupertino`, `spring_boot_starter_flutter_material`, `spring_boot_starter_flutter_security` |
| `flutter_lints` | `flutter.dev` | lints | `lints` | `neon_books_app` (dev) |
| `flutter_localizations` | Flutter SDK | app | `flutter`, `intl`, `path` | `cupertino_ui`, `material_ui`, `spring_boot_starter_flutter` |
| `flutter_test` | Flutter SDK | tests | `clock`, `collection`, `fake_async`, `flutter`, `leak_tracker_flutter_testing`, `matcher`, `meta`, `path`, `stack_trace`, `stream_channel`, `test_api`, `vector_math` | `neon_books_app` (dev), `spring_boot_starter_flutter` (dev), `spring_boot_starter_flutter_cupertino` (dev), `spring_boot_starter_flutter_material` (dev), `spring_boot_starter_flutter_security` (dev) |
| `flutter_web_plugins` | Flutter SDK | app | `flutter` | `spring_boot_starter_flutter_security` (the plugin's web entry) |
| `frontend_server_client` | `tools.dart.dev` | tests | `async`, `package_config`, `path` | `test_core` |
| `glob` | `tools.dart.dev` | codegen, tests, language server, melos | `async`, `collection`, `file`, `path`, `string_scanner` | `analyzer`, `build`, `build_runner`, `build_test`, `coverage`, `melos`, `native_toolchain_c`, `source_gen`, `spring_core_dart_generator`, `test_core` |
| `graphs` | `tools.dart.dev` | codegen, tests, melos | `collection` | `build_runner`, `melos` |
| `hooks` | `dart.dev` | app (Flutter build hooks), tests (data starter: SQLite's build hook) | `collection`, `crypto`, `logging`, `pub_semver`, `record_use`, `yaml` | `code_assets`, `native_toolchain_c`, `objective_c`, `sqlite3` |
| `html` | `tools.dart.dev` | tests | `csslib`, `source_span` | `build_test` |
| `http` | `dart.dev` | app (the AI starters), melos | `async`, `http_parser`, `meta`, `web` | `json_schema_builder`, `melos`, `pub_updater` |
| `http_multi_server` | `tools.dart.dev` | codegen, tests | `async` | `build_daemon`, `build_runner`, `test` |
| `http_parser` | `dart.dev` | codegen, tests, melos | `collection`, `source_span`, `string_scanner`, `typed_data` | `http`, `shelf`, `shelf_static` |
| `intl` | `dart.dev` | app | `clock`, `meta`, `path` | `a2ui_core`, `cupertino_ui`, `decimal`, `flutter_localizations`, `material_ui` |
| `io` | `tools.dart.dev` | codegen, tests, melos | `meta`, `path`, `string_scanner` | `build_runner`, `prompts`, `test`, `test_core` |
| `jni` | `dart.dev` | app (Flutter, Android) | `args`, `collection`, `ffi`, `jni_util`, `meta`, `package_config`, `path`, `plugin_platform_interface` | `jni_flutter`, `path_provider_android` |
| `jni_flutter` | `dart.dev` | app (Flutter, Android) | `flutter`, `jni` | `path_provider_android` |
| `jni_util` | `dart.dev` | app (Flutter, Android) | `path` | `jni` |
| `json_annotation` | `google.dev` | codegen, tests, melos | `meta` | `build_config`, `build_runner`, `checked_yaml`, `pub_updater`, `pubspec_parse` |
| `json_schema_builder` | `labs.flutter.dev` — an exception (A2UI) | app (the AI starters) | `args`, `characters`, `collection`, `decimal`, `email_validator`, `http`, `logging` | `a2ui_core`, `spring_boot_starter_ai` |
| `leak_tracker` | `tools.dart.dev` | tests | `clock`, `collection`, `meta`, `path`, `vm_service` | `leak_tracker_flutter_testing`, `leak_tracker_testing` |
| `leak_tracker_flutter_testing` | `flutter.dev` | tests | `flutter`, `leak_tracker`, `leak_tracker_testing`, `matcher`, `meta` | `flutter_test` |
| `leak_tracker_testing` | `tools.dart.dev` | tests | `leak_tracker`, `matcher`, `meta` | `leak_tracker_flutter_testing` |
| `lints` | `dart.dev` | lints | — | `flutter_lints`, `spring_boot_starter_flutter` (dev), `spring_boot_starter_flutter_cupertino` (dev), `spring_boot_starter_flutter_material` (dev), `spring_boot_starter_flutter_security` (dev), `spring_core_dart_workspace` (dev) |
| `listen` | `flutter.dev` | app, tests | `meta` | `flutter` |
| `logging` | `dart.dev` | app (the AI starters), codegen, tests | — | `a2ui_core`, `antlr4`, `build`, `build_daemon`, `build_runner`, `build_test`, `code_assets`, `coverage`, `hooks`, `json_schema_builder`, `native_toolchain_c`, `objective_c`, `webkit_inspection_protocol` |
| `markdown` | `tools.dart.dev` | app, codegen | `args`, `meta` | `spring_boot_starter_flutter`, `spring_core_dart_generator` |
| `matcher` | `dart.dev` | codegen, tests | `async`, `meta`, `stack_trace`, `term_glyph`, `test_api` | `build_test`, `code_builder`, `flutter_test`, `leak_tracker_flutter_testing`, `leak_tracker_testing`, `spring_boot_starter_test`, `test` |
| `material_color_utilities` | ⚠️ `material.io` — exception: `package:flutter` depends on it | app, tests | `collection` | `flutter`, `material_ui`, `spring_boot_starter_flutter_cupertino` |
| `material_ui` | `flutter.dev` | app (Flutter), tests | `collection`, `cupertino_ui`, `flutter`, `flutter_localizations`, `intl`, `material_color_utilities`, `vector_math` | `spring_boot_starter_flutter` (dev), `spring_boot_starter_flutter_cupertino` (dev), `spring_boot_starter_flutter_material` |
| `melos` | ⚠️ `invertase.io` — exception: workspace tool | melos only | `ansi_styles`, `args`, `async`, `cli_launcher`, `cli_util`, `collection`, `conventional_commit`, `crypto`, `file`, `glob`, `graphs`, `http`, `meta`, `mustache_template`, `path`, `platform`, `pool`, `prompts`, `pub_semver`, `pub_updater`, `pubspec_parse`, `string_scanner`, `xml`, `yaml`, `yaml_edit` | `spring_core_dart_workspace` (dev) |
| `meta` | `dart.dev` | app, codegen, tests, language server, melos | — | `_fe_analyzer_shared`, `a2ui_agent`, `a2ui_core`, `analyzer`, `async`, `build_runner`, `built_value`, `cli_util`, `code_builder`, `coverage`, `file`, `flutter`, `flutter_test`, `http`, `intl`, `io`, `jni`, `json_annotation`, `leak_tracker`, `leak_tracker_flutter_testing`, `leak_tracker_testing`, `listen`, `matcher`, `melos`, `native_toolchain_c`, `objective_c`, `package_config`, `petitparser`, `platform`, `plugin_platform_interface`, `postgres`, `preact_signals`, `record_use`, `sqlite3`, `test_api`, `test_core`, `xdg_directories`, `xml`, `yaml_edit` |
| `mime` | `tools.dart.dev` | codegen, tests | — | `build_runner`, `shelf_static` |
| `mustache_template` | `flutter.dev` | melos only | — | `melos` |
| `native_toolchain_c` | `labs.dart.dev` | tests (data starter: builds SQLite) | `code_assets`, `file`, `glob`, `hooks`, `logging`, `meta`, `process`, `pub_semver` | `sqlite3` |
| `node_preamble` | ⚠️ none — exception: pulled by `test` | tests | — | `test` |
| `objective_c` | `dart.dev` | app (Flutter, iOS and macOS) | `code_assets`, `collection`, `ffi`, `hooks`, `logging`, `meta`, `pub_semver` | `path_provider_foundation` |
| `package_config` | `tools.dart.dev` | codegen, tests, language server | `meta` | `analyzer`, `build`, `build_daemon`, `build_runner`, `build_test`, `coverage`, `dart_style`, `frontend_server_client`, `jni`, `spring_core_dart_generator` (dev), `test`, `test_core` |
| `path` | `dart.dev` | app, codegen, tests, language server, melos | — | `analyzer`, `build`, `build_config`, `build_daemon`, `build_runner`, `build_test`, `cli_launcher`, `cli_util`, `coverage`, `dart_style`, `file`, `flutter_localizations`, `flutter_test`, `frontend_server_client`, `glob`, `intl`, `io`, `jni`, `jni_util`, `leak_tracker`, `melos`, `path_provider_linux`, `path_provider_windows`, `process`, `shelf`, `shelf_packages_handler`, `shelf_static`, `source_gen`, `source_map_stack_trace`, `source_span`, `spring_core_dart_generator`, `spring_core_dart_workspace` (dev), `sqlite3`, `stack_trace`, `test`, `test_core`, `watcher`, `xdg_directories` |
| `path_provider` | `flutter.dev` | app (Flutter) | `flutter`, `path_provider_android`, `path_provider_foundation`, `path_provider_linux`, `path_provider_platform_interface`, `path_provider_windows` | `spring_boot_starter_flutter` |
| `path_provider_android` | `flutter.dev` | app (Flutter, Android) | `flutter`, `jni`, `jni_flutter`, `path_provider_platform_interface` | `path_provider` |
| `path_provider_foundation` | `flutter.dev` | app (Flutter, iOS and macOS) | `ffi`, `flutter`, `objective_c`, `path_provider_platform_interface` | `path_provider` |
| `path_provider_linux` | `flutter.dev` | app (Flutter, Linux) | `ffi`, `flutter`, `path`, `path_provider_platform_interface`, `xdg_directories` | `path_provider` |
| `path_provider_platform_interface` | `flutter.dev` | app (Flutter) | `flutter`, `platform`, `plugin_platform_interface` | `path_provider`, `path_provider_android`, `path_provider_foundation`, `path_provider_linux`, `path_provider_windows`, `spring_boot_starter_flutter` |
| `path_provider_windows` | `flutter.dev` | app (Flutter, Windows) | `ffi`, `flutter`, `path`, `path_provider_platform_interface` | `path_provider` |
| `petitparser` | ⚠️ `lukas-renggli.ch` — only through `melos` | melos only | `collection`, `meta` | `xml` |
| `platform` | `dart.dev` | app (Flutter), melos | `meta` | `melos`, `path_provider_platform_interface`, `process` |
| `plugin_platform_interface` | `flutter.dev` | app (Flutter), tests | `meta` | `jni`, `path_provider_platform_interface`, `spring_boot_starter_flutter` (dev) |
| `pointycastle` | ⚠️ `bouncycastle.org` — third-party, [to be removed](#pointycastle-third-party-to-be-removed) | app (security, OAuth2 client) | `collection`, `convert` | `spring_boot_starter_oauth2_client`, `spring_boot_starter_security`, `spring_security_core` |
| `pool` | `tools.dart.dev` | codegen, tests, melos | `async`, `stack_trace` | `build_daemon`, `build_runner`, `melos`, `postgres`, `test`, `test_core` |
| `postgres` | ⚠️ `agilord.com` — [exception](#2-exceptions): the data starter's tests, the load bench | tests (data starter), the load bench | `async`, `buffer`, `charcode`, `collection`, `crypto`, `meta`, `pool`, `stack_trace`, `stream_channel` | `spring_boot_starter_data` (dev), `load_bench` |
| `preact_signals` | ⚠️ `rodydavis.com` — only through `a2ui_core` (and `signals_core`) | app (the AI starters, the signals starter) | `meta` | `a2ui_core`, `signals_core` |
| `process` | `tools.dart.dev` | melos only | `file`, `path`, `platform` | `native_toolchain_c`, `pub_updater` |
| `prompts` | ⚠️ none — only through `melos` | melos only | `charcode`, `io` | `melos` |
| `pub_semver` | `tools.dart.dev` | codegen, tests, language server, melos | `collection` | `analyzer`, `build_daemon`, `build_runner`, `dart_style`, `hooks`, `melos`, `native_toolchain_c`, `objective_c`, `pub_updater`, `pubspec_parse`, `record_use`, `source_gen`, `spring_core_dart_generator` |
| `pub_updater` | ⚠️ `verygood.ventures` — only through `melos` | melos only | `http`, `json_annotation`, `process`, `pub_semver` | `melos` |
| `pubspec_parse` | `tools.dart.dev` | codegen, tests, melos | `checked_yaml`, `collection`, `json_annotation`, `pub_semver`, `yaml` | `build_config`, `melos` |
| `rational` | ⚠️ none — only through `decimal` | app (the AI starters) | — | `decimal` |
| `record_use` | `dart.dev` | app (Flutter build hooks), tests (data starter) | `collection`, `meta`, `pub_semver` | `hooks` |
| `shelf` | `tools.dart.dev` | codegen, tests | `async`, `collection`, `http_parser`, `path`, `stack_trace`, `stream_channel` | `build_daemon`, `build_runner`, `shelf_packages_handler`, `shelf_static`, `shelf_web_socket`, `test` |
| `shelf_packages_handler` | `tools.dart.dev` | tests | `path`, `shelf`, `shelf_static` | `test` |
| `shelf_static` | `tools.dart.dev` | tests | `convert`, `http_parser`, `mime`, `path`, `shelf` | `shelf_packages_handler`, `test` |
| `shelf_web_socket` | `tools.dart.dev` | codegen, tests | `shelf`, `stream_channel`, `web_socket_channel` | `build_daemon`, `build_runner`, `test` |
| `sky_engine` | Flutter SDK | app, tests | — | `flutter` |
| `source_gen` | `tools.dart.dev` | codegen | `analyzer`, `async`, `build`, `dart_style`, `glob`, `path`, `pub_semver`, `source_span`, `yaml` | `spring_core_dart_generator` |
| `source_map_stack_trace` | `tools.dart.dev` | tests | `path`, `source_maps`, `stack_trace` | `test_core` |
| `source_maps` | `tools.dart.dev` | tests | `source_span` | `coverage`, `source_map_stack_trace`, `test_core` |
| `source_span` | `tools.dart.dev` | app, codegen, tests, language server, melos | `collection`, `path`, `term_glyph` | `analyzer`, `boolean_selector`, `checked_yaml`, `csslib`, `dart_style`, `html`, `http_parser`, `source_gen`, `source_maps`, `string_scanner`, `test`, `test_api`, `test_core`, `yaml`, `yaml_edit` |
| `sqlite3` | ⚠️ `simonbinder.eu` — [exception](#2-exceptions): the data starter's tests, the load bench | tests (data starter), the load bench | `code_assets`, `collection`, `crypto`, `ffi`, `hooks`, `meta`, `native_toolchain_c`, `path`, `typed_data`, `web` | `load_bench`, `spring_boot_starter_data` (dev), `spring_core_dart_workspace` (dev) |
| `stack_trace` | `tools.dart.dev` | codegen, tests, melos | `path` | `coverage`, `flutter_test`, `matcher`, `pool`, `postgres`, `shelf`, `source_map_stack_trace`, `test`, `test_api`, `test_core` |
| `stream_channel` | `tools.dart.dev` | codegen, tests | `async` | `flutter_test`, `postgres`, `shelf`, `shelf_web_socket`, `test`, `test_api`, `test_core`, `web_socket_channel` |
| `stream_transform` | `tools.dart.dev` | codegen, tests | — | `build_daemon`, `build_runner`, `build_test` |
| `string_scanner` | `tools.dart.dev` | app, codegen, tests, language server, melos | `source_span` | `boolean_selector`, `glob`, `http_parser`, `io`, `melos`, `test_api`, `yaml` |
| `term_glyph` | `tools.dart.dev` | app, codegen, tests, language server, melos | — | `matcher`, `source_span`, `test_api` |
| `test` | `dart.dev` | tests | `analyzer`, `async`, `boolean_selector`, `collection`, `coverage`, `http_multi_server`, `io`, `matcher`, `node_preamble`, `package_config`, `path`, `pool`, `shelf`, `shelf_packages_handler`, `shelf_static`, `shelf_web_socket`, `source_span`, `stack_trace`, `stream_channel`, `test_api`, `test_core`, `typed_data`, `web_socket_channel`, `webkit_inspection_protocol`, `yaml` | `build_test`, `dart_spring_language_server` (dev), `spring_boot_actuator` (dev), `spring_boot_dart` (dev), `spring_boot_starter_actuator` (dev), `spring_boot_starter_cache` (dev), `spring_boot_starter_logging` (dev), `spring_boot_starter_oauth2_client` (dev), `spring_boot_starter_scheduling` (dev), `spring_boot_starter_security` (dev), `spring_boot_starter_test` (dev), `spring_boot_starter_web` (dev), `spring_boot_starter_websocket` (dev), `spring_boot_starter_supabase` (dev), `spring_core_dart` (dev), `spring_security_core` (dev), `neon_books_server` (dev), `spring_core_dart_generator` (dev), `spring_core_dart_workspace` (dev), `spring_web_dart` (dev) |
| `test_api` | `tools.dart.dev` | codegen, tests | `async`, `boolean_selector`, `collection`, `meta`, `source_span`, `stack_trace`, `stream_channel`, `string_scanner`, `term_glyph` | `flutter_test`, `matcher`, `spring_boot_starter_test`, `test`, `test_core` |
| `test_core` | `tools.dart.dev` | tests | `analyzer`, `args`, `async`, `boolean_selector`, `collection`, `coverage`, `frontend_server_client`, `glob`, `io`, `meta`, `package_config`, `path`, `pool`, `source_map_stack_trace`, `source_maps`, `source_span`, `stack_trace`, `stream_channel`, `test_api`, `vm_service`, `yaml` | `build_test`, `test` |
| `typed_data` | `dart.dev` | app (security), codegen, tests, language server, melos | `collection` | `convert`, `crypto`, `http_parser`, `sqlite3`, `test` |
| `vector_math` | `flutter.dev` | app, tests | — | `flutter`, `flutter_test`, `material_ui` |
| `very_good_analysis` | ⚠️ `verygood.ventures` — [exception](#2-exceptions) | lints | — | `spring_core_dart_workspace` (dev) |
| `vm_service` | `tools.dart.dev` | tests | — | `coverage`, `leak_tracker`, `test_core` |
| `watcher` | `tools.dart.dev` | codegen, tests, language server | `async`, `path` | `analyzer`, `build_daemon`, `build_runner`, `build_test` |
| `web` | `dart.dev` | codegen, tests, melos | — | `http`, `sqlite3`, `web_socket`, `web_socket_channel` |
| `web_socket` | `dart.dev` | codegen, tests | `web` | `web_socket_channel` |
| `web_socket_channel` | `tools.dart.dev` | codegen, tests | `async`, `crypto`, `stream_channel`, `web`, `web_socket` | `build_daemon`, `build_runner`, `shelf_web_socket`, `test` |
| `webkit_inspection_protocol` | `google.dev` | tests | `logging` | `test` |
| `xdg_directories` | `flutter.dev` | app (Flutter, Linux) | `meta`, `path` | `path_provider_linux` |
| `xml` | ⚠️ `lukas-renggli.ch` — only through `melos` | melos only | `args`, `collection`, `meta`, `petitparser` | `melos` |
| `yaml` | `tools.dart.dev` | app, codegen, tests, language server, melos | `collection`, `source_span`, `string_scanner` | `analyzer`, `build_daemon`, `build_runner`, `checked_yaml`, `cli_config`, `cli_launcher`, `coverage`, `dart_spring_language_server`, `dart_style`, `hooks`, `melos`, `pubspec_parse`, `source_gen`, `spring_core_dart`, `spring_core_dart_generator`, `spring_core_dart_workspace` (dev), `test`, `test_core`, `yaml_edit` |
| `yaml_edit` | `tools.dart.dev` | melos only | `collection`, `meta`, `source_span`, `yaml` | `melos` |

## 10. Outside pub.dev

The rule is about Dart and Flutter packages. Two other parts of the
repository use other ecosystems:

- **Zed extension** (`extensions/zed/dart_spring`, Rust). Its only crate
  is `zed_extension_api`, Zed's official extension API, which every Zed
  extension needs. It talks to the Dart language server above.
- **CI** (`.github/workflows`). Uses `actions/*` (GitHub),
  `dart-lang/setup-dart` (Dart team) and Node.js, which runs the SpEL and
  JSON tests compiled to JavaScript. The coverage gate of the nightly
  `Coverage` workflow is the repository's own `tool/coverage.dart
  --min-coverage` (it reads `coverage/lcov.info` and fails below the
  minimum) over the `coverage` package of a pinned version; the Release
  workflow releases only a commit that passed it. The `vulnerabilities`
  job adds Google's `osv-scanner` (Go, built from source in the job), the
  `differential` job a JDK and Maven (Spring Boot). The nightly `Load`
  workflow downloads [oha](https://github.com/hatoo/oha) (Rust, a release
  binary of a fixed version checked by its SHA-256), the load generator of
  `tool/load.dart` ([Load testing](load-testing.md)). The workflows that
  hold more than a read-only token pin their actions by commit SHA, the
  version in a comment: `publish.yml` (pub.dev's OIDC token),
  `release.yml` (it pushes the release commit and tag) and
  `language-server.yml` (it uploads to the release). Dependabot updates
  the pub dependencies and the actions weekly, the pinned ones included.

## 11. Adding a dependency

1. **Look for it in the SDK first.** `dart:io`, `dart:convert`,
   `dart:async` and `dart:collection` cover most needs. A runtime package
   of the family may not add even a Dart team package
   ([section 1](#1-the-rule)).
2. **Check the publisher** on pub.dev. It must be `dart.dev`,
   `tools.dart.dev`, `labs.dart.dev`, `flutter.dev` or `google.dev`.
   Run `dart pub deps` after adding it and check the publishers of
   everything new it pulls in.
3. **Run the check:** `dart run tool/check_dependencies.dart` (and
   `--flutter` for the Flutter packages). It fails on anything outside
   the rule and shows the path to it.
4. **It must compile to WebAssembly** when it reaches a package an app
   can run in a browser ([section 1](#1-the-rule)): run
   `dart run tool/check_wasm.dart` (and `--flutter`).
5. **Anything else is forbidden.** In the rare case it cannot be avoided
   (a database driver for a future data starter, for example), add an entry
   to `allowedPackages` in `tool/check_dependencies.dart`. Give it a
   reason and `onlyIn` (the packages allowed to pull it), and add it to
   [section 2](#2-exceptions).
6. **Update this page:** the tables of sections 3 and 9, and section 2
   for a new exception. `tool/test/docs_dependency_graph_test.dart` fails
   when a package of the pub workspace has no row in section 9, a
   package of the repository is missing from section 3, or an exception
   of `tool/check_dependencies.dart` is missing from section 2.
