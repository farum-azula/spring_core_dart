// The modules a build leaves out, as the generator lists them in the
// applications of the examples: the startup check in the debug part
// (`_$debugAutoConfigurations`), which the library spreads in under
// `!dart.vm.product`, since the example does not set
// spring.main.startup-checks.enabled; the transaction-aware caches in
// every build of the example, and in none of without_transactions/, whose
// application.yml sets spring.cache.transaction-aware: false.
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

String _generated(String file) => File(
  Isolate.resolvePackageUriSync(
    Uri.parse(
      'package:spring_boot_starter_cache/spring_boot_starter_cache.dart',
    ),
  )!.resolve('../example/spring_gen/$file').toFilePath(),
).readAsStringSync().replaceAll(RegExp(r'\s+'), '');

const _transactionAware =
    'springBootStarterCacheTransactionAwareAutoConfiguration';

void main() {
  test('the startup check is not in a release build by default', () {
    expect(
      _generated('example.spring.debug.dart'),
      matches(
        RegExp(
          r'_\$debugAutoConfigurations=>\[[^\]]*'
          r'_i\d+\.springBootStarterCacheStartupChecksAutoConfiguration,',
        ),
      ),
    );
    expect(
      _generated('example.spring.dart'),
      contains(
        "if(!constbool.fromEnvironment('dart.vm.product')&&"
        "!constbool.fromEnvironment('dart.vm.profile'))"
        r'..._$debugAutoConfigurations',
      ),
    );
  });

  test('the transaction-aware caches are in every build when the property '
      'is not set', () {
    expect(
      _generated('example.spring.dart'),
      matches(
        RegExp(
          r'autoConfigurations:\[[^\]]*_i\d+\.'
          '$_transactionAware,',
        ),
      ),
    );
    expect(
      _generated('example.spring.debug.dart'),
      isNot(contains(_transactionAware)),
    );
  });

  test('spring.cache.transaction-aware: false leaves them out of the '
      'build', () {
    for (final file in [
      'without_transactions/without_transactions.spring.dart',
      'without_transactions/without_transactions.spring.debug.dart',
    ]) {
      expect(
        _generated(file),
        isNot(contains(_transactionAware)),
        reason: file,
      );
    }
    expect(
      _generated('without_transactions/without_transactions.spring.dart'),
      contains('springBootStarterCacheAutoConfiguration'),
    );
  });
}
