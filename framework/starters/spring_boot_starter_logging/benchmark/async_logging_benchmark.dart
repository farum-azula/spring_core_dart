// What a log line costs the code that logs it, and how fast the lines get
// out, with the console and the file written on the logging call (sync),
// by the log isolate (logging.async.enabled), and on the next turn of the
// event loop (the web's way, run here on the VM); one isolate, and a pool
// of four that share the log isolate. Spring Boot's patterns, no colours.
//
// Each scenario runs in a child process whose standard output this
// program reads: as fast as it can, or at 1 MB/s for a slow pipe (a log
// shipper that falls behind). Records are logged in bursts of 100, the
// event loop turning between them as between requests. "Caller" is the
// time the logging isolate spends per record: the burst and the
// microtasks it scheduled (formatting and writing when sync; handing over
// when async). "Total" runs until every line is written. Not part of the
// tests; run with
//   dart run benchmark/async_logging_benchmark.dart
//   dart compile exe benchmark/async_logging_benchmark.dart -o /tmp/alb && /tmp/alb
//
// December 2026, Apple M5, AOT, background QoS (taskpolicy -b: the
// efficiency cores; a foreground run formats about 5 times faster, Spring
// Boot's console pattern in 1.0 us instead of 5.8 us, so compare the
// rows), medians of 3 runs; "lines" are the console's (else the file's):
//
// scenario                   records  caller ns  total ms  lines  dropped
// sync console, slow pipe      20000     142535      2857  20000        0
// async console, slow pipe     20000       1895       992   7554    12448
// sync console                 50000      16798       853  50000        0
// async console                50000       1373       136  12554    37496
// async console, keep all      50000       2028       460  50000        0
// event-loop console           50000        700       439  50000        0
// sync file                    50000       7932       406  50000        0
// async file                   50000       1353       143  13054    36997
// async file, keep all         50000       1825       470  50000        0
// event-loop file              50000        695       452  50000        0
// sync console+file            50000      24274      1233  50000        0
// async console+file, all      50000       2222       879  50000        0
// pool of 4, sync console      50000      29133       384  50000        0
// pool of 4, async console     50000       4278       493  50000        0
// pool of 4, async file        50000       3514       449  50000        0
//
// The caller pays 4 to 75 times less with the log isolate; on a slow pipe
// it is no longer held up by the reader (142.5 us a record) and the
// records below WARN that do not fit in the queue are dropped and
// counted. On the slow pipe the async caller's cost varies from run to
// run, 1.1 to 7.7 us a record (December 2026, 30 runs): a garbage
// collection that falls while the log isolate's write is blocked waits
// for that write. A flood like this one outruns the log isolate's formatting
// (about 9 us a record here) at the default queue size; "keep all" runs a
// queue that holds every record. The event loop's mode costs the caller
// least, but writes in the same isolate on the next turn: the total does
// not shrink.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';
import 'package:spring_boot_starter_logging/src/log_pattern.dart';
import 'package:spring_boot_starter_logging/src/outputs/event_loop_log_outputs.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_output_settings.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_outputs.dart';

const _burst = 100;
const _runs = 3;

enum _Mode { sync, async, eventLoop }

final class _Scenario {
  const _Scenario(
    this.name, {
    required this.mode,
    this.console = false,
    this.file = false,
    this.isolates = 1,
    this.slowPipe = false,
    this.records = 50000,
    this.queueSize = 8192,
  });

  final String name;
  final _Mode mode;
  final bool console;
  final bool file;
  final int isolates;
  final bool slowPipe;
  final int records;

  // logging.async.queue-size: the default, at which a flood like this one
  // drops the records below WARN, or one that keeps them all.
  final int queueSize;
}

const _all = 65536;

