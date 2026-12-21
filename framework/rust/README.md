# Rust for spring_ffi_core

The Rust side of [`spring_ffi_core`](../core/spring_ffi_core/README.md):
a crate that turns a Rust module into a WebAssembly module a Spring for
Dart application calls as a bean. Not on crates.io: a git dependency.

| Crate | What |
|---|---|
| `spring_ffi` | `#[spring_ffi::module]`, `Bytes`, and the exports and messages of [the ABI](../core/spring_ffi_core/docs/abi.md) |
| `spring_ffi_macros` | The procedural macro behind `#[spring_ffi::module]` |
| `spring_ffi_test_module` | The module `spring_ffi_core`'s tests and example call: every kind of argument, result, error, stream and trap |

## A module

```toml
[lib]
crate-type = ["cdylib"]

[dependencies]
serde = { version = "1", features = ["derive"] }
spring_ffi = { git = "https://github.com/farum-azula/spring_core_dart.git" }
```

```rust
use serde::{Deserialize, Serialize};
use spring_ffi::Bytes;

#[derive(Deserialize)]
pub struct Person {
    name: String,
}

#[derive(Serialize)]
pub struct Greeting {
    text: String,
}

#[spring_ffi::module]
mod greeter {
    use super::*;

    pub fn greet(person: Person) -> Greeting {
        Greeting { text: format!("Hello, {}!", person.name) }
    }

    pub fn reverse(mut data: Bytes) -> Bytes {
        data.reverse();
        data
    }

    pub fn divide(a: i64, b: i64) -> Result<i64, String> {
        a.checked_div(b).ok_or_else(|| "division by zero".to_string())
    }

    #[function("count-to")]
    pub fn count(limit: u32) -> impl Iterator<Item = u32> {
        1..=limit
    }
}
```

```bash
rustup target add wasm32-wasip1
cargo build --release --target wasm32-wasip1
```

Each `pub fn` is a function called by its name, or by its
`#[function("…")]`. `Bytes` parameters and results are binary parts,
anything else is JSON through serde. An `Err` is the call's error
(`FfiCallException` in Dart), an `impl Iterator` a stream the host pulls
one element at a time, a panic a trap (`FfiTrapException`) after which
the host starts a fresh instance.

## In this repository

```bash
cargo test
dart run tool/rust_test_module.dart
```

`tool/rust_test_module.dart` (from the repository's root) builds the test
module and copies it to `spring_ffi_core`'s example
(`example/lib/resources/modules/greeter.wasm`), with the machine's paths
mapped out of the binary; `--check` fails when the committed module is
not what the sources build. CI runs both.
