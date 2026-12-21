// On the Dart VM there is no engine yet: a module fails to load with an
// error that says where modules run.
@TestOn('vm')
library;

import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  test(
    'the VM has no engine, and the load failure says where modules run',
    () async {
      final module = testModule();
      expect(hostWasmEngine().name, 'none');
      await expectLater(
        module.load(),
        throwsA(
          isA<FfiModuleLoadException>().having(
            (error) => error.message,
            'message',
            allOf(contains('Dart VM'), contains('dart2wasm')),
          ),
        ),
      );
    },
  );
}
