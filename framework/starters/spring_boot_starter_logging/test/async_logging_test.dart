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
      'dropped, never warnings and errors; the count is logged once', () async {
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
    expect(lines.skip(10), ['WARN ${droppedRecordsMessage(93, 10)}']);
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

    LogOutputSettings settings({int queueSize = 8192, String? file}) =>
        LogOutputSettings(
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
        expect(reports, [droppedRecordsMessage(6, 5)]);
        await outputs.close(Duration.zero);
      },
    );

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
