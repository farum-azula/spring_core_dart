// What the SpEL of annotations costs per call, through the generated
// proxies of test/benchmark: a @Cacheable hit with a key and a condition,
// @PreAuthorize with hasRole, with an argument compared with the user and
// with one compared with a property of the principal (an Object),
// and, for reference, an event listener whose condition is a Dart
// function. Not part of the tests; run with
//   dart run benchmark/spel_benchmark.dart
//   dart compile exe benchmark/spel_benchmark.dart -o /tmp/spel && /tmp/spel
import 'dart:async';
import 'dart:io';

import 'package:spring_boot_starter_cache/spring_auto_configuration.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:spring_security_core/spring_auto_configuration.dart';
import 'package:spring_security_core/spring_security_core.dart';

import '../test/benchmark/app.dart';
import '../test/benchmark/expressions.dart';

const _calls = 50000;

double _nanosPerCall(void Function(int i) body) {
  for (var i = 0; i < _calls ~/ 10; i++) {
    body(i);
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < _calls; i++) {
    body(i);
  }
  watch.stop();
  return watch.elapsedMicroseconds * 1000 / _calls;
}

String _median(List<double> runs) {
  final sorted = [...runs]..sort();
  return sorted[sorted.length ~/ 2].toStringAsFixed(0);
}

SecurityContext _user() {
  final user = User.withUsername('ada').password(null).roles(['USER']).build();
  return SecurityContextImpl(
    UsernamePasswordAuthenticationToken.authenticated(
      user,
      null,
      user.authorities,
    ),
  );
}

Future<void> main() async {
  final results = <String, List<double>>{};
  void record(String name, double nanos) => (results[name] ??= []).add(nanos);

  await const ApplicationContextRunner()
      .withUserConfiguration(benchmarkBeans)
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
      .withAutoConfiguration(springBootStarterCacheAutoConfiguration)
      .withAutoConfiguration(springSecurityCoreAutoConfiguration)
      .withPropertyValues(['logging.level.root=warn'])
      .runAsync((started) async {
        final context = started.context;
        final catalog = context.getBean<Catalog>()..title('1', false);
        final vault = context.getBean<Vault>();
        final event = Delivered(20);
        await SecurityContextHolder.runWithContext(() async {
          for (var run = 0; run < 5; run++) {
            record(
              '@Cacheable hit, key and condition',
              _nanosPerCall((_) => catalog.title('1', false)),
            );
            record(
              "@PreAuthorize(\"hasRole('USER')\")",
              _nanosPerCall((i) => vault.open(i)),
            );
            record(
              "@PreAuthorize('#owner == authentication.name')",
              _nanosPerCall((_) => vault.openOwn('ada')),
            );
            record(
              "@PreAuthorize('principal.username == #owner')",
              _nanosPerCall((_) => vault.openByUsername('ada')),
            );
            record(
              '@EventListener(condition: isHeavy)',
              _nanosPerCall((_) => context.publishEvent(event)),
            );
          }
        }, _user());
      });

  for (final MapEntry(:key, :value) in results.entries) {
    stdout.writeln('$key: ${_median(value)} ns');
  }
}
