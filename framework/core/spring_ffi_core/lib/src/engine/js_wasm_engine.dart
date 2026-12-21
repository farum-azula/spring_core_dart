import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/src/engine/wasm_engine.dart';

/// The host's own engine on a JavaScript platform: its `WebAssembly`.
WasmEngine hostWasmEngine() => const JsWasmEngine();

/// The `WebAssembly` of the JavaScript platform the application runs on
/// (V8 on Supabase Edge Functions, Deno, node and Chrome): modules compile
/// with `WebAssembly.compile`, and their instances run on the same thread
/// as the application.
final class JsWasmEngine implements WasmEngine {
  /// The engine; it has no settings.
  const JsWasmEngine();

  @override
  String get name => 'host';

  /// The module of [bytes]: the one the build compiled when there is one
  /// ([builtModulesKey]), otherwise compiled now with `WebAssembly.compile`.
  @override
  Future<WasmCompiledModule> compile(Uint8List bytes) async {
    final built = _builtModule(bytes);
    if (built != null) {
      return _JsCompiledModule(built);
    }
    final JSObject module;
    try {
      module = await _compile(bytes.toJS).toDart;
    } on Object catch (error) {
      throw WasmCompileException(_compileFailure('$error'));
    }
    return _JsCompiledModule(module);
  }

  /// Where a platform that compiles no WebAssembly at run time (Cloudflare
  /// Workers) gives the modules its build compiled:
  /// `globalThis[Symbol.for("spring.wasm.modules")]`, a `Map` of each
  /// module's sha256 (lowercase hex) to its `WebAssembly.Module`.
  /// `spring_boot_starter_edge`'s build writes it for the `.wasm` files of
  /// `lib/resources/`.
  static const builtModulesKey = 'spring.wasm.modules';

  static JSObject? _builtModule(Uint8List bytes) {
    final modules = globalContext.getProperty<JSAny?>(
      _symbolFor(builtModulesKey),
    );
    if (modules == null || !modules.isA<JSObject>()) {
      return null;
    }
    final key = Sha256.hex(Sha256.digest(bytes));
    final module = (modules as _ModuleMap).get(key);
    if (module == null || !module.isA<JSObject>()) {
      return null;
    }
    return module as JSObject;
  }

  // Cloudflare Workers refuse to compile bytes at run time.
  static String _compileFailure(String message) =>
      message.contains('disallowed') || message.contains('not allowed')
      ? '$message. This platform compiles no WebAssembly at run time: a '
            'module comes with the build (a resources: location), declares '
            'its own memory maximum of at most its memory limit (Rust: '
            'RUSTFLAGS="-C link-arg=--max-memory=<bytes>"), and the edge '
            "starter's build makes it a module of the platform"
      : message;
}

@JS('Symbol.for')
external JSSymbol _symbolFor(String key);

extension type _ModuleMap._(JSObject _) implements JSObject {
  external JSAny? get(String key);
}

@JS('WebAssembly.compile')
external JSPromise<JSObject> _compile(JSUint8Array bytes);

@JS('WebAssembly.instantiate')
external JSPromise<JSObject> _instantiate(JSObject module, JSObject imports);

@JS('WebAssembly.Module.imports')
external JSArray<_Descriptor> _imports(JSObject module);

@JS('WebAssembly.Module.exports')
external JSArray<_Descriptor> _exports(JSObject module);

extension type _Descriptor._(JSObject _) implements JSObject {
  external String get module;
  external String get name;
  external String get kind;
}

final class _JsCompiledModule implements WasmCompiledModule {
  _JsCompiledModule(this._module)
    : imports = [
        for (final import in _imports(_module).toDart)
          WasmExtern(import.module, import.name, _kind(import.kind)),
      ],
      exports = [
        for (final export in _exports(_module).toDart)
          WasmExtern('', export.name, _kind(export.kind)),
      ];

  final JSObject _module;

  @override
  final List<WasmExtern> imports;

  @override
  final List<WasmExtern> exports;

  @override
  Future<WasmInstance> instantiate(
    Map<String, Map<String, WasmHostFunction>> functions,
  ) async {
    final memory = _LateMemory();
    final imports = JSObject();
    for (final MapEntry(key: module, value: names) in functions.entries) {
      final namespace = JSObject();
      for (final MapEntry(key: name, value: function) in names.entries) {
        namespace[name] = _wrap(function, memory);
      }
      imports[module] = namespace;
    }
    final JSObject instance;
    try {
      instance = await _instantiate(_module, imports).toDart;
    } on Object catch (error) {
      throw WasmTrap('$error');
    }
    final result = _JsInstance(instance['exports']! as JSObject);
    memory.instance = result;
    return result;
  }

  static WasmExternKind _kind(String kind) => switch (kind) {
    'function' => WasmExternKind.function,
    'table' => WasmExternKind.table,
    'memory' => WasmExternKind.memory,
    'global' => WasmExternKind.global,
    _ => WasmExternKind.tag,
  };

