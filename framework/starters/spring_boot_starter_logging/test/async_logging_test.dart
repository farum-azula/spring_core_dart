@TestOn('vm')
library;

import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_starter_logging/spring_auto_configuration.dart';
import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';
import 'package:spring_boot_starter_logging/src/log_pattern.dart';
import 'package:spring_boot_starter_logging/src/outputs/event_loop_log_outputs.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_output_settings.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_outputs.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const log = SpringLog('neon.shop');

StandardEnvironment environment(Map<String, Object> properties) =>
    StandardEnvironment(systemEnvironment: const {})
      ..propertySources.addFirst(MapPropertySource('test', properties));

// The file settings every test shares: one line per record, its message.
Map<String, Object> fileProperties(String path, {String pattern = '%m%n'}) => {
  'logging.file.name': path,
  'logging.pattern.file': pattern,
  'logging.console.enabled': 'false',
  'logging.async.max-flush-time': '20s',
};

// The report of the records a full queue dropped: [counts] (a pattern),
// then the ceilings it names.
Matcher droppedReport(
  String counts, {
  String level = '',
  int queueSize = 8192,
  String maxInMemorySize = '32MB',
}) => matches(
  RegExp(
    '^${level}Dropped $counts since '
    r'\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d+Z: the log output fell behind '
    r'\(logging\.async\.queue-size='
    '$queueSize, '
    r'logging\.async\.max-in-memory-size='
    '$maxInMemorySize'
    r'\)$',
  ),
);

// A console the log isolate makes again: each line takes [lineDelay], and
// no line is written while the file at [pausedWhile] exists, as a console
// nobody reads (a full pipe) writes nothing.
final class SlowConsole extends PlatformConsole {
  const SlowConsole({required this.pausedWhile, this.lineDelay});

  final String pausedWhile;
  final Duration? lineDelay;

  @override
  void write(String line, SpringLogLevel level) {
    while (File(pausedWhile).existsSync()) {
      sleep(const Duration(milliseconds: 5));
    }
    if (lineDelay case final delay?) {
      sleep(delay);
    }
  }

  @override
  bool get supportsAnsi => false;

  @override
  PlatformConsole Function() get inAnotherIsolate =>
      () => SlowConsole(pausedWhile: pausedWhile, lineDelay: lineDelay);
}

// An isolate of a pool: it joins the first isolate's log isolate through
// the handoff, logs [count] records and waits until they are written.
Future<void> poolIsolate(
  (Map<String, Object?> handoff, String path, int index, int count) start,
) async {
  final (handoff, path, index, count) = start;
  IsolateHandoff.receive(handoff);
  final system = LoggingSystem.instance
    ..asyncEnabled = true
    ..configure(environment(fileProperties(path)))
    ..install();
  for (var i = 0; i < count; i++) {
    log.info('pool-$index $i ${'x' * 40}');
  }
  await system.flush();
  system.uninstall();
}

// A top-level function, so the closure Isolate.run sends holds only these
// values (never the test's logging system and its ports).
Future<void> runPoolIsolate(
  Map<String, Object?> handoff,
  String path,
  int index,
  int count,
) => Isolate.run(
  () => poolIsolate((handoff, path, index, count)),
  debugName: 'pool-$index',
);

