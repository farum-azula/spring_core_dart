import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// The test module's binary, read from the example's resources wherever
/// the tests run from (the package or the workspace root).
Uint8List readTestModule() {
  final lib = Isolate.resolvePackageUriSync(
    Uri.parse('package:spring_ffi_core/'),
  )!;
  return File.fromUri(
    lib.resolve('../example/lib/resources/modules/greeter.wasm'),
  ).readAsBytesSync();
}
