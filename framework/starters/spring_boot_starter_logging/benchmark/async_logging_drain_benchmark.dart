// How fast the log isolate gets warnings out to a standard output that
// takes all (run it with `> /dev/null`): [count] records of 1 KB with
// Spring Boot's console pattern, or errors with a stack trace, logged in
// bursts of 100, then flushed; and the memory the backlog holds when the
// logging is done. "Rate" is the records over the whole run, logging and
// flushing. With `keep-all` the queue's ceilings are out of reach
// (10,000,000 records, 4 GB), as the queue of warnings was before it had
// them. Not part of the tests; run with
//   dart compile exe benchmark/async_logging_drain_benchmark.dart -o /tmp/drain
//   /tmp/drain 200000 > /dev/null            # or: 50000 stack, 200000 keep-all
//
// December 2026, Apple M5, AOT, foreground, medians of 5 runs (before: the
// queue without ceilings for warnings and errors):
//
//                          before                  after
// run                      rate/s   RSS logged     rate/s   RSS logged
// 200000 warnings          281000   246 MB         287000    61 MB
// 200000 warnings, keep-all     -        -         303000   246 MB
// 50000 errors, stack      347000    67 MB         365000    65 MB
//
// With the default ceilings the caller waits for the log isolate, which
// writes as fast as before while the backlog stays at 8192 records; the
// log isolate itself formats faster (keep-all), as the time of a record
// is made once a millisecond.
import 'dart:async';
import 'dart:io';

import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

const _log = SpringLog('neon.shop.api');

Future<void> main(List<String> args) async {
  final count = args.isEmpty ? 200000 : int.parse(args.first);
  final withStack = args.contains('stack');
  final keepAll = args.contains('keep-all');
  LoggingSystem.instance
    ..asyncEnabled = true
    ..configure(
      StandardEnvironment(systemEnvironment: const {})
        ..propertySources.addFirst(
          MapPropertySource('drain', {
            'spring.output.ansi.enabled': 'never',
            'logging.console.enabled': 'true',
            'logging.async.max-flush-time': '600s',
            if (keepAll) 'logging.async.queue-size': '10000000',
            if (keepAll) 'logging.async.max-in-memory-size': '4GB',
          }),
        ),
    )
    ..install();
  final payload = 'x' * 1000;
  final trace = StackTrace.current;
  final logging = Stopwatch()..start();
  for (var i = 0; i < count; i++) {
    if (withStack) {
      _log.error(
        'request $i failed',
        error: StateError('bad input'),
        stackTrace: trace,
      );
    } else {
      _log.warning('rejected request $i $payload');
    }
    if (i % 100 == 99) {
      await Future<void>.delayed(Duration.zero);
    }
  }
  logging.stop();
  final rssAfterLogging = ProcessInfo.currentRss ~/ (1024 * 1024);
  final flushing = Stopwatch()..start();
  await LoggingSystem.instance.flush();
  flushing.stop();
  final total = logging.elapsedMilliseconds + flushing.elapsedMilliseconds;
  stderr.writeln(
    'records=$count logging=${logging.elapsedMilliseconds}ms '
    'rss_after_logging=${rssAfterLogging}MB '
    'flush=${flushing.elapsedMilliseconds}ms '
    'rate=${(count * 1000 / total).round()}/s',
  );
  exit(0);
}
