import 'dart:async';
import 'dart:math';

import 'package:spring_boot_starter_logging/spring_auto_configuration.dart';
import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

const log = SpringLog('neon.shop');

// A remote service: records each batch, can be slow ([gate]) or failing
// ([failWith]), and can log itself while it writes ([during]).
final class RecordingAppender extends BatchLogAppender {
  RecordingAppender({
    super.threshold,
    super.batchSize,
    super.interval,
    super.queueSize,
    super.maxInMemorySize,
  });

  final batches = <List<String>>[];
  Completer<void>? gate;
  StateError? failWith;
  FutureOr<void> Function()? during;
  int calls = 0;
  var _inFlight = 0;
  int mostInFlight = 0;

  List<String> get written => [for (final batch in batches) ...batch];

  @override
  Future<void> writeAll(List<SpringLogRecord> records) async {
    calls++;
    _inFlight++;
    mostInFlight = max(mostInFlight, _inFlight);
    try {
      await during?.call();
      if (gate case final gate?) {
        await gate.future;
      }
      if (failWith case final error?) {
        throw error;
      }
      batches.add([for (final record in records) record.message]);
    } finally {
      _inFlight--;
    }
  }
}

final class RecordingTracker implements BackgroundWorkTracker {
  final tracked = <Future<void>>[];

  @override
  void track(Future<void> work) => tracked.add(work);
}

