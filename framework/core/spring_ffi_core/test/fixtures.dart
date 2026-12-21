import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_ffi_core/spring_ffi_core.dart';

import 'test_module_io.dart'
    if (dart.library.js_interop) 'test_module_node.dart';

/// The test module's binary: `framework/rust/spring_ffi_test_module` built
/// for wasm32-wasip1.
Uint8List testModuleBytes() => readTestModule();

/// The location the tests serve modules from.
const testLocation = 'test-modules:';

/// A loader serving [modules] (location to binary); any other
/// `test-modules:` location is a resource nothing reads.
ResourceLoader testLoader(Map<String, Uint8List> modules) =>
    DefaultResourceLoader(
      protocolResolvers: [
        FunctionProtocolResolver((location, _) {
          final bytes = modules[location];
          if (bytes != null) {
            return ByteArrayResource(bytes, description: location);
          }
          return location.startsWith(testLocation)
              ? DescriptiveResource('no test module $location')
              : null;
        }),
      ],
    );

/// The JSON mapper of the modules: snake_case, as Rust's serde writes.
ObjectMapper moduleMapper() => ObjectMapper()
    .rebuild()
    .propertyNamingStrategy(PropertyNamingStrategy.snakeCase)
    .build();

/// The test module named [name], read from `test-modules:test.wasm`
/// (or [bytes]), checked by its sha256 unless [sha256] is given.
FfiModule testModule({
  String name = 'test',
  Uint8List? bytes,
  String? sha256,
  bool verified = true,
  DataSize memory = FfiModuleSettings.defaultMemory,
  bool lazy = false,
  bool allowUnverified = false,
  String location = '${testLocation}test.wasm',
  bool served = true,
  WasmEngine? engine,
}) {
  final binary = bytes ?? testModuleBytes();
  return FfiModule(
    name,
    FfiModuleSettings(
      location: location,
      sha256: verified ? sha256 ?? Sha256.hex(Sha256.digest(binary)) : null,
      memory: memory,
      lazy: lazy,
      allowUnverified: allowUnverified,
    ),
    engine: engine ?? hostWasmEngine(),
    locations: ResourceLocations(testLoader({if (served) location: binary})),
    objectMapper: moduleMapper(),
  );
}

/// An engine that keeps the bytes it was given and compiles nothing: for
/// the checks a module passes before it is compiled.
final class RecordingEngine implements WasmEngine {
  /// The bytes of each compile, in order.
  final List<Uint8List> compiled = [];

  @override
  String get name => 'recording';

  @override
  Future<WasmCompiledModule> compile(Uint8List bytes) async {
    compiled.add(bytes);
    throw const WasmCompileException('recorded');
  }
}