  static JSFunction _wrap(WasmHostFunction function, WasmMemory memory) {
    JSAny? run(List<JSAny?> arguments) => function.body(memory, [
      for (final value in arguments) _int(value),
    ])?.toJS;
    return switch (function.arity) {
      0 => (() => run(const [])).toJS,
      1 => ((JSAny? a) => run([a])).toJS,
      2 => ((JSAny? a, JSAny? b) => run([a, b])).toJS,
      3 => ((JSAny? a, JSAny? b, JSAny? c) => run([a, b, c])).toJS,
      4 => ((JSAny? a, JSAny? b, JSAny? c, JSAny? d) => run([a, b, c, d])).toJS,
      5 => ((JSAny? a, JSAny? b, JSAny? c, JSAny? d, JSAny? e) => run([
        a,
        b,
        c,
        d,
        e,
      ])).toJS,
      _ => ((JSAny? a, JSAny? b, JSAny? c, JSAny? d, JSAny? e, JSAny? f) => run(
        [a, b, c, d, e, f],
      )).toJS,
    };
  }

  // An i32 as its unsigned value (an address); a BigInt (i64) as null.
  static int? _int(JSAny? value) => value != null && value.isA<JSNumber>()
      ? (value as JSNumber).toDartInt.toUnsigned(32)
      : null;
}

// The memory the host functions see: the instance's, once it exists.
final class _LateMemory implements WasmMemory {
  WasmInstance? instance;

  WasmMemory get _memory =>
      instance ??
      (throw StateError(
        'a host function was called before the instance '
        'existed (in the module start code)',
      ));

  @override
  int get length => _memory.length;

  @override
  Uint8List read(int address, int length) => _memory.read(address, length);

  @override
  void write(int address, Uint8List bytes) => _memory.write(address, bytes);
}

final class _JsInstance implements WasmInstance {
  _JsInstance(this._exports);

  final JSObject _exports;

  JSArrayBuffer get _buffer {
    final memory = _exports['memory'];
    if (memory == null || !memory.isA<JSObject>()) {
      throw const WasmTrap('the module exports no memory');
    }
    return (memory as JSObject)['buffer']! as JSArrayBuffer;
  }

  @override
  int get length => (_buffer['byteLength']! as JSNumber).toDartInt;

  @override
  Uint8List read(int address, int length) => JSUint8Array(
    _buffer,
    address,
    length,
  ).callMethod<JSUint8Array>('slice'.toJS).toDart;

  @override
  void write(int address, Uint8List bytes) {
    JSUint8Array(
      _buffer,
      address,
      bytes.length,
    ).callMethod<JSAny?>('set'.toJS, bytes.toJS);
  }

  @override
  bool exportsFunction(String name) => _exports[name].isA<JSFunction>();

  @override
  int? call(String name, [List<int> arguments = const []]) {
    final function = _exports[name];
    if (function == null || !function.isA<JSFunction>()) {
      throw WasmTrap('the module exports no function $name');
    }
    final callable = function as JSFunction;
    JSAny? result;
    var returned = false;
    void run(JSFunction resolve, JSFunction reject) {
      result = _apply(callable, arguments);
      returned = true;
    }

    final outcome = _Promise(run.toJS);
    if (!returned) {
      outcome.catchError(
        ((JSAny? error) {
          _log.warning(() => 'A WebAssembly call of $name trapped: $error');
        }).toJS,
      );
      throw WasmTrap(
        'the module trapped in $name (an unreachable instruction, a memory '
        'access out of bounds, its stack overflowing or the host stopping '
        "it); the engine's message follows in the log",
      );
    }
    final value = result;
    return value != null && value.isA<JSNumber>()
        ? (value as JSNumber).toDartInt.toUnsigned(32)
        : null;
  }

  static JSAny? _apply(JSFunction callable, List<int> arguments) =>
      switch (arguments) {
        [] => callable.callAsFunction(),
        [final a] => callable.callAsFunction(null, a.toJS),
        [final a, final b] => callable.callAsFunction(null, a.toJS, b.toJS),
        [final a, final b, final c] => callable.callAsFunction(
          null,
          a.toJS,
          b.toJS,
          c.toJS,
        ),
        _ => throw ArgumentError.value(
          arguments,
          'arguments',
          'the ABI calls exports with up to three arguments',
        ),
      };

  static const _log = SpringLog('spring_ffi_core.engine.host');
}

// A trap of a module cannot be caught by WebAssembly code, and code
// compiled by dart2wasm is WebAssembly: the call runs inside the executor
// of a Promise, which JavaScript runs at once and whose exceptions it
// catches. The call stays synchronous, and needs no eval (which Workers
// refuse).
@JS('Promise')
extension type _Promise._(JSObject _) implements JSObject {
  external factory _Promise(JSFunction executor);

  @JS('catch')
  external JSObject catchError(JSFunction onRejected);
}
