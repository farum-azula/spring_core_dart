// The function's configuration names the committed test module: its
// sha256 is the sha256 of
// framework/core/spring_ffi_core/example/lib/resources/modules/greeter.wasm,
// and lib/resources/modules/greeter.wasm (the module of the Worker) is that
// module with a memory maximum of 16 MB of its own. A rebuilt module
// (tool/rust_test_module.dart) that changed fails here before the stack
// or the Worker fails to load it.
@TestOn('vm')
library;

import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_starter_edge/spring_boot_starter_edge.dart'
    show Sha256;
import 'package:spring_ffi_core/src/abi/wasm_binary.dart';
import 'package:test/test.dart';

import 'cloudflare_test.dart' show workerModuleSha256;

final _workspace = Directory.fromUri(
  Isolate.resolvePackageUriSync(
    Uri.parse('package:spring_ffi_core/spring_ffi_core.dart'),
  )!.resolve('../../../../'),
);

void main() {
  final committed = File(
    '${_workspace.path}framework/core/spring_ffi_core/example/lib/'
    'resources/modules/greeter.wasm',
  ).readAsBytesSync();

  test("the configured sha256 is the committed module's", () {
    final configuration = File(
      '${_workspace.path}tool/ffi_checks/lib/resources/application.yml',
    ).readAsStringSync();
    final configured = RegExp(
      'sha256: .*([0-9a-f]{64})',
    ).firstMatch(configuration)?.group(1);
    expect(configured, Sha256.hex(Sha256.digest(committed)));
  });

  test("the Worker's module is the committed one with a maximum of 16 MB, "
      'and the Worker is told its sha256', () {
    final worker = File(
      '${_workspace.path}tool/ffi_checks/lib/resources/modules/greeter.wasm',
    ).readAsBytesSync();
    expect(worker, WasmBinary.withMemoryMaximum(committed, 256));
    expect(WasmBinary.read(worker).memories.single.maximumPages, 256);
    expect(workerModuleSha256, Sha256.hex(Sha256.digest(worker)));
  });
}
