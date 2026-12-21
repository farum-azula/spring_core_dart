# spring_ffi_core (phase 1 built, not published)

**Status, 21 December 2026.** Phase 1 is built: the package, the
generator's `@FfiExchange` part, the Supabase starter's
`supabase-storage:` resolver, the Rust crates and their test module, CI
(analysis, the VM tests, the node tests with dart2js and dart2wasm,
`cargo test`, and `tool/rust_test_module.dart --check`, which rebuilds the
committed test module byte for byte), the READMEs and the site's pages.
A probe in Supabase's Edge Runtime (`supabase start`, a function compiled
to JavaScript and one to WebAssembly) loaded the module from a private
bucket by `supabase-storage:` with its sha256 in 74 ms, called it with
JSON, bytes and a stream, got the function's error, and after a panic got
`FfiTrapException` and a fresh instance. That probe is now a test of the
Supabase stack (`tool/ffi_checks`, tag `supabase-stack`, in
`supabase.yml`). Cloudflare Workers run modules of the build: the edge
build makes them modules of the Worker and the engine takes them by
sha256 (`tool/ffi_checks`, tag `edge-cloudflare`, in `edge.yml`). Core's
`UrlResource` reads `https:` on the JavaScript platforms by `fetch` (or
the RestClient starter's `urlFetcher`), a module's location is read by
spring_boot_dart's `ResourceLocations` like every file of the
configuration, and the test starter repairs Node's `crypto` under
`package:test`. Phase 1 has
nothing left.

Functions of a compiled module called from a Spring application as beans
of its own. The core package does not depend on any language. It holds the
Dart side only: the ABI, loading, calls and the module as a bean.
WebAssembly comes first. Native libraries over `dart:ffi` come later, on
the same ABI. The Rust side is
[spring_boot_starter_rust](spring_boot_starter_rust.md).

The first real case is an application's Edge Function that renders
pictures and clips with a Rust module of about 3 MB: image crates and an
H.264 encoder in C++, built for `wasm32-wasip1`. Today the function loads
the module by hand through `dart:js_interop`, with a WASI shim of its own.
This package replaces that code.

This plan replaces the earlier Flutter-only one on rinf (in maintenance
mode since November 2026) and its `@RustService`.

## In Spring

Spring has no FFI layer: Java's FFM API (JEP 454) is left to the JDK. The
model is Spring Cloud Function. A function is called by name with a
message, its arguments and result go through converters, and the
transport is an adapter. On the Dart side the module follows the interface
clients (`@HttpExchange`): an interface whose calls the generator
implements.

## Decisions (the owner, 21 December 2026)

- WebAssembly first. Native libraries stay in the plan, on the same ABI,
  so they plug in later without changes.
- A module is bundled (`resources:`) or read from any location a
  `ProtocolResolver` serves (`https:`, the Supabase starter's
  `supabase-storage:`, an application's own prefix).
- A module is loaded at start only. A new version needs a restart. There
  is no hot swap on any platform.
- A module read from outside the build needs its `sha256` in the
  configuration. Without one, the start fails unless an explicit property
  allows it. On server and desktop, a downloaded module is cached on disk,
  on by default.
- Cloud functions first, then server and desktop. Mobile is not blocked.
- The module is a full bean on the Dart side: scopes, conditions,
  lifecycle and configuration are Dart's. The Rust side keeps only the ABI
  and `#[spring_ffi::module]`, with no lifecycle or properties. Those come
  with Spring for Rust, later.
- Engines: the host's own on JS platforms. On VM and desktop, wasmtime
  and wasmi, chosen by a property and tested on both from the start. Each
  is a build switch, and each is an exception to the dependency policy.

## The ABI

One ABI for every engine and for native libraries later. A symbol carries
no types, so the ABI is fixed once and everything else travels in
messages.

- **Exports:**
  - `spring_alloc(length) -> pointer`;
  - `spring_free(pointer, length)`;
  - `spring_call(pointer, length) -> pointer`;
  - `spring_next(handle) -> pointer`;
  - `spring_close(handle)`.
- **The envelope**, both ways, has a fixed byte layout (lengths as `u32`,
  little-endian), written down in the package's spec:
  - the function's name;
  - JSON arguments, by parameter name;
  - named binary parts, for bytes without base64.

  A reply carries a status (ok, error, stream, item, end, unknown
  function), JSON and parts.
- **Ownership:**
  - the host allocates the input with `spring_alloc` and frees it after
    the call;
  - the module allocates the reply, and the host frees it with
    `spring_free`.
- **Streams pull.** `spring_call` returns a handle, and each `spring_next`
  computes one element. An error ends the stream. `spring_close` (a
  cancelled subscription) drops the iterator, so the elements left are
  never computed. Pushing from the module's own threads needs a worker
  isolate or native code, so it comes later.
- **Errors:**
  - an error the module returns becomes `FfiCallException`, with its text;
  - a trap (a panic, out of memory, stack overflow, `abort`/`proc_exit`,
    fuel or time) becomes `FfiTrapException`, with the panic's text (a
    panic hook of the crate keeps it). The instance is thrown away and the
    next call gets a fresh one from the compiled module. Streams still open
    end with an error.
- **WASI preview1** is our own shim, in Dart, the same for every engine.
  Rust's std on `wasm32-wasip1` and C/C++ code built with wasi-libc import
  it. Random numbers and clocks are allowed, and stdout and stderr go to
  the log. Files, environment, network and `exit` are denied.

## The Dart side

Three levels, each a bean (the owner, 21 December 2026):

- **`FfiModule`** wraps one module: the compiled module, its instances,
  the engine and the limits, `call<T>` and `stream<T>` by function name.
  Every module in the configuration is a bean of its own, named by its
  key and injected with `@Qualifier('codec')`.
- **`FfiModules`** is the registry. It orchestrates the modules:
  - loads all of them at start, in parallel, and checks their sha256;
  - reports every module that failed in one start error;
  - keeps them apart: a trap in one leaves the instances and memory of
    the others alone;
  - on JS hosts, checks the modules' memory together against a property
    (Supabase gives a function 256 MB);
  - logs one line: `Loaded 2 WebAssembly modules (effects 1.2 MB, codec
    3.0 MB) in 85 ms`.
- **`FfiTemplate`** (as Spring names its imperative classes:
  `JdbcTemplate`, `KafkaTemplate`) is the imperative API: `call<T>` and
  `stream<T>` by module and function name, with the `ObjectMapper`
  conversion, exception translation, logging and observation around a
  call. The template is not generic, its methods are, as
  `RestTemplate.getForObject<T>`: every function returns a type of its
  own.
- **`@FfiExchange`** is declarative only. The generator writes the
  interface's client on `FfiTemplate`, as `@HttpExchange` is written on
  `RestClient`.

```dart
@FfiExchange('effects')
abstract interface class Effects {
  Future<Uint8List> grayscale(Uint8List picture);

  @FfiExchange('blur-v2')
  Future<Uint8List> blur(Uint8List picture, Blur blur);

  Stream<Uint8List> pulse(Uint8List picture, Pulse pulse);
}
```

```dart
@Service()
class Thumbnails(final FfiTemplate _ffi) {
  Future<Uint8List> gray(Uint8List picture) async {
    final gray = await _ffi.call<Uint8List>(
      'effects',
      'grayscale',
      parts: {'picture': picture},
    );
    return gray;
  }
}
```

```yaml
spring:
  ffi:
    defaults:
      memory: 64MB
    modules:
      effects:
        location: supabase-storage:effects/effects.wasm
        sha256: ${EFFECTS_SHA256}
      codec:
        location: resources:wasm/codec.wasm
        memory: 128MB
        lazy: true
```

- **Names.** A function's name is the method's name, `camelCase` to
  `snake_case`, which is the Rust function's own name. A name of one's
  own, any string, is `@FfiExchange('…')` on the method on the Dart side
  and `#[function("…")]` on the Rust side
  ([spring_boot_starter_rust](spring_boot_starter_rust.md)). Two methods
  of one interface under one name fail the build. `FfiTemplate` takes a
  name as it is.
- **Configuration.** `spring.ffi.defaults` holds what every module
  shares, and a module's own keys override it. A module in the build
  (`resources:`) needs no sha256. `lazy: true` loads a module at its first
  call instead of at start, so a cold start on the edge loads only what it
  uses. `@FfiExchange('…')` naming a module the configuration lacks fails
  the build.
- **Arguments.** `Uint8List` parameters go as binary parts by name. The
  others go as JSON through the `ObjectMapper`. A `Stream<T>` result is a
  stream.
- **Chains.** One module's result goes to another through a Dart service.
- **The bean.** The instance is created with the module's bean and dropped
  with it. Modules are stateless in the first version: what a function
  needs is passed in the call. Rust may cache lazily, and the cache is lost
  with a trap or a restart.

## Platforms

- **Supabase Edge Functions** come first. The host's V8 runs the module.
  Both bundled and remote modules work. The stack test compiles a module
  of a private bucket, by a function compiled to JavaScript and one to
  WebAssembly.
- **Deno Deploy, Netlify, AWS Lambda and Vercel:** bundled and remote.
  The edge starter's Vercel function is a Node.js function, which compiles
  at run time; Vercel's Edge runtime is not a target.
- **Cloudflare Workers** compile no bytes at run time, not even at start.
  Only modules of the build work there. The edge build copies every
  `lib/resources/**/*.wasm` and writes `modules.js`, which imports them as
  the Worker's modules (wrangler compiles them at deploy) and registers
  them in `globalThis[Symbol.for("spring.wasm.modules")]`, a `Map` from
  the sha256 of the bytes to the module; `JsWasmEngine.compile` looks
  there first. The engine writes the memory limit into the bytes, which
  would change their hash, so a module whose own maximum is at most its
  limit is run as it is; a Worker's module declares one (Rust:
  `-C link-arg=--max-memory=<bytes>`). A module from elsewhere fails at
  start, the message naming all of this. A check in the edge build (a
  location that is not `resources:` on Cloudflare) is open.
