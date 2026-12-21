# spring_boot_starter_rust (phase 1 built, not published)

**Status, 21 December 2026.** `spring_ffi`, `spring_ffi_macros` and the
test module are built in `framework/rust/` (README there), with Rust
1.99.0 pinned by `rust-toolchain.toml`. `cargo test` and
`tool/rust_test_module.dart --check` run in CI.

The Rust side of [spring_ffi_core](spring_ffi_core.md): what a module
written in Rust needs to speak its ABI. Nothing here is published. The
crates live in this repository, in a Cargo workspace
`framework/rust/`, and an application takes them as a git dependency:

```toml
[dependencies]
spring_ffi = { git = "https://github.com/farum-azula/spring_core_dart", rev = "…" }
```

For now there is no Dart package of this name. The name is kept for a
build command later.

## The crates

- `spring_ffi`, the runtime:
  - the ABI's exports, the envelope, `Bytes`, `Message` and `Reply`;
  - the table of open streams;
  - the panic hook that keeps a panic's text for the host.
- `spring_ffi_macros`: `#[spring_ffi::module]`. It is re-exported by
  `spring_ffi`, so a module lists one crate.

## `#[spring_ffi::module]`

```rust
#[spring_ffi::module]
mod effects {
    use super::*;

    pub fn grayscale(picture: Bytes) -> Result<Bytes, String> {
        let picture = decode(&picture)?;
        encode(&DynamicImage::ImageLuma8(picture.to_luma8()).to_rgba8())
    }

    #[function("blur-v2")]
    pub fn blur(picture: Bytes, blur: Blur) -> Result<Bytes, String> {
        let picture = decode(&picture)?;
        encode(&picture.blur(blur.sigma).to_rgba8())
    }

    pub fn pulse(
        picture: Bytes,
        pulse: Pulse,
    ) -> Result<impl Iterator<Item = Result<Bytes, String>>, String> {
        let source = decode(&picture)?.to_rgba8();
        Ok((0..pulse.frames).map(move |frame| render(&source, &pulse, frame)))
    }
}
```

What the macro does:

- Every `pub fn` of the module is a function of the module, under its own
  name. `#[function("…")]` gives any other name. Functions outside the
  module stay private.
- Parameters are bound to the Dart arguments by name: `Bytes` from a
  binary part, anything else from JSON through serde.
- Results:
  - `Result<Bytes, _>` goes back as a binary part;
  - `Result<T: Serialize, _>` goes back as JSON;
  - `Result<impl Iterator<Item = Result<T, _>>, _>` becomes a stream;
  - an `Err` is the call's error.
- It writes `spring_call` and adds `spring_alloc`, `spring_free`,
  `spring_next` and `spring_close`.

Not now (the owner, 21 December 2026): lifecycle hooks, properties,
events, a description of the module and a contract check at build time.
They come with Spring for Rust, which will start from its own core and be
plugged in here.

## Building

- `cargo build --release --target wasm32-wasip1`, with `opt-level = "z"`,
  `lto` and `panic = "abort"`: what the tests build and the docs show.
  `wasm32-unknown-unknown` (a module without WASI) is not tried yet.
- C or C++ dependencies: `wasm32-wasip1` through wasi-sdk (clang and its
  sysroot). They often need patches (no threads, emulated `getpid` and
  signals). The module then imports WASI, which `spring_ffi_core`'s shim
  serves.
- No threads in wasm: crates such as rayon are built without them.
- `simd128` works on V8 and wasmtime. Whether wasmi supports it is still
  to check.
- The sha256 for the configuration: `shasum -a 256 <module>.wasm`.

## Dependencies

`serde` and `serde_json` in the runtime, and `syn` and `quote` in the
macros. The Rust crates get a dependency policy of their own, with
`cargo deny` or `cargo audit` in CI, as `tool/check_dependencies.dart` and
`tool/check_vulnerabilities.dart` do for Dart.
