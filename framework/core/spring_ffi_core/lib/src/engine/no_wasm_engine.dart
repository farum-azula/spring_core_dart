import 'dart:typed_data';

import 'package:spring_ffi_core/src/engine/wasm_engine.dart';

/// The host's own engine where there is none: the Dart VM, for now.
WasmEngine hostWasmEngine() => const NoWasmEngine();

/// The engine of a platform without WebAssembly of its own (the Dart VM):
/// it compiles nothing, and says what runs a module instead.
final class NoWasmEngine implements WasmEngine {
  /// The engine; it has no settings.
  const NoWasmEngine();

  @override
  String get name => 'none';

  @override
  Future<WasmCompiledModule> compile(Uint8List bytes) async =>
      throw const WasmCompileException(
        'the Dart VM has no WebAssembly engine yet: spring_ffi_core runs '
        'modules on JavaScript hosts (Supabase Edge Functions, Deno, node, '
        'browsers), compiled with dart2js or dart2wasm. Engines for the VM '
        '(wasmtime, wasmi) come later; meanwhile a WasmEngine bean of your '
        'own runs them',
      );
}
