// What the host checks of a compiled module: its imports, its exports and
// the version of its ABI. Modules written by hand, compiled by node.
@TestOn('node')
library;

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart'
    show prepareTestPlatform;
import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';
import 'wasm_modules.dart';

Matcher _loadFailure(Matcher message) => throwsA(
  isA<FfiModuleLoadException>().having(
    (error) => error.message,
    'message',
    message,
  ),
);

void main() {
  setUpAll(prepareTestPlatform);

  test('a module of the ABI written by hand loads', () async {
    final module = testModule(bytes: abiModule());
    await module.load();
    expect(module.isLoaded, isTrue);
  });

  test('a module of another version of the ABI fails the load', () async {
    final module = testModule(bytes: abiModule(version: 2));
    await expectLater(
      module.load(),
      _loadFailure(allOf(contains('version 2'), contains('spring_ffi'))),
    );
  });

  test(
    'an import the host does not give fails the load and is named',
    () async {
      final module = testModule(bytes: abiModule(importGlobal: true));
      await expectLater(
        module.load(),
        _loadFailure(
          allOf(contains('env.g'), contains('wasi_snapshot_preview1')),
        ),
      );
    },
  );

  test('a module without the exports of the ABI fails the load', () async {
    final module = testModule(bytes: abiModule(exportAbi: false));
    await expectLater(
      module.load(),
      _loadFailure(
        allOf(contains('spring_abi_version'), contains('spring_call')),
      ),
    );
  });
}
