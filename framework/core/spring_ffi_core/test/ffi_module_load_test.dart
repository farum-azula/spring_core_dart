// What a module passes before an engine compiles it: its location, its
// sha256, its memory. On every platform, with an engine that records the
// bytes it is given.
import 'dart:typed_data';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show prepareTestPlatform;
import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:spring_ffi_core/src/abi/wasm_binary.dart';
import 'package:test/test.dart';

import 'fixtures.dart';
import 'wasm_modules.dart';

Matcher _loadFailure(Object message) => throwsA(
  isA<FfiModuleLoadException>()
      .having((error) => error.module, 'module', 'test')
      .having((error) => error.message, 'message', message),
);

// An address whose first answer a cache keeps until it is told to forget it.
final class _Kept extends UrlResource {
  _Kept(super.url, this._server);

  final Uint8List Function() _server;
  Uint8List? _copy;

  @override
  Future<Uint8List> readAsBytes() async => _copy ??= _server();

  @override
  Future<void> evict() async => _copy = null;

  @override
  UrlResource asConfigured({
    bool allowInsecure = false,
    int? maxBytes,
    String? sha256,
  }) => this;
}

void main() {
  setUpAll(prepareTestPlatform);

  test('a module without a location names the property', () async {
    final module = testModule(location: '');
    await expectLater(
      module.load(),
      _loadFailure(contains('spring.ffi.modules.test.location')),
    );
  });

  test('a location nothing reads says a ProtocolResolver serves it', () async {
    final module = testModule(served: false);
    await expectLater(
      module.load(),
      _loadFailure(
        allOf(contains('nothing reads'), contains('ProtocolResolver')),
      ),
    );
  });

  test('a sha256 that differs fails the load and names both', () async {
    final module = testModule(sha256: 'ab' * 32);
    await expectLater(
      module.load(),
      _loadFailure(allOf(contains('has the SHA-256'), contains('ab' * 32))),
    );
  });

  test('a sha256 in capitals and with spaces around matches', () async {
    final bytes = testModuleBytes();
    final engine = RecordingEngine();
    final module = testModule(
      engine: engine,
      sha256: ' ${Sha256.hex(Sha256.digest(bytes)).toUpperCase()} ',
    );
    await expectLater(module.load(), _loadFailure(contains('recorded')));
    expect(engine.compiled, hasLength(1));
  });

  test('a module from outside the build without a sha256 fails the load and '
      'shows the sha256 to set', () async {
    final bytes = testModuleBytes();
    final module = testModule(verified: false);
    await expectLater(
      module.load(),
      _loadFailure(
        allOf(
          contains(Sha256.hex(Sha256.digest(bytes))),
          contains('spring.ffi.modules.test.allow-unverified'),
        ),
      ),
    );
  });

  test(
    'allow-unverified, or a location in the build, needs no sha256',
    () async {
      for (final module in [
        testModule(
          verified: false,
          allowUnverified: true,
          engine: RecordingEngine(),
        ),
        testModule(
          verified: false,
          location: 'resources:modules/test.wasm',
          engine: RecordingEngine(),
        ),
      ]) {
        await expectLater(module.load(), _loadFailure(contains('recorded')));
      }
    },
  );

  test('bytes that are no WebAssembly fail the load', () async {
    final module = testModule(bytes: Uint8List.fromList([1, 2, 3, 4, 5]));
    await expectLater(
      module.load(),
      _loadFailure(contains('no WebAssembly module')),
    );
  });

  test('the memory limit is written into the module as its maximum', () async {
    final engine = RecordingEngine();
    final module = testModule(engine: engine, memory: DataSize.ofMegabytes(8));
    await expectLater(module.load(), _loadFailure(contains('recorded')));
    final memory = WasmBinary.read(engine.compiled.single).memories.single;
    expect(memory.maximumPages, 8 * 1024 * 1024 ~/ wasmPageSize);
  });

  test("a module's own lower maximum stays", () async {
    final engine = RecordingEngine();
    final module = testModule(
      engine: engine,
      bytes: abiModule(memoryFlags: 0x01, maximumPages: 3),
    );
    await expectLater(module.load(), _loadFailure(contains('recorded')));
    final memory = WasmBinary.read(engine.compiled.single).memories.single;
    expect(memory.maximumPages, 3);
  });

  test(
    'a module that starts with more memory than its limit fails the load',
    () async {
      final module = testModule(
        bytes: abiModule(minimumPages: 20),
        memory: DataSize.ofMegabytes(1),
      );
      await expectLater(
        module.load(),
        _loadFailure(
          allOf(contains('over its limit'), contains('memory')),
        ),
      );
    },
  );

  test('an imported, shared or 64-bit memory fails the load', () async {
    final cases = {
      abiModule(importMemory: true): 'imports its memory',
      abiModule(memoryFlags: 0x03): 'shared',
      abiModule(memoryFlags: 0x04): '64-bit',
    };
    for (final MapEntry(key: bytes, value: message) in cases.entries) {
      final module = testModule(bytes: bytes);
      await expectLater(module.load(), _loadFailure(contains(message)));
    }
  });

  test('a file that is no usable module is asked for again, not read from '
      'the copy a cache kept', () async {
    final unusable = [
      Uint8List.fromList('{"error": "moved"}'.codeUnits),
      abiModule(memoryFlags: 0x03, maximumPages: 3),
    ];
    for (final first in unusable) {
      var answer = first;
      final address = _Kept(
        Uri.parse('https://cdn.example.com/test.wasm'),
        () => answer,
      );
      final engine = RecordingEngine();
      final module = FfiModule(
        'test',
        const FfiModuleSettings(
          location: 'https://cdn.example.com/test.wasm',
          allowUnverified: true,
        ),
        engine: engine,
        locations: ResourceLocations(
          DefaultResourceLoader(
            protocolResolvers: [
              FunctionProtocolResolver((location, loader) => address),
            ],
          ),
        ),
        objectMapper: moduleMapper(),
      );
      await expectLater(module.load(), _loadFailure(anything));
      expect(engine.compiled, isEmpty);
      answer = testModuleBytes();
      await expectLater(module.load(), _loadFailure(contains('recorded')));
      expect(engine.compiled, hasLength(1));
    }
  });

  test('a failed load is tried again by the next call', () async {
    final engine = RecordingEngine();
    final module = testModule(engine: engine);
    await expectLater(module.load(), _loadFailure(contains('recorded')));
    await expectLater(
      module.call<int>('add', arguments: {'a': 1, 'b': 2}),
      _loadFailure(contains('recorded')),
    );
    expect(engine.compiled, hasLength(2));
    expect(module.isLoaded, isFalse);
  });
}
