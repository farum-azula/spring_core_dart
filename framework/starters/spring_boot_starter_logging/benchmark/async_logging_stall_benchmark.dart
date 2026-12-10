// Whether a standard output nobody reads holds up the isolate that logs:
// it logs a record of 200 characters every 100 microseconds for 4
// seconds, and a timer writes a tick to standard error every 200 ms.
// Not part of the tests; run with
//   dart compile exe benchmark/async_logging_stall_benchmark.dart -o /tmp/stall
//   (/tmp/stall async | sleep 6) 2>&1 | tail -3     # or: sync
//
// December 2026, Apple M5, AOT, macOS (a pipe holds 64 KB); before: the
// queue without ceilings for warnings and errors:
//
// run     before: ticks  logged    after: ticks  logged
// async               1     678               1     716
// sync                0       -               0       -
//
// With the log isolate the process stood still once the pipe was full, a
// tick at its end; written on the logging call it stood still at once, and
// the broken pipe ended it with an error when `sleep` exited.
//
// Once the pipe is full, the log isolate's write blocks in the operating
// system; the Dart VM then cannot bring the isolates of the program to a
// safepoint (a garbage collection waits for every isolate), and the
// isolate that logs stops at its next allocation, timers and all. The
// queue's ceilings do not change this: a console nobody reads stops the
// program, with or without logging.async.enabled, as `print` would. A
// warning that finds the queue full waits at most
// logging.async.max-flush-time for the log isolate where it can run.
import 'dart:async';
import 'dart:io';

import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

const _log = SpringLog('neon.shop.api');

Future<void> main(List<String> args) async {
  LoggingSystem.instance
    ..asyncEnabled = args.isEmpty || args.first == 'async'
    ..configure(
      StandardEnvironment(systemEnvironment: const {})
        ..propertySources.addFirst(
          const MapPropertySource('stall', {
            'spring.output.ansi.enabled': 'never',
            'logging.console.enabled': 'true',
          }),
        ),
    )
    ..install();
  final watch = Stopwatch()..start();
  var logged = 0;
  var ticks = 0;
  Timer.periodic(const Duration(milliseconds: 200), (_) {
    ticks++;
    stderr.writeln('tick ${watch.elapsedMilliseconds}ms logged=$logged');
  });
  final payload = 'x' * 200;
  while (watch.elapsed.inSeconds < 4) {
    _log.info('handled request $logged $payload');
    logged++;
    await Future<void>.delayed(const Duration(microseconds: 100));
  }
  stderr.writeln(
    'end ${watch.elapsedMilliseconds}ms logged=$logged ticks=$ticks',
  );
  exit(0);
}
