import 'dart:js_interop';
import 'dart:typed_data';

@JS('process.getBuiltinModule')
external _FileSystem _builtinModule(String name);

extension type _FileSystem(JSObject _) implements JSObject {
  external JSUint8Array readFileSync(String path);
}

/// The test module's binary, read with node's `fs` from the example's
/// resources (node 22.3 and later).
Uint8List readTestModule() => Uint8List.fromList(
  _builtinModule(
    'fs',
  ).readFileSync('example/lib/resources/modules/greeter.wasm').toDart,
);