void main() {
  final system = LoggingSystem.instance;
  late Directory directory;
  late SpringLogLevel savedLevel;

  setUp(() {
    savedLevel = SpringLog.level;
    directory = Directory.systemTemp.createTempSync('async_logging_test');
  });
  tearDown(() {
    system
      ..uninstall()
      ..asyncEnabled = false
      ..consoleEnabled = true;
    SpringLog.level = savedLevel;
    directory.deleteSync(recursive: true);
  });

  void start(Map<String, Object> properties) {
    system
      ..asyncEnabled = true
      ..configure(environment(properties))
      ..install();
  }

  test('the log isolate writes the file in the order of the records', () async {
    final path = '${directory.path}/shop.log';
    start(fileProperties(path));
    expect(system.file, isNull, reason: 'the log isolate has it');
    for (var i = 0; i < 3000; i++) {
      log.info('r$i');
    }
    await system.flush();
    expect(File(path).readAsLinesSync(), [
      for (var i = 0; i < 3000; i++) 'r$i',
    ]);
  });

  test('from 80% of logging.async.queue-size on, records below WARN are '
      'dropped and counted, warnings and errors are kept up to the ceiling; '
      'the drops are reported in one line, by level', () async {
    final path = '${directory.path}/shop.log';
    start({
      ...fileProperties(path, pattern: '%p %m%n'),
      'logging.async.queue-size': '10',
    });
    for (var i = 0; i < 100; i++) {
      log.info('i$i');
    }
    log
      ..warning('w0')
      ..error('e0')
      ..info('dropped too');
    await system.flush();
    final lines = File(path).readAsLinesSync();
    expect(lines.take(10), [
      for (var i = 0; i < 8; i++) 'INFO i$i',
      'WARN w0',
      'ERROR e0',
    ]);
    expect(lines.skip(10), [
      droppedReport(
        r'93 log records \(93 INFO\)',
        level: 'WARN ',
        queueSize: 10,
      ),
    ]);
  });

  group('a full queue (a console that writes slowly or not at all)', () {
    late File paused;
    late String path;

    // Starts the outputs with a console the log isolate writes slowly
    // ([lineDelay]) or not at all while [paused] exists, the queue's
    // [properties], and max-flush-time [maxFlushTime]; waits until the log
    // isolate is up. Flushes in the test wait up to 20 seconds.
    Future<void> startSlow(
      Map<String, Object> properties, {
      Duration maxFlushTime = const Duration(milliseconds: 300),
      Duration? lineDelay,
    }) async {
      path = '${directory.path}/shop.log';
      paused = File('${directory.path}/paused');
      final previous = system.console.output;
      system.console.output = SlowConsole(
        pausedWhile: paused.path,
        lineDelay: lineDelay,
      );
      addTearDown(() => system.console.output = previous);
      start({
        ...fileProperties(path, pattern: '%p %m%n'),
        'logging.console.enabled': 'true',
        'logging.pattern.console': '%m',
        'logging.async.max-flush-time': '${maxFlushTime.inMilliseconds}ms',
        ...properties,
      });
      system.asyncMaxFlushTime = const Duration(seconds: 20);
      log.info('ready');
      await system.flush();
    }

    test(
      'a warning or an error waits until the log isolate has written '
      'enough for it (logging.async.never-block=false, the default); '
      'while it writes nothing for max-flush-time, the record is dropped '
      'and counted, and so are the next ones until it writes again',
      () async {
        await startSlow({'logging.async.queue-size': '10'});
        paused.createSync();
        final watch = Stopwatch()..start();
        for (var i = 0; i < 20; i++) {
          log.warning('w$i');
        }
        final waited = watch.elapsed;
        expect(waited, greaterThanOrEqualTo(const Duration(milliseconds: 300)));
        expect(
          waited,
          lessThan(const Duration(seconds: 10)),
          reason: 'once given up, the next records are dropped at once',
        );
        paused.deleteSync();
        await system.flush();
        final lines = File(path).readAsLinesSync();
        expect(lines.take(11), [
          'INFO ready',
          for (var i = 0; i < 10; i++) 'WARN w$i',
        ]);
        expect(lines.skip(11), [
          droppedReport(
            r'10 log records \(10 WARN\)',
            level: 'WARN ',
            queueSize: 10,
          ),
        ]);
      },
    );

    test(
      'a console that writes slowly loses nothing: the caller waits as '
      'long as the log isolate writes, and the lines stay in order',
      () async {
        await startSlow(
          {'logging.async.queue-size': '10'},
          maxFlushTime: const Duration(seconds: 5),
          lineDelay: const Duration(milliseconds: 2),
        );
        final watch = Stopwatch()..start();
        for (var i = 0; i < 100; i++) {
          log.warning('w$i');
        }
        expect(
          watch.elapsed,
          greaterThanOrEqualTo(const Duration(milliseconds: 150)),
          reason: 'nine full batches of 10 lines, 2 ms each, were waited for',
        );
        await system.flush();
        expect(File(path).readAsLinesSync(), [
          'INFO ready',
          for (var i = 0; i < 100; i++) 'WARN w$i',
        ]);
      },
    );

    test('with logging.async.never-block=true a full queue drops a warning '
        'or an error at once, and counts it', () async {
      await startSlow(
        {'logging.async.queue-size': '10', 'logging.async.never-block': 'true'},
        maxFlushTime: const Duration(seconds: 5),
      );
      paused.createSync();
      final watch = Stopwatch()..start();
      for (var i = 0; i < 15; i++) {
        log.warning('w$i');
      }
      log
        ..error('e0')
        ..info('i0');
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      paused.deleteSync();
      await system.flush();
      final lines = File(path).readAsLinesSync();
      expect(lines.take(11), [
        'INFO ready',
        for (var i = 0; i < 10; i++) 'WARN w$i',
      ]);
      expect(lines.skip(11), [
        droppedReport(
          r'7 log records \(1 INFO, 5 WARN, 1 ERROR\)',
          level: 'WARN ',
          queueSize: 10,
        ),
      ]);
    });

    test(
      'logging.async.max-in-memory-size bounds the bytes: from 80% of it '
      'on, records below WARN are dropped, at it warnings and errors',
      () async {
        await startSlow(
          {
            'logging.async.max-in-memory-size': '8KB',
            'logging.async.never-block': 'true',
          },
          maxFlushTime: const Duration(seconds: 5),
        );
        paused.createSync();
        // 128 + 2 * 1000 bytes each: three fit under 80% of 8KB.
        String message(String name) =>
            '$name ${'x' * (1000 - name.length - 1)}';
        for (var i = 0; i < 6; i++) {
          log.info(message('i$i'));
        }
        for (var i = 0; i < 4; i++) {
          log.warning(message('w$i'));
        }
        paused.deleteSync();
        await system.flush();
        final lines = File(path).readAsLinesSync();
        expect(
          [for (final line in lines.take(4)) line.split(' ').take(2)],
          [
            ['INFO', 'ready'],
            ['INFO', 'i0'],
            ['INFO', 'i1'],
            ['INFO', 'i2'],
          ],
        );
        expect(lines.skip(4), [
          droppedReport(
            r'7 log records \(3 INFO, 4 WARN\)',
            level: 'WARN ',
            maxInMemorySize: '8KB',
          ),
        ]);
      },
    );
  });

  test('a console another isolate cannot make (one of yours, an out '
      'function) is written on the logging call; the file by the log '
      'isolate', () async {
    final path = '${directory.path}/shop.log';
    final previous = system.console.output;
    final recording = _RecordingConsole();
    system.console.output = recording;
    addTearDown(() => system.console.output = previous);
    start({
      ...fileProperties(path),
      'logging.console.enabled': 'true',
      'logging.pattern.console': '%m',
      'spring.output.ansi.enabled': 'never',
    });
    log.info('on the call');
    expect(recording.lines, ['on the call']);
    expect(system.file, isNull);
    await system.flush();
    expect(File(path).readAsLinesSync(), ['on the call']);
  });

  test('turning it off writes on the logging call again; the log isolate '
      'writes what it was handed as it ends', () async {
    final path = '${directory.path}/shop.log';
    start(fileProperties(path));
    log.info('handed over');
    system.asyncEnabled = false;
    expect(system.file, isNotNull);
    log.info('on the call');
    await system.flush();
    expect(
      File(path).readAsLinesSync(),
      unorderedEquals(['handed over', 'on the call']),
    );
  });

  test('closeAsync() waits for the records still waiting', () async {
    final path = '${directory.path}/shop.log';
    await const ApplicationContextRunner()
        .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
        .withAutoConfiguration(springBootStarterLoggingAsyncAutoConfiguration)
        .withPropertyValues([
          'logging.async.enabled=true',
          'logging.async.max-flush-time=20s',
          'logging.file.name=$path',
          'logging.pattern.file=%m%n',
          'logging.console.enabled=false',
        ])
        .runAsync((context) {
          expect(system.asyncEnabled, isTrue);
          for (var i = 0; i < 5000; i++) {
            log.info('r$i');
          }
        });
    expect(system.asyncEnabled, isFalse, reason: 'the context turned it on');
    expect(File(path).readAsLinesSync(), [
      for (var i = 0; i < 5000; i++) 'r$i',
    ]);
  });

  test('a failed start writes the records on the logging call, the report '
      'of the failure among them, as the process may end with it', () {
    final path = '${directory.path}/shop.log';
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
        .withAutoConfiguration(springBootStarterLoggingAsyncAutoConfiguration)
        .withPropertyValues([
          'logging.async.enabled=true',
          'logging.file.name=$path',
          'logging.pattern.file=%m%n',
          'logging.console.enabled=false',
        ])
        .withBean<Object>(() {
          log.error('the stock service is unreachable');
          throw StateError('no stock service');
        })
        .run((context) {
          expect(context, hasFailed());
          // No await: written before the failure is handed on.
          expect(
            File(path).readAsLinesSync(),
            contains('the stock service is unreachable'),
          );
        });
  });

  test('without its module in the build, logging.async.enabled=true is '
      'reported once and the outputs stay synchronous', () {
    final path = '${directory.path}/shop.log';
    final messages = <String>[];
    final previous = SpringLog.handler;
    SpringLog.handler = (record) => messages.add(record.message);
    addTearDown(() => SpringLog.handler = previous);
    const ApplicationContextRunner()
        .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
        .withPropertyValues([
          'logging.async.enabled=true',
          'logging.file.name=$path',
          'logging.console.enabled=false',
        ])
        .run((context) {
          expect(system.asyncEnabled, isFalse);
          expect(system.file, isNotNull);
        });
    expect(
      messages.where((message) => message.contains('no asynchronous logging')),
      hasLength(1),
    );
  });

  test('the isolates of a pool hand their records to the one log isolate: '
      'one writer of the file, rolled over correctly', () async {
    final path = '${directory.path}/shop.log';
    const maxFileSize = 4096;
    start({
      ...fileProperties(path),
      'logging.file.rolling-policy.max-file-size': '${maxFileSize}B',
      'logging.file.rolling-policy.max-history': '1000',
    });
    const isolates = 4;
    const count = 400;
    final handoff = IsolateHandoff.collect();
    expect(handoff, contains('spring.logging.outputs'));
    await Future.wait([
      for (var index = 0; index < isolates; index++)
        runPoolIsolate(handoff, path, index, count),
    ]);
    await system.flush();

    // The oldest file is the highest number; the current one is last.
    final files = [
      for (final entity in directory.listSync())
        if (entity is File) entity,
    ];
    int age(File file) {
      final suffix = file.path.substring(path.length);
      return suffix.isEmpty ? 0 : int.parse(suffix.substring(1));
    }

    files.sort((a, b) => age(b).compareTo(age(a)));
    expect(
      files.map(age).toList(),
      [for (var n = files.length - 1; n >= 0; n--) n],
      reason: 'no archive is missing or overwritten',
    );
    final lines = <String>[];
    for (final file in files) {
      expect(file.lengthSync(), lessThanOrEqualTo(maxFileSize));
      lines.addAll(file.readAsLinesSync());
    }
    expect(lines, hasLength(isolates * count));
    for (var index = 0; index < isolates; index++) {
      final own = [
        for (final line in lines)
          if (line.startsWith('pool-$index ')) line.split(' ')[1],
      ];
      expect(own, [for (var i = 0; i < count; i++) '$i'], reason: 'in order');
    }
  });

  group('EventLoopLogOutputs (the web, edge functions)', () {
    final console = <String>[];
    late ConsoleAppender appender;
    late _Source source;

    setUp(() {
      console.clear();
      appender = ConsoleAppender(
        pattern: LogPattern('%p %m'),
        out: console.add,
      );
      source = _Source(appender);
    });

    LogOutputSettings settings({
      int queueSize = 8192,
      int maxInMemorySize = LogOutputSettings.defaultMaxInMemorySize,
      bool neverBlock = false,
      String? file,
    }) => LogOutputSettings(
      file: file == null
          ? null
          : FileOutputSettings(
              path: file,
              pattern: logPatternSource(LogPattern('%m%n')),
              encoding: 'utf-8',
              maxFileSize: 0,
              maxHistory: 0,
              totalSizeCap: 0,
              cleanHistoryOnStart: false,
              threshold: SpringLogLevel.trace,
            ),
      origin: DateTime.now(),
      queueSize: queueSize,
      maxInMemorySize: maxInMemorySize,
      neverBlock: neverBlock,
      maxFlushTime: const Duration(seconds: 1),
    );

    SpringLogRecord record(SpringLogLevel level, String message) =>
        SpringLogRecord(level, 'neon.shop', message);

    test('the records of one turn are written on the next, together, in '
        'order', () async {
      final path = '${directory.path}/edge.log';
      final outputs = EventLoopLogOutputs(settings(file: path), source);
      for (var i = 0; i < 5; i++) {
        outputs.add(record(SpringLogLevel.info, 'r$i'));
      }
      expect(console, isEmpty, reason: 'not on the logging call');
      expect(outputs.waiting, 5);
      await Future<void>.delayed(Duration.zero);
      expect(console, [for (var i = 0; i < 5; i++) 'INFO r$i']);
      expect(File(path).readAsLinesSync(), [for (var i = 0; i < 5; i++) 'r$i']);
      await outputs.close(Duration.zero);
    });

    test(
      'a full queue drops records below WARN and reports the count once',
      () async {
        final reports = <String>[];
        final previous = SpringLog.handler;
        SpringLog.handler = (record) => reports.add(record.message);
        addTearDown(() => SpringLog.handler = previous);
        final outputs = EventLoopLogOutputs(settings(queueSize: 5), source);
        for (var i = 0; i < 10; i++) {
          outputs.add(record(SpringLogLevel.debug, 'd$i'));
        }
        outputs.add(record(SpringLogLevel.error, 'e'));
        await outputs.flush(Duration.zero);
        expect(console, [
          'DEBUG d0',
          'DEBUG d1',
          'DEBUG d2',
          'DEBUG d3',
          'ERROR e',
        ]);
        expect(reports, [
          droppedReport(r'6 log records \(6 DEBUG\)', queueSize: 5),
        ]);
        await outputs.close(Duration.zero);
      },
    );

    test(
      'a warning or an error that finds the queue full has it written '
      'on the logging call, as nothing can wait here: nothing is lost',
      () async {
        final outputs = EventLoopLogOutputs(settings(queueSize: 5), source);
        for (var i = 0; i < 7; i++) {
          outputs.add(record(SpringLogLevel.warning, 'w$i'));
        }
        expect(console, [for (var i = 0; i < 5; i++) 'WARN w$i']);
        expect(outputs.waiting, 2);
        await outputs.flush(Duration.zero);
        expect(console, [for (var i = 0; i < 7; i++) 'WARN w$i']);
        await outputs.close(Duration.zero);
      },
    );

    test('with never-block a full queue drops warnings and errors too, and '
        'counts them by level', () async {
      final reports = <String>[];
      final previous = SpringLog.handler;
      SpringLog.handler = (record) => reports.add(record.message);
      addTearDown(() => SpringLog.handler = previous);
      final outputs = EventLoopLogOutputs(
        settings(queueSize: 5, neverBlock: true),
        source,
      );
      for (var i = 0; i < 6; i++) {
        outputs.add(record(SpringLogLevel.warning, 'w$i'));
      }
      outputs.add(record(SpringLogLevel.error, 'e'));
      expect(console, isEmpty);
      await outputs.flush(Duration.zero);
      expect(console, [for (var i = 0; i < 5; i++) 'WARN w$i']);
      expect(reports, [
        droppedReport(r'2 log records \(1 WARN, 1 ERROR\)', queueSize: 5),
      ]);
      await outputs.close(Duration.zero);
    });

    test('the bytes the records are counted as have a ceiling too', () async {
      final reports = <String>[];
      final previous = SpringLog.handler;
      SpringLog.handler = (record) => reports.add(record.message);
      addTearDown(() => SpringLog.handler = previous);
      final outputs = EventLoopLogOutputs(
        settings(maxInMemorySize: 8192, neverBlock: true),
        source,
      );
      final long = 'x' * 1000;
      for (var i = 0; i < 5; i++) {
        outputs.add(record(SpringLogLevel.info, long));
      }
      expect(outputs.waiting, 3, reason: '3 * (128 + 2000) under 80% of 8KB');
      expect(outputs.waitingBytes, 3 * 2128);
      outputs.add(record(SpringLogLevel.error, long));
      expect(outputs.waiting, 3, reason: 'a fourth passes the ceiling');
      await outputs.flush(Duration.zero);
      expect(console, hasLength(3));
      expect(reports, [
        droppedReport(
          r'3 log records \(2 INFO, 1 ERROR\)',
          maxInMemorySize: '8KB',
        ),
      ]);
      await outputs.close(Duration.zero);
    });

    test('close writes what waits and takes no more records', () {
      final outputs = EventLoopLogOutputs(settings(), source)
        ..add(record(SpringLogLevel.info, 'last'));
      expect(outputs.close(Duration.zero), isNull);
      expect(console, ['INFO last']);
      outputs.add(record(SpringLogLevel.error, 'after'));
      expect(outputs.waiting, 0);
    });

    test('a failed start takes the records not written yet back', () async {
      final outputs = EventLoopLogOutputs(settings(), source)
        ..add(record(SpringLogLevel.error, 'report'));
      final (:records, :replayed) = outputs.takeUnsent();
      expect(records.map((record) => record.message), ['report']);
      expect(replayed, isEmpty);
      expect(outputs.waiting, 0);
      await outputs.close(Duration.zero);
      expect(console, isEmpty);
    });
  });
}

final class _RecordingConsole extends PlatformConsole {
  final lines = <String>[];

  @override
  void write(String line, SpringLogLevel level) => lines.add(line);

  @override
  bool get supportsAnsi => false;
}

final class _Source implements LogOutputSource {
  _Source(this.asyncConsole);

  @override
  final ConsoleAppender? asyncConsole;
}
