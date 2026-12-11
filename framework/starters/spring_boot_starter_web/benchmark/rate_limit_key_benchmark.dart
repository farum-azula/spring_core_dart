// What a `#{...}` rate limit key costs per request: the built-in expression
// resolver for a key of one expression and for a template of two parts,
// each compiled (the functions the build writes for a @RateLimiter on a
// handler, joined by ExpressionRateLimitKeyResolver.compiledKey) and
// interpreted (a rule of the properties, or
// spring.expression.compiler.mode: off). Only the key is measured: no
// store, no filter. Not part of the tests; run with
//   dart run benchmark/rate_limit_key_benchmark.dart
//   dart compile exe benchmark/rate_limit_key_benchmark.dart -o /tmp/rk && /tmp/rk
//
// December 2026, AOT, microseconds per key (medians of 5 rounds of
// 200 000), compiled / interpreted:
//   #{headers['X-Api-Key']}:            0.190 / 1.701
//   #{path}:#{headers['X-Api-Key']}:    0.779 / 2.703

import 'dart:io';

import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:spring_web_dart/testing.dart';

const _calls = 200000;
const _runs = 5;

void main() {
  final resolver = ExpressionRateLimitKeyResolver();
  final request = RateLimitRequest(
    MockServerHttpRequest(
      HttpMethod.get,
      '/api/reports',
      headers: HttpHeaders({'X-Api-Key': 'k-1'}),
    ),
    address: () => '203.0.113.9',
  );
  CompiledExpression? find(String expression) => switch (expression) {
    'path' => CompiledExpression(
      RateLimiter,
      'key',
      'path',
      (input) => (input.root! as RateLimitKeyRoot).path,
    ),
    "headers['X-Api-Key']" => CompiledExpression(
      RateLimiter,
      'key',
      "headers['X-Api-Key']",
      (input) => (input.root! as RateLimitKeyRoot).headers['X-Api-Key'],
    ),
    _ => null,
  };
  stdout.writeln(
    'microseconds per key (medians of $_runs runs of $_calls), '
    'compiled / interpreted:',
  );
  for (final key in [
    "#{headers['X-Api-Key']}",
    "#{path}:#{headers['X-Api-Key']}",
  ]) {
    final compiled = resolver.compiledKey(key, find)!;
    final fast = _median(
      () => resolver.resolveCompiled(key, compiled, request),
    );
    final slow = _median(() => resolver.resolve(key, request));
    stdout.writeln('  ${key.padRight(36)} $fast / $slow');
  }
}

String _median(void Function() call) {
  for (var i = 0; i < _calls ~/ 10; i++) {
    call();
  }
  final times = <double>[];
  for (var run = 0; run < _runs; run++) {
    final watch = Stopwatch()..start();
    for (var i = 0; i < _calls; i++) {
      call();
    }
    watch.stop();
    times.add(watch.elapsedMicroseconds / _calls);
  }
  times.sort();
  return times[_runs ~/ 2].toStringAsFixed(3);
}