void main() {
  final logged = <SpringLogRecord>[];
  late SpringLogHandler previous;
  late SpringLogLevel previousLevel;

  // The logging system in short: every record to the list, then to
  // [appender].
  void route(LogAppender appender) {
    SpringLog.handler = (record) {
      logged.add(record);
      appender.append(record);
    };
  }

  List<String> reports(SpringLogLevel level) => [
    for (final record in logged)
      if (record.loggerName == 'spring_boot_starter_logging' &&
          record.level == level)
        record.message,
  ];

  setUp(() {
    previous = SpringLog.handler;
    previousLevel = SpringLog.level;
    SpringLog.level = SpringLogLevel.trace;
    logged.clear();
  });
  tearDown(() {
    SpringLog.handler = previous;
    SpringLog.level = previousLevel;
  });

  test('writes batchSize records at a time, the rest after interval', () async {
    final appender = RecordingAppender(
      batchSize: 3,
      interval: const Duration(milliseconds: 40),
    );
    route(appender);
    for (var i = 0; i < 7; i++) {
      log.info('r$i');
    }
    expect(appender.batches, isEmpty, reason: 'not on the logging call');
    await pumpEventQueue();
    expect(appender.batches, [
      ['r0', 'r1', 'r2'],
      ['r3', 'r4', 'r5'],
    ]);
    expect(appender.waiting, 1);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(appender.batches.last, ['r6']);
    expect(appender.waiting, 0);
  });

  test('a record waits at most interval for its batch to fill up', () async {
    final appender = RecordingAppender(
      interval: const Duration(milliseconds: 30),
    );
    route(appender);
    log
      ..info('a')
      ..warning('b');
    await pumpEventQueue();
    expect(appender.batches, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(appender.batches, [
      ['a', 'b'],
    ]);
  });

  test('one batch at a time, in the order of the records', () async {
    final appender = RecordingAppender(batchSize: 2)..gate = Completer<void>();
    route(appender);
    for (var i = 0; i < 5; i++) {
      log.info('r$i');
    }
    await pumpEventQueue();
    expect(appender.calls, 1, reason: 'the next batch waits for this one');
    log
      ..info('r5')
      ..info('r6');
    appender.gate!.complete();
    await appender.flush();
    expect(appender.mostInFlight, 1);
    expect(appender.written, [for (var i = 0; i < 7; i++) 'r$i']);
  });

  test('the threshold keeps the important records only', () async {
    final appender = RecordingAppender(threshold: SpringLogLevel.warning);
    route(appender);
    log
      ..info('quiet')
      ..warning('slow payment')
      ..error('payment failed');
    await appender.flush();
    expect(appender.written, ['slow payment', 'payment failed']);
  });

  test('a failing batch is lost: the first failure is logged with its error, '
      'later losses are counted and logged once it writes again', () async {
    final appender = RecordingAppender(batchSize: 1)
      ..failWith = StateError('service down');
    route(appender);
    log.info('a');
    await pumpEventQueue();
    expect(reports(SpringLogLevel.error), [
      contains('cannot write 1 log records, which are lost'),
    ]);
    expect(reports(SpringLogLevel.error).single, contains('service down'));
    log
      ..info('b')
      ..info('c');
    await pumpEventQueue();
    expect(reports(SpringLogLevel.error), hasLength(1), reason: 'once');
    appender.failWith = null;
    log.info('d');
    await pumpEventQueue();
    expect(appender.written, ['d']);
    expect(reports(SpringLogLevel.warning), [
      contains('writes again: 2 log records were lost while it failed'),
    ]);
    // The reports reach the other outputs, not this appender.
    expect(appender.waiting, 0);
    expect(appender.calls, 4);
  });

  test('what writeAll logs is not queued again, after an await too: a '
      'failing service does not feed itself', () async {
    final appender = RecordingAppender()
      ..during = () async {
        const SpringLog('neon.client').info('posting');
        await Future<void>.delayed(Duration.zero);
        const SpringLog('neon.client').warning('slow answer');
      };
    route(appender);
    log.info('x');
    await appender.flush();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(appender.batches, [
      ['x'],
    ]);
    expect(appender.calls, 1);
    expect(
      logged.map((record) => record.message),
      containsAll(['posting', 'slow answer']),
      reason: 'the other outputs still get them',
    );
  });

  test('from 80% of the queue on, records below WARN are dropped; warnings '
      'and errors are kept up to queueSize, then dropped too; every drop is '
      'counted and reported in one line, by level', () async {
    final appender = RecordingAppender(batchSize: 1, queueSize: 10)
      ..gate = Completer<void>();
    route(appender);
    for (var i = 0; i < 20; i++) {
      log.info('i$i');
    }
    log
      ..warning('w0')
      ..warning('w1')
      ..error('e0');
    expect(appender.waiting, 10, reason: '8 infos (80% of 10) and 2 more');
    appender.gate!.complete();
    await appender.flush();
    expect(appender.written, [for (var i = 0; i < 8; i++) 'i$i', 'w0', 'w1']);
    expect(reports(SpringLogLevel.warning), [
      matches(
        RegExp(
          r'^RecordingAppender dropped 13 log records \(12 INFO, 1 ERROR\) '
          r'since \d{4}-\d\d-\d\dT[\d:.]+Z: it fell behind \(queueSize 10, '
          r'maxInMemorySize 32MB\)$',
        ),
      ),
    ]);
  });

  test(
    'maxInMemorySize bounds the bytes the waiting records are counted as',
    () async {
      final appender = RecordingAppender(batchSize: 1, maxInMemorySize: 8192)
        ..gate = Completer<void>();
      route(appender);
      // 128 + 2 * 1000 bytes each: three fit under 80% of 8KB.
      final long = 'x' * 1000;
      for (var i = 0; i < 5; i++) {
        log.info(long);
      }
      expect(appender.waiting, 3);
      expect(appender.waitingBytes, 3 * 2128);
      log.error(long);
      expect(appender.waiting, 3, reason: 'a fourth passes the ceiling');
      appender.gate!.complete();
      await appender.flush();
      expect(appender.written, hasLength(3));
      expect(appender.waitingBytes, 0);
      expect(reports(SpringLogLevel.warning), [
        allOf(
          contains('dropped 3 log records (2 INFO, 1 ERROR) since '),
          endsWith('(queueSize 8192, maxInMemorySize 8KB)'),
        ),
      ]);
    },
  );

  test('flush writes what waits without waiting for the interval', () async {
    final appender = RecordingAppender(interval: const Duration(hours: 1));
    route(appender);
    await appender.flush(); // nothing waits
    log
      ..info('a')
      ..info('b')
      ..info('c');
    await appender.flush();
    expect(appender.batches, [
      ['a', 'b', 'c'],
    ]);
  });

  test('close writes the last batch and takes no more records', () async {
    final appender = RecordingAppender(interval: const Duration(hours: 1));
    route(appender);
    log
      ..info('a')
      ..info('b');
    final closing = appender.close();
    expect(closing, isA<Future<void>>());
    await closing;
    expect(appender.batches, [
      ['a', 'b'],
    ]);
    log.info('late');
    await pumpEventQueue();
    expect(appender.waiting, 0);
    expect(appender.close(), isNull, reason: 'nothing waits');
  });

  test(
    'an error writeAll leaves unhandled is logged, the isolate goes on',
    () async {
      final appender = RecordingAppender()
        ..during = () {
          unawaited(Future<void>.error(StateError('stray')));
        };
      route(appender);
      log.info('x');
      await appender.flush();
      await pumpEventQueue();
      expect(reports(SpringLogLevel.error), [
        contains('left an error unhandled while writing log records'),
      ]);
      expect(appender.written, ['x']);
    },
  );

  test('invalid sizes are refused', () {
    expect(() => RecordingAppender(batchSize: 0), throwsArgumentError);
    expect(() => RecordingAppender(queueSize: 0), throwsArgumentError);
    expect(() => RecordingAppender(maxInMemorySize: 0), throwsArgumentError);
  });

  group('in an application', () {
    final runner = const ApplicationContextRunner()
        .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
        .withPropertyValues([
          'logging.pattern.console=%m',
          'spring.output.ansi.enabled=never',
        ]);
    final system = LoggingSystem.instance;
    final console = <String>[];

    setUp(() {
      // The context's own debug lines stay out of the test's output.
      SpringLog.level = SpringLogLevel.info;
      console.clear();
      system.console.out = console.add;
    });
    tearDown(() => system.console.out = null);

    test('a bean is added to the logging system as it is created, and its '
        'last batch is written by closeAsync()', () async {
      late RecordingAppender appender;
      await runner
          .withBean<RecordingAppender>(
            () => appender = RecordingAppender(
              interval: const Duration(hours: 1),
            ),
          )
          .runAsync((context) {
            expect(system.appenders, contains(appender));
            log
              ..info('order placed')
              ..warning('stock low');
          });
      expect(appender.batches, [
        ['order placed', 'stock low'],
      ]);
      expect(system.appenders, isNot(contains(appender)));
      expect(console, ['order placed', 'stock low']);
    });

    test('LoggingSystem.flush writes the batches waiting', () async {
      final appender = RecordingAppender(interval: const Duration(hours: 1));
      await runner.withBean<RecordingAppender>(() => appender).runAsync((
        context,
      ) async {
        log.info('a');
        await system.flush();
        expect(appender.batches, [
          ['a'],
        ]);
      });
    });
  });

  group('background work', () {
    final runner = const ApplicationContextRunner()
        .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
        .withPropertyValues(['spring.output.ansi.enabled=never']);
    final system = LoggingSystem.instance;

    test('the records that wait are handed to the tracker, which ends once '
        'they are written', () async {
      final tracker = RecordingTracker();
      final appender = RecordingAppender(
        interval: const Duration(milliseconds: 20),
      )..workTracker = tracker;
      route(appender);
      log
        ..info('a')
        ..info('b');
      expect(tracker.tracked, hasLength(1), reason: 'one round, not a record');
      var ended = false;
      unawaited(tracker.tracked.single.then((_) => ended = true));
      await pumpEventQueue();
      expect(ended, isFalse);
      await Future.wait(tracker.tracked);
      expect(appender.written, ['a', 'b']);
      expect(ended, isTrue);
    });

    test('the round ends when the writing failed too, and a new one starts '
        'with the next record', () async {
      final tracker = RecordingTracker();
      final appender =
          RecordingAppender(
              interval: const Duration(milliseconds: 10),
            )
            ..workTracker = tracker
            ..failWith = StateError('down');
      route(appender);
      log.info('lost');
      await Future.wait(tracker.tracked);
      appender.failWith = null;
      log.info('kept');
      expect(tracker.tracked, hasLength(2));
      await Future.wait(tracker.tracked);
      expect(appender.written, ['kept']);
    });

    test('a flush ends the round', () async {
      final tracker = RecordingTracker();
      final appender = RecordingAppender(interval: const Duration(hours: 1))
        ..workTracker = tracker;
      route(appender);
      log.info('a');
      await appender.flush();
      await tracker.tracked.single;
      expect(appender.written, ['a']);
    });

    test('without a tracker the records are written as before', () async {
      final appender = RecordingAppender(
        interval: const Duration(milliseconds: 10),
      );
      route(appender);
      log.info('a');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(appender.written, ['a']);
    });

    test(
      'a BatchLogAppender bean gets the tracker bean of the context',
      () async {
        final tracker = RecordingTracker();
        final appender = RecordingAppender(interval: const Duration(hours: 1));
        await runner
            .withBean<RecordingAppender>(() => appender)
            .withBean<BackgroundWorkTracker>(() => tracker)
            .runAsync((context) async {
              expect(appender.workTracker, same(tracker));
              log.info('a');
              expect(tracker.tracked, hasLength(1));
              await system.flush();
            });
      },
    );

    test('without a tracker bean the appender keeps its default', () async {
      final appender = RecordingAppender(interval: const Duration(hours: 1));
      await runner.withBean<RecordingAppender>(() => appender).runAsync((
        context,
      ) async {
        expect(appender.workTracker, isA<UnawaitedWorkTracker>());
      });
    });
  });
}