- **Limits on JS hosts.** The memory a module declares is checked against
  a property at load. CPU is limited only by the platform.
- **VM and desktop:**
  - wasmtime comes from its prebuilt C API, downloaded by a build hook and
    checked by sha256;
  - wasmi is built from source with cargo, since it ships no binaries;
  - both implement `wasm.h`, so there is one binding plus the engines'
    extensions: fuel, epoch timeouts and a memory limit per instance.

## Phases

1. **JS hosts, Supabase first:**
   - the ABI and its spec, and the WASI shim;
   - loading with sha256;
   - `FfiModule`, `FfiModules` and `FfiTemplate`, with defaults, lazy
     modules and one start error for every module that failed;
   - `@FfiExchange` with names of one's own and its build checks;
   - errors and traps, pull streams;
   - the memory check, per module and together.

   The test module is built from the crate by `tool/rust_test_module.dart`,
   with the machine's paths mapped out and the toolchain pinned
   (`framework/rust/rust-toolchain.toml`). Its `.wasm` is committed and CI
   checks it is what the sources build.
2. **VM and desktop:** wasmtime and wasmi, the disk cache, fuel, time and
   memory limits, a module on a worker isolate (streams that compute
   ahead).
3. **Later:**
   - native libraries over `dart:ffi`, on the same ABI, pinned by hash and
     never remote;
   - push streams and mobile;
   - recycling an instance after N calls or past a memory threshold (wasm
     memory only grows);
   - an event when an instance starts, for set-up after a trap;
   - a module calling another directly, through a host import.

## Packages

- `spring_ffi_core`, new, not published.
- `spring_core_dart_generator`: a part for `@FfiExchange`.
- `spring_boot_starter_supabase`: a `ProtocolResolver` bean for Storage
  (`supabase-storage:`).
- `spring_boot_starter_edge`: a Worker's modules of the build
  (`modules.js`).
- `spring_core_dart`: `UrlResource` by `fetch` on the JavaScript
  platforms, `UrlFetcher`, `ProtocolResolver` beans.
- `spring_boot_dart`: `ResourceLocation` and `ResourceLocations`.
- `spring_boot_starter_test`: `prepareTestPlatform()` for Node's `crypto`.
- `tool/ffi_checks`: the stack and workerd tests.
- `tool/check_dependencies.dart`: wasmtime and wasmi (phase 3).
- The Rust crates in `framework/rust/`
  ([spring_boot_starter_rust](spring_boot_starter_rust.md)).

## Open

- The annotation's name (`@FfiExchange` is the working one) and the
  property keys.
