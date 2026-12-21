//! The Rust side of `spring_ffi_core`'s ABI: what a WebAssembly module
//! needs so that a Spring for Dart application calls its functions as a
//! bean.
//!
//! ```ignore
//! use spring_ffi::Bytes;
//!
//! #[spring_ffi::module]
//! mod effects {
//!     use super::*;
//!
//!     pub fn grayscale(picture: Bytes) -> Result<Bytes, String> {
//!         Ok(picture)
//!     }
//!
//!     #[function("blur-v2")]
//!     pub fn blur(picture: Bytes, sigma: f32) -> Result<Bytes, String> {
//!         Ok(picture)
//!     }
//! }
//! ```
//!
//! [`module`] writes the module's exports (`spring_call` and the others of
//! the ABI, see `framework/core/spring_ffi_core/docs/abi.md`): each `pub fn`
//! of the module is a function the host calls by its name, or by the name
//! of its `#[function("…")]`. A parameter of type [`Bytes`] is a binary
//! part of the call, any other one is read from the call's JSON with serde.
//! A result of [`Bytes`] goes back as a binary part, any other one as JSON;
//! an `Err` is the call's error, and an `impl Iterator` is a stream that
//! the host pulls one element at a time.
//!
//! A panic ends the call with a trap: the host gets the panic's text,
//! throws the instance away and makes a fresh one for the next call.

mod bytes;
mod envelope;

#[doc(hidden)]
pub mod __private;

pub use bytes::Bytes;
pub use spring_ffi_macros::module;

/// The version of the ABI this crate speaks, which the host checks when it
/// loads a module (`spring_abi_version`).
pub const ABI_VERSION: i32 = 1;
