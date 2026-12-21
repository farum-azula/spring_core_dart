// A platform that compiles no WebAssembly at run time (Cloudflare Workers)
// gives the modules its build compiled, by their sha256; here node plays
// it, its WebAssembly.compile refusing as workerd's does:
//
//   dart test -p node -c dart2js,dart2wasm test/built_modules_test.dart
@TestOn('node')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show prepareTestPlatform;
import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:spring_ffi_core/src/abi/wasm_binary.dart';
import 'package:spring_ffi_core/src/engine/js_wasm_engine.dart'
    show JsWasmEngine;
import 'package:test/test.dart';

import 'fixtures.dart';

@JS('WebAssembly')
external JSObject get _webAssembly;

@JS('WebAssembly.compile')
external JSPromise<JSObject> _compile(JSUint8Array bytes);

@JS('Promise.reject')
external JSPromise<JSAny?> _reject(JSAny error);

@JS('Symbol.for')
external JSSymbol _symbolFor(String key);

@JS('Map')
extension type _Map._(JSObject _) implements JSObject {
  external factory _Map();
  external void set(String key, JSObject value);
}

@JS('Error')
extension type _Error._(JSObject _) implements JSObject {
  external factory _Error(String message);
}

void main() {
  final key = _symbolFor(JsWasmEngine.builtModulesKey);
  // The test module with a memory maximum of its own, 16 MB: what a module
  // built for Workers declares.
  final limited = WasmBinary.withMemoryMaximum(testModuleBytes(), 256);
  JSAny? compileOfTheHost;

  setUpAll(() async {
    prepareTestPlatform();
    final module = await _compile(limited.toJS).toDart;
    globalContext.setProperty(
      key,
      _Map()..set(Sha256.hex(Sha256.digest(limited)), module),
    );
    compileOfTheHost = _webAssembly['compile'];
    _webAssembly['compile'] = ((JSAny? bytes) => _reject(
      _Error(
        'WebAssembly.compile(): Wasm code generation disallowed by embedder',
      ),
    )).toJS;
  });

  tearDownAll(() {
    _webAssembly['compile'] = compileOfTheHost;
    globalContext.delete(key);
  });

  test('a module with its own maximum within its limit runs the module the '
      'build compiled', () async {
    final module = testModule(
      bytes: limited,
      memory: DataSize.ofMegabytes(16),
      engine: hostWasmEngine(),
    );
    addTearDown(module.close);
    final sum = await module.call<int>('add', arguments: {'a': 40, 'b': 2});
    expect(sum, 42);
  });

  test('a module whose maximum is written at the start is no module of the '
      'build, and the load says what the platform needs', () async {
    final module = testModule(
      memory: DataSize.ofMegabytes(32),
      engine: hostWasmEngine(),
    );
    addTearDown(module.close);
    await expectLater(
      module.load(),
      throwsA(
        isA<FfiModuleLoadException>().having(
          (error) => error.message,
          'message',
          allOf(
            contains('compiles no WebAssembly at run time'),
            contains('--max-memory'),
          ),
        ),
      ),
    );
  });

  test("a lower limit than the module's own maximum is written into it, so "
      'it is no module of the build either', () async {
    final module = testModule(
      bytes: limited,
      memory: DataSize.ofMegabytes(8),
      engine: hostWasmEngine(),
    );
    addTearDown(module.close);
    await expectLater(module.load(), throwsA(isA<FfiModuleLoadException>()));
  });
}