const _scenarios = [
  _Scenario(
    'sync console, slow pipe',
    mode: _Mode.sync,
    console: true,
    slowPipe: true,
    records: 20000,
  ),
  _Scenario(
    'async console, slow pipe',
    mode: _Mode.async,
    console: true,
    slowPipe: true,
    records: 20000,
  ),
  _Scenario('sync console', mode: _Mode.sync, console: true),
  _Scenario('async console', mode: _Mode.async, console: true),
  _Scenario(
    'async console, keep all',
    mode: _Mode.async,
    console: true,
    queueSize: _all,
  ),
  _Scenario('event-loop console', mode: _Mode.eventLoop, console: true),
  _Scenario('sync file', mode: _Mode.sync, file: true),
  _Scenario('async file', mode: _Mode.async, file: true),
  _Scenario(
    'async file, keep all',
    mode: _Mode.async,
    file: true,
    queueSize: _all,
  ),
  _Scenario('event-loop file', mode: _Mode.eventLoop, file: true),
  _Scenario(
    'sync console+file',
    mode: _Mode.sync,
    console: true,
    file: true,
  ),
  _Scenario(
    'async console+file, all',
    mode: _Mode.async,
    console: true,
    file: true,
    queueSize: _all,
  ),
  _Scenario(
    'pool of 4, sync console',
    mode: _Mode.sync,
    console: true,
    isolates: 4,
  ),
  _Scenario(
    'pool of 4, async console',
    mode: _Mode.async,
    console: true,
    isolates: 4,
    queueSize: _all,
  ),
  _Scenario(
    'pool of 4, async file',
    mode: _Mode.async,
    file: true,
    isolates: 4,
    queueSize: _all,
  ),
];

const _log = SpringLog('neon.shop.checkout.PaymentService');

Future<void> main(List<String> arguments) async {
  if (arguments.isNotEmpty) {
    await _child(_scenarios[int.parse(arguments.first)]);
    return;
  }
  stdout.writeln(
    '${'scenario'.padRight(26)} records  caller ns  total ms  lines  dropped',
  );
  for (var index = 0; index < _scenarios.length; index++) {
    final scenario = _scenarios[index];
    final results = [for (var run = 0; run < _runs; run++) await _run(index)];
    double median(double Function(_Result result) of) {
      final values = results.map(of).toList()..sort();
      return values[values.length ~/ 2];
    }

    stdout.writeln(
      '${scenario.name.padRight(26)} '
      '${'${scenario.records}'.padLeft(7)}  '
      '${median((r) => r.callerNanos).toStringAsFixed(0).padLeft(9)}  '
      '${median((r) => r.totalMillis).toStringAsFixed(0).padLeft(8)}  '
      '${median((r) => r.lines.toDouble()).toStringAsFixed(0).padLeft(5)}  '
      '${median((r) => r.dropped.toDouble()).toStringAsFixed(0).padLeft(7)}',
    );
  }
}

final class _Result {
  const _Result(this.callerNanos, this.totalMillis, this.lines, this.dropped);

  final double callerNanos;
  final double totalMillis;
  final int lines;
  final int dropped;
}

// Starts the scenario's child and reads its output.
Future<_Result> _run(int index) async {
  final scenario = _scenarios[index];
  final script = Platform.script.toFilePath();
  final process = await Process.start(Platform.resolvedExecutable, [
    if (script.endsWith('.dart')) script,
    '$index',
  ]);
  var lines = 0;
  var dropped = 0;
  final droppedCount = RegExp(r'Dropped (\d+) log records');
  late StreamSubscription<List<int>> reading;
  final read = Completer<void>();
  var pending = '';
  reading = process.stdout.listen(
    (chunk) {
      final text = pending + latin1.decode(chunk);
      final end = text.lastIndexOf('\n');
      pending = text.substring(end + 1);
      for (final line in const LineSplitter().convert(
        text.substring(0, end + 1),
      )) {
        lines++;
        if (droppedCount.firstMatch(line) case final match?) {
          dropped += int.parse(match.group(1)!);
        }
      }
      if (scenario.slowPipe) {
        // 1 MB/s: the reader takes its time with each chunk.
        reading.pause(
          Future<void>.delayed(Duration(microseconds: chunk.length)),
        );
      }
    },
    onDone: read.complete,
  );
  final report = process.stderr
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .toList();
  await read.future;
  await reading.cancel();
  final code = await process.exitCode;
  final lastReport = (await report).lastWhere(
    (line) => line.startsWith('RESULT '),
    orElse: () => throw StateError('scenario failed ($code)'),
  );
  final values = lastReport.split(' ');
  // The console's lines when there is a console, else the file's.
  return _Result(
    double.parse(values[1]),
    double.parse(values[2]),
    scenario.console ? lines : int.parse(values[3]),
    scenario.console ? dropped : int.parse(values[4]),
  );
}

StandardEnvironment _environment(_Scenario scenario, String file) =>
    StandardEnvironment(systemEnvironment: const {})
      ..propertySources.addFirst(
        MapPropertySource('benchmark', {
          'spring.output.ansi.enabled': 'never',
          'logging.console.enabled': '${scenario.console}',
          if (scenario.file) 'logging.file.name': file,
          'logging.file.rolling-policy.max-file-size': '0B',
          'logging.async.max-flush-time': '120s',
          'logging.async.queue-size': '${scenario.queueSize}',
        }),
      );

