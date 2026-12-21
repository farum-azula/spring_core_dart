# The ABI of spring_ffi_core, version 1

What a WebAssembly module exports and imports so that `spring_ffi_core`
calls its functions. Rust modules get all of it from
`#[spring_ffi::module]` (`framework/rust/`); a module in another language
writes it by hand from this page.

A function is called by its name with a message, and answers with a
message. A symbol carries no types, so the ABI is these few exports and
the layout of the messages; everything else travels in them.

## Exports

All numbers are `i32` (`wasm32`): addresses and lengths in the module's
memory, handles of streams.

| Export | Signature | What it does |
| --- | --- | --- |
| `memory` | memory | The module's memory, where calls and replies are written. |
| `spring_abi_version` | `() -> i32` | The version of the ABI: `1`. The host refuses another one when it loads the module. |
| `spring_alloc` | `(length) -> address` | Room for `length` bytes, which the host writes a call into. |
| `spring_free` | `(address, length)` | Gives back what `spring_alloc` gave, or a reply the host has read. |
| `spring_call` | `(address, length) -> address` | Runs the call written at `address` and returns the address of its reply. |
| `spring_next` | `(handle) -> address` | Computes the next element of the stream `handle` and returns the address of its reply. |
| `spring_close` | `(handle)` | Drops the stream `handle`: its other elements are never computed. |

A module built as a WASI reactor that exports `_initialize` has it called
once, right after it is instantiated, before any other export.

## Imports

- `spring_ffi.panic(address, length)`, optional: the text of a panic, in
  UTF-8, which the host attaches to the trap that follows.
- `wasi_snapshot_preview1.*`, optional: the host's own shim (below).

Any other import fails the module's load, naming it.

## Ownership

1. The host asks `spring_alloc` for the call's length, writes the call
   there and calls `spring_call`.
2. The module reads the call and does not keep the address. It writes its
   reply into memory of its own and returns the reply's address.
3. The host reads the reply's length from its first four bytes, copies the
   reply, then frees both: `spring_free(reply, replyLength)` and
   `spring_free(call, callLength)`.

`spring_next` replies the same way. The host never frees what it did not
read, and frees everything once.

## A call

Lengths are `u32`, little-endian. Text is UTF-8.

| Field | Type | |
| --- | --- | --- |
| name length | `u32` | |
| name | bytes | The function's name. Any text: `grayscale`, `count-to`, `blur-v2`. |
| JSON length | `u32` | `0` when the call has no JSON arguments. |
| JSON | bytes | A JSON object: the arguments by parameter name. |
| part count | `u32` | |
| each part: name length | `u32` | |
| each part: name | bytes | The parameter's name. |
| each part: data length | `u32` | |
| each part: data | bytes | The bytes, as they are (no base64). |

## A reply

| Field | Type | |
| --- | --- | --- |
| length | `u32` | The whole reply's length, these four bytes included: what the host reads and frees. |
| status | `u8` | Below. |
| handle | `u32` | The stream's handle for `stream`, `0` otherwise. |
| JSON length | `u32` | |
| JSON | bytes | The result as JSON, or the error: `{"message": "…"}`. Empty for a result of nothing or of bytes. |
| part count | `u32` | |
| each part | as in a call | A result of bytes is the part `result`. |

| Status | Name | After `spring_call` | After `spring_next` |
| --- | --- | --- | --- |
| `0` | ok | The result. | — |
| `1` | error | The call failed: `{"message": "…"}`. | The stream failed and is closed. |
| `2` | stream | A stream was opened under `handle`; nothing is computed yet. | — |
| `3` | item | — | One element, as a result. |
| `4` | end | — | No more elements; the stream is closed. |
| `5` | unknown | The module has no function of that name. | — |

## Streams

A stream pulls. `spring_call` only opens it; each `spring_next` computes
one element, so a module computes nothing the host does not ask for, and a
cancelled subscription (`spring_close`) leaves the rest uncomputed. The
module keeps its open streams in a table by handle; `end`, `error` and
`spring_close` take a stream out of it, and `spring_next` on a handle the
table does not have is an `error`.

## Traps

A trap ends the call: a panic (`unreachable`), memory the module cannot
grow, a stack overflow, `proc_exit`. The host does not use the instance
again: open streams end with the trap, and the next call gets a fresh
instance of the same compiled module, so the module's state in memory
starts over.

## Memory

The host gives each module a limit (`spring.ffi.modules.<name>.memory`).
When it loads the module it writes the limit into the module's memory as
its maximum (or keeps the module's own maximum when that is lower), so
the engine refuses to grow the memory past it: the module's allocator
fails, and with Rust's that is a trap. A module whose initial memory is
already above the limit is refused at load. Shared and 64-bit memories are
refused too.

## WASI

A module built for `wasm32-wasip1` (Rust's `std`, C and C++ through
wasi-libc) imports `wasi_snapshot_preview1`. The host's shim is the same on
every engine:

| Allowed | Denied |
| --- | --- |
| `random_get` (the platform's secure random), `clock_time_get` and `clock_res_get` (real time and monotonic), `fd_write` to 1 and 2 (lines to the log: stdout at `info`, stderr at `warn`), `args_*` and `environ_*` (empty), `fd_prestat_get` (no directories), `fd_fdstat_get` on 0 to 2, `fd_read` on 0 (nothing to read), `sched_yield` | Files, directories, sockets and polling (`ENOTCAPABLE`, 76), `proc_exit` (a trap) |

The environment of the host is never visible to a module.
