// The memory of a process that logs faster than its log isolate writes:
// records of 1 KB at one level, in bursts of 100, the event loop turning
// between them, to a standard output that takes all (run it with `>
// /dev/null`); every 2 seconds standard error shows how many were logged
// and the resident memory. Not part of the tests; run with
//   dart compile exe benchmark/async_logging_flood_benchmark.dart -o /tmp/flood
//   /tmp/flood warn async 4 > /dev/null    # level, async or sync, seconds
//
// December 2026, Apple M5, AOT, foreground runs of 4 seconds, medians of
// 3 (before: the queue without ceilings for warnings and errors):
//
//              before                         after
// run          logged    RSS 2 s   RSS 4 s    logged    RSS 4 s
// warn async   7034700   3997 MB   6125 MB    1071900     61 MB
// warn sync     878700     49 MB     49 MB     934100     49 MB
// info async  12534400     56 MB     56 MB   11838600     56 MB
//
// Before, the queue of the log isolate dropped records below WARN from 80%
// of logging.async.queue-size on, and kept every warning and error: a
// flood of them grew the backlog by the difference of the two rates, here
// 1.5 GB a second, until the process ran out of memory. Now a warning at a
// full queue waits until the log isolate has written enough for it, so the
// caller logs as fast as the lines get out (about 265,000 records of 1 KB
// a second here) and the queue holds at most 8192 records and 32 MB. A
// flood of INFO records is dropped from 80% on, as before; the ceiling in
// bytes and the count by level cost the caller about 14 ns a dropped
// record (4% fewer logged in alternating runs: 12.5 against 13.0 million).
import 'dart:async';
import 'dart:io';

import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

const _log = SpringLog('neon.shop.api');

Future<void> main(List<String> args) async {
  final level = args.isEmpty ? 'warn' : args.first;
  final async = args.length < 2 || args[1] == 'async';
  final seconds = args.length > 2 ? int.parse(args[2]) : 10;
  LoggingSystem.instance
    ..asyncEnabled = async
    ..configure(
      StandardEnvironment(systemEnvironment: const {})
        ..propertySources.addFirst(
          const MapPropertySource('flood', {
            'spring.output.ansi.enabled': 'never',
            'logging.console.enabled': 'true',
          }),
        ),
    )
    ..install();
  final payload = 'x' * 1000;
  final watch = Stopwatch()..start();
  var logged = 0;
  var nextReport = 2000;
  while (watch.elapsed.inSeconds < seconds) {
    for (var i = 0; i < 100; i++, logged++) {
      if (level == 'warn') {
        _log.warning('rejected request $logged $payload');
      } else {
        _log.info('handled request $logged $payload');
      }
    }
    await Future<void>.delayed(Duration.zero);
    if (watch.elapsedMilliseconds >= nextReport) {
      stderr.writeln(
        't=${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s '
        'logged=$logged rss=${_megabytes(ProcessInfo.currentRss)}MB',
      );
      nextReport += 2000;
    }
  }
  stderr.writeln(
    'done logged=$logged rss=${_megabytes(ProcessInfo.currentRss)}MB',
  );
  exit(0);
}

int _megabytes(int bytes) => bytes ~/ (1024 * 1024);