// One scenario, in this process: the isolate that logs is measured, its
// lines go to standard output and the file; the report to standard error.
Future<void> _child(_Scenario scenario) async {
  final directory = Directory.systemTemp.createTempSync('log_benchmark');
  final file = '${directory.path}/bench.log';
  final total = Stopwatch()..start();
  double callerNanos;
  if (scenario.isolates == 1) {
    final flush = _start(scenario, file);
    callerNanos = await _logBursts(scenario.records);
    await flush();
  } else {
    final flush = _start(scenario, file);
    final handoff = IsolateHandoff.collect();
    final share = scenario.records ~/ scenario.isolates;
    final callers = await Future.wait([
      for (var i = 0; i < scenario.isolates; i++)
        _poolIsolate(scenario, file, handoff, share, i),
    ]);
    await flush();
    callerNanos = callers.reduce((a, b) => a + b) / callers.length;
  }
  total.stop();
  var fileLines = 0;
  var dropped = 0;
  if (scenario.file) {
    for (final line in File(file).readAsLinesSync()) {
      fileLines++;
      final match = RegExp(r'Dropped (\d+) log records').firstMatch(line);
      if (match != null) {
        dropped += int.parse(match.group(1)!);
      }
    }
  }
  directory.deleteSync(recursive: true);
  stderr.writeln(
    'RESULT ${callerNanos.toStringAsFixed(1)} '
    '${(total.elapsedMicroseconds / 1000).toStringAsFixed(1)} '
    '$fileLines $dropped',
  );
}

// Sets up this isolate's logging as [scenario] says; returns what waits
// until every line is written.
Future<void> Function() _start(_Scenario scenario, String file) {
  final system = LoggingSystem.instance
    ..asyncEnabled = scenario.mode == _Mode.async
    ..configure(_environment(scenario, file))
    ..install();
  if (scenario.mode != _Mode.eventLoop) {
    return system.flush;
  }
  // The web's outputs, on the VM: the logging system's console and file
  // settings, written on the next turn of the event loop.
  final outputs = EventLoopLogOutputs(
    LogOutputSettings(
      file: scenario.file
          ? FileOutputSettings(
              path: file,
              pattern: logPatternSource(
                LogPattern(LogPattern.defaultFilePattern),
              ),
              encoding: 'utf-8',
              maxFileSize: 0,
              maxHistory: 0,
              totalSizeCap: 0,
              cleanHistoryOnStart: false,
              threshold: SpringLogLevel.trace,
            )
          : null,
      origin: DateTime.now(),
      queueSize: scenario.queueSize,
      maxFlushTime: const Duration(seconds: 120),
    ),
    _Console(scenario.console ? system.console : null),
  );
  system.uninstall();
  SpringLog.handler = outputs.add;
  return () => outputs.flush(const Duration(seconds: 120));
}

final class _Console implements LogOutputSource {
  _Console(this.asyncConsole);

  @override
  final ConsoleAppender? asyncConsole;
}

// Logs [records] in bursts; the nanoseconds per record this isolate spent
// in the bursts and the microtasks they scheduled.
Future<double> _logBursts(int records) async {
  final watch = Stopwatch();
  var logged = 0;
  while (logged < records) {
    watch.start();
    for (var i = 0; i < _burst && logged < records; i++, logged++) {
      _log.info('payment authorised', fields: {'order': logged});
    }
    // The microtasks scheduled by the burst run before this await ends.
    await Future<void>.value();
    watch.stop();
    // The event loop turns, as between two requests.
    await Future<void>.delayed(Duration.zero);
  }
  return watch.elapsedMicroseconds * 1000 / records;
}

Future<double> _poolIsolate(
  _Scenario scenario,
  String file,
  Map<String, Object?> handoff,
  int records,
  int index,
) {
  final mode = scenario.mode;
  final console = scenario.console;
  final logToFile = scenario.file;
  final queueSize = scenario.queueSize;
  return Isolate.run(() async {
    IsolateHandoff.receive(handoff);
    final flush = _start(
      _Scenario(
        'pool',
        mode: mode,
        console: console,
        file: logToFile,
        records: records,
        queueSize: queueSize,
      ),
      file,
    );
    final nanos = await _logBursts(records);
    await flush();
    return nanos;
  }, debugName: 'pool-$index');
}
