// What the router's choice of a handler costs: RequestMappingHandlerMapping
// .getHandler for the controllers of the tests' application (test/app/,
// 40 mappings), for a path with a variable, a fixed path, a request with
// an Accept header, a path no handler maps (404) and a known path with
// another method (405). Only the choice is measured: no filter, no
// handler call, no response. Twice: without API versions, and with them
// (the version routing in the build, read from a header the requests
// carry, `1.0`), over the same mappings.
// Not part of the tests; run with
//   dart run benchmark/routing_benchmark.dart
//   dart compile exe benchmark/routing_benchmark.dart -o /tmp/rt && /tmp/rt
//
// December 2026, Apple M5, AOT, microseconds per getHandler (medians of
// 3 runs, each the median of 5 rounds of 200 000 calls), before the
// 0.11.1 changes / after, without versions / after, with versions:
//   GET, a path variable:   6.08 / 5.19 / 5.57
//   GET, a fixed path:      4.49 / 3.69 / 4.00
//   GET, with Accept:       7.15 / 5.17 / 5.54
//   GET, no handler (404):  3.97 / 3.92 / 3.89
//   PUT, known path (405):  4.80 / 4.78 / 4.79
// After, without versions, the router reads Accept only when a mapping of
// the request has `produces` (it parsed it, or `*/*`, for every request),
// and MediaType.parse keeps the types it read. With versions a handler
// costs 0.3 to 0.4 us more (the header read, the version parsed and
// checked, the candidates sorted by it); a 404 and a 405 nothing.

import 'dart:io';

import 'package:spring_boot_starter_web/spring_auto_configuration.dart';
import 'package:spring_boot_starter_web/spring_boot_starter_web.dart';
import 'package:spring_web_dart/testing.dart';

import '../test/app/app.dart';

const _calls = 200000;
const _runs = 5;

void main() {
  _measure('without API versions', versions: false);
  _measure('with API versions (a header, 1.0)', versions: true);
}

void _measure(String title, {required bool versions}) {
  final context =
      SpringApplication(
        [webTestBeans],
        autoConfigurations: [
          springBootAutoConfiguration,
          springBootStarterLoggingAutoConfiguration,
          springBootStarterWebAutoConfiguration,
          if (versions) springBootStarterWebApiVersionAutoConfiguration,
        ],
      ).run(
        const [],
        properties: {
          'spring.main.web-application-type': 'none',
          'spring.main.banner-mode': 'off',
          'logging.level.root': 'error',
          if (versions) ...{
            'spring.mvc.apiversion.use.header': 'API-Version',
            'spring.mvc.apiversion.default': '1.0',
          },
        },
      );
  final router = context.getBean<RequestMappingHandlerMapping>();
  HttpHeaders headers([Map<String, String> more = const {}]) =>
      HttpHeaders({if (versions) 'API-Version': '1.0', ...more});
  final cases = <String, ServerHttpRequest>{
    'GET, a path variable': MockServerHttpRequest(
      HttpMethod.get,
      '/api/books/1111',
      headers: headers(),
    ),
    'GET, a fixed path': MockServerHttpRequest(
      HttpMethod.get,
      '/misc/text',
      headers: headers(),
    ),
    'GET, with Accept': MockServerHttpRequest(
      HttpMethod.get,
      '/api/books/1111',
      headers: headers({'Accept': 'application/json, text/plain;q=0.5'}),
    ),
    'GET, no handler (404)': MockServerHttpRequest(
      HttpMethod.get,
      '/nothing/here',
      headers: headers(),
    ),
  };
  stdout.writeln(
    '$title: microseconds per getHandler '
    '(medians of $_runs runs of $_calls):',
  );
  for (final MapEntry(key: name, value: request) in cases.entries) {
    final time = _median(() => router.getHandler(request));
    stdout.writeln('  ${name.padRight(24)} $time');
  }
  final wrongMethod = MockServerHttpRequest(
    HttpMethod.put,
    '/misc/text',
    headers: headers(),
  );
  stdout.writeln(
    '  ${'PUT, known path (405)'.padRight(24)} '
    '${_median(() {
      try {
        router.getHandler(wrongMethod);
      } on ErrorResponseException {
        // The 405 is the answer measured.
      }
    })}',
  );
  context.close();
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
    times.add(watch.elapsedMicroseconds / _calls);
  }
  times.sort();
  return times[_runs ~/ 2].toStringAsFixed(3);
}
