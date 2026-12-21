import 'dart:math';

import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

void main() {
  test('a context of ApplicationContextRunner has secure random numbers '
      'without a call of prepareTestPlatform', () {
    const ApplicationContextRunner().run((context) {
      expect(context.startupFailure, isNull);
      expect(Random.secure().nextInt(1 << 16), inInclusiveRange(0, 65535));
    });
  });

  test('prepareTestPlatform may be called again', () {
    prepareTestPlatform();
    prepareTestPlatform();
    final random = Random.secure();
    final values = {for (var i = 0; i < 8; i++) random.nextInt(1 << 30)};
    expect(values.length, greaterThan(1));
  });
}
