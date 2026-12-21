// The example's application as a @SpringBootTest class, on node. The
// generator writes spring_gen/declarative/exchange.test.spring.dart.
@TestOn('node')
library;

import 'dart:typed_data';

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_ffi_core/spring_ffi_core.dart';
import 'package:test/test.dart';

import '../../example/example.dart';
import '../spring_gen/declarative/exchange.test.spring.dart';

@SpringBootTest(
  application: 'example/example.dart',
  properties: {'logging.level.root': 'warn'},
)
class ExchangeTest {
  @Autowired()
  late Greeter greeter;

  @Autowired()
  late FfiTemplate template;

  @Test()
  Future<void> theInterfaceAndTheTemplateCallTheSameModule() async {
    final declared = await greeter.add(2, 3);
    final called = await template.call<int>(
      'greeter',
      'add',
      arguments: {'a': 2, 'b': 3},
    );
    expect(declared, called);
  }

  @Test()
  Future<void> bytesComeBackReversed() async {
    final reversed = await greeter.reverse(Uint8List.fromList([9, 8]));
    expect(reversed, [8, 9]);
  }
}

void main() {
  runSpringTests();
}
