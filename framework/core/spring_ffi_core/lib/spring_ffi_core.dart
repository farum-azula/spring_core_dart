/// Compiled modules as Spring beans: the functions of a WebAssembly
/// module (Rust's `#[spring_ffi::module]`, or any language that speaks
/// the ABI of `docs/abi.md`) called by name from a Spring for Dart
/// application.
///
/// A module is configured by name under `spring.ffi.modules` (where its
/// binary is, its sha256, its memory) and loaded when the application
/// starts. `FfiTemplate` calls its functions by module and function name;
/// an `@FfiExchange` interface does the same declaratively; each module is
/// also an `FfiModule` bean of its own (`@Qualifier('<name>')`), and
/// `FfiModules` holds them all.
///
/// ```dart
/// @FfiExchange('effects')
/// abstract interface class Effects {
///   Future<Uint8List> grayscale(Uint8List picture);
/// }
/// ```
///
/// ```yaml
/// spring:
///   ffi:
///     modules:
///       effects:
///         location: resources:wasm/effects.wasm
/// ```
///
/// Modules run on the host's WebAssembly on JavaScript platforms (Supabase
/// Edge Functions, Deno, node, browsers); engines for the Dart VM come
/// later.
library;

export 'src/config/ffi_properties.dart';
export 'src/engine/host_wasm_engine.dart';
export 'src/engine/wasm_engine.dart';
export 'src/ffi_exception.dart';
export 'src/ffi_exchange.dart';
export 'src/ffi_module.dart';
export 'src/ffi_module_registrar.dart';
export 'src/ffi_module_settings.dart';
export 'src/ffi_modules.dart';
export 'src/ffi_template.dart';
export 'src/wasi/wasi_preview1.dart' show WasiPreview1, wasiPreview1;
