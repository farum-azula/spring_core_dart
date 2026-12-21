// The host's own engine: the platform's WebAssembly on JavaScript, none
// on the Dart VM.
export 'package:spring_ffi_core/src/engine/no_wasm_engine.dart'
    if (dart.library.js_interop) 'package:spring_ffi_core/src/engine/js_wasm_engine.dart'
    show hostWasmEngine;
