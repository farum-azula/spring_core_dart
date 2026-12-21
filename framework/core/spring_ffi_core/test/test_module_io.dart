import 'dart:io';
import 'dart:typed_data';

/// The test module's binary, read from the example's resources.
Uint8List readTestModule() =>
    File('example/lib/resources/modules/greeter.wasm').readAsBytesSync();
