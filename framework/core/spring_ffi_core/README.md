# spring_ffi_core

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

**Documentation:** [farum-azula.org/components/spring-ffi-core](https://farum-azula.org/components/spring-ffi-core)

Compiled modules as Spring beans. A WebAssembly module (Rust's
`#[spring_ffi::module]`, from [`framework/rust/`](../../rust/README.md))
is configured by name, loaded when the application starts, and its
functions are called by name: through an `@FfiExchange` interface, or
through `FfiTemplate`. Arguments go as JSON (the `ObjectMapper`), binary
data as parts without copying it into JSON, results come back as values,
bytes or streams.

The package is language-agnostic: any module that follows
[the ABI](docs/abi.md) works, whatever it was written in.

Spring (Java): none; `FfiTemplate` takes the place of `RestTemplate`,
`@FfiExchange` that of `@HttpExchange`.

## Install

Not on pub.dev; take it from the repository:

```yaml
dependencies:
  spring_ffi_core:
    git:
      url: https://github.com/farum-azula/spring_core_dart.git
      path: framework/core/spring_ffi_core
```

## A module

```rust
#[spring_ffi::module]
mod greeter {
    pub fn add(a: i64, b: i64) -> i64 {
        a + b
    }
}
```

```bash
cargo build --release --target wasm32-wasip1
```

```yaml
spring:
  ffi:
    modules:
      greeter:
        location: resources:modules/greeter.wasm
```

## Declarative: `@FfiExchange`

```dart
@FfiExchange('greeter')
abstract interface class Greeter {
  Future<int> add(int a, int b);
}
```

The generator writes the bean; inject `Greeter` and call it. A method
calls the function of its name (`snake_case`), or the one its
`@FfiExchange('name')` gives. `Uint8List` parameters and results are
binary parts; `Stream<T>` results are streams the module yields one
element at a time. The build checks every interface and reports all its
mistakes at once.

## Imperative: `FfiTemplate`

```dart
@Service()
class Sums {
  Sums(this._ffi);

  final FfiTemplate _ffi;

  Future<int> add(int a, int b) =>
      _ffi.call<int>('greeter', 'add', arguments: {'a': a, 'b': b});
}
```

`FfiTemplate.stream<T>` calls a streaming function; each module is also
a bean of its own, `@Qualifier('greeter') FfiModule greeter`.

## Where modules come from

- `resources:`, `asset:`, `package:`: in the build, trusted.
- `https:`, `github:owner/repo/path@ref` or any prefix a
  `ProtocolResolver` bean serves (`supabase-storage:modules/greeter.wasm`
  with the Supabase starter): a `sha256` is required, or the start fails,
  naming the digest of what was read, unless `allow-unverified: true`
  says otherwise.

A module's `location` and `sha256` are a resource location, read through
spring_boot_dart's `ResourceLocations` bean like every file of the
configuration: with the RestClient starter, an address is read with the
headers of the HTTP service group whose base URL it starts with
([Resource locations](https://farum-azula.org/docs/resource-locations)).
In a Flutter app what is downloaded is kept until its age is past; a file
that is no usable module is asked for again at the next load. A module you
keep rebuilding at one address wants a cache rule with `enabled: false` for
its host (`spring.flutter.resources.cache.locations`), or its `sha256`.

Modules load at start (`lazy: true` for the first call), all of them at
once; every failure is named in one exception. A module's memory is
capped (`memory`, 64 MB by default; `spring.ffi.total-memory` for all of
them). A module imports nothing but WASI preview 1, which gets random
numbers, clocks and the log, and no files, environment or network.

## Failures

`FfiCallException` is the function's `Err`; `FfiTrapException` a panic or
a trap: the instance is thrown away and the next call gets a fresh one.
A panic's text is in the exception. For another trap the engine's own
message (`RuntimeError: unreachable`) comes after the call, as a warning
of `spring_ffi_core.engine.host`, since JavaScript hands it over only
then.

## Platforms

The JavaScript platforms' WebAssembly engine, compiled by dart2js or
dart2wasm: tested on Node.js, in Supabase's Edge Runtime (a module of
Storage, by both targets) and in Cloudflare's workerd. On the Dart VM and
Flutter's native platforms there is no engine yet; a module fails to load
there.

| Platform | Modules |
|---|---|
| Supabase Edge Functions, Deno, Node.js (AWS Lambda, Vercel) | from any location |
| Cloudflare Workers | in the build only: a Worker compiles no WebAssembly at run time. [The edge starter's](../../starters/spring_boot_starter_edge/README.md#cloudflare-workers) build makes every `lib/resources/**/*.wasm` a module of the Worker. The module declares its own memory maximum of at most its `memory` limit (Rust: `RUSTFLAGS="-C link-arg=--max-memory=<bytes>"`), so that the bytes it runs are those of the build |

An `https:` location is read by `fetch` on these platforms (unless the
RestClient starter reads it); in a browser the server must allow it
(CORS).

`spring.ffi.enabled: false` leaves the package's code out of the build.
