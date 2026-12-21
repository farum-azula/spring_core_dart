import 'dart:typed_data';

/// What runs WebAssembly: compiles a module's bytes and makes instances
/// of it. A bean of this type replaces the default engine
/// (`hostWasmEngine()`: the host's own on JavaScript platforms).
///
/// Spring has no counterpart: the JVM runs no WebAssembly by itself.
abstract interface class WasmEngine {
  /// The engine's name, for messages and the log (`host`).
  String get name;

  /// Compiles [bytes] into a module that instances are made of. Throws a
  /// [WasmCompileException] when the bytes are no module the engine runs,
  /// or the platform compiles none at run time.
  Future<WasmCompiledModule> compile(Uint8List bytes);
}

/// A compiled module: what it imports and exports, and its instances.
abstract interface class WasmCompiledModule {
  /// What the module imports, in its order.
  List<WasmExtern> get imports;

  /// What the module exports.
  List<WasmExtern> get exports;

  /// A new instance, whose imports are [functions] (module, then name).
  /// The module's own start code runs; a trap there throws a [WasmTrap].
  Future<WasmInstance> instantiate(
    Map<String, Map<String, WasmHostFunction>> functions,
  );
}

/// An import or an export of a module.
final class WasmExtern {
  /// The extern [name] of [kind], imported from [module] (`''` for an
  /// export).
  const WasmExtern(this.module, this.name, this.kind);

  /// The module an import comes from; `''` for an export.
  final String module;

  /// The name.
  final String name;

  /// What it is.
  final WasmExternKind kind;

  @override
  String toString() => module.isEmpty ? name : '$module.$name';
}

/// The kinds of imports and exports.
enum WasmExternKind {
  /// A function.
  function,

  /// A table.
  table,

  /// A memory.
  memory,

  /// A global.
  global,

  /// An exception tag.
  tag,
}

/// A function of the host that a module imports.
///
/// [body] gets the memory of the instance calling it and the arguments: an
/// `i32` as an `int`, a 64-bit value as `null` (the host functions of
/// this package read none). It returns the `i32` result, or `null` for
/// none. Throwing ends the call with a trap.
final class WasmHostFunction {
  /// A function of [arity] parameters running [body].
  const WasmHostFunction(this.arity, this.body);

  /// How many parameters the module passes.
  final int arity;

  /// What the function does.
  final int? Function(WasmMemory memory, List<int?> arguments) body;
}

/// The memory of an instance, in bytes.
abstract interface class WasmMemory {
  /// Its size now.
  int get length;

  /// A copy of [length] bytes at [address].
  Uint8List read(int address, int length);

  /// Writes [bytes] at [address].
  void write(int address, Uint8List bytes);
}

/// An instance of a compiled module.
abstract interface class WasmInstance implements WasmMemory {
  /// Whether the instance exports the function [name].
  bool exportsFunction(String name);

  /// Calls the exported function [name] with `i32` [arguments]: its `i32`
  /// result, or `null` for none. A trap throws a [WasmTrap]; the instance
  /// is not to be called again then.
  int? call(String name, [List<int> arguments = const []]);
}

/// A trap of a module: a panic, memory it could not grow, a stack
/// overflow, an exit.
final class WasmTrap implements Exception {
  /// The trap, with the engine's [message].
  const WasmTrap(this.message);

  /// What the engine said (`RuntimeError: unreachable`).
  final String message;

  @override
  String toString() => message;
}

/// An engine refused a module's bytes, or compiles none on this platform.
final class WasmCompileException implements Exception {
  /// The refusal, with the engine's [message].
  const WasmCompileException(this.message);

  /// What the engine said.
  final String message;

  @override
  String toString() => message;
}
