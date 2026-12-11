import 'dart:async';
import 'dart:collection';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/appenders.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_overflow_policy.dart';

const _log = SpringLog('spring_boot_starter_logging');

// Marks the zone a batch is written in: what is logged there (the HTTP
// client's or the database's own lines) is not queued again.
final _writingBatch = Object();

/// An appender for a service that takes records in batches: a remote log
/// service, a table, a crash reporter's API. Implement [writeAll]; the
/// records are queued on the logging call and written [batchSize] at a
/// time, at the latest after [interval], one batch after another.
///
/// It runs in the application's isolate, with or without
/// `logging.async.enabled`, and bounds its queue as the asynchronous
/// outputs do, at [queueSize] records and [maxInMemorySize] bytes: from
/// 80% of either on, the records below WARN are dropped; warnings and
/// errors are kept up to the ceilings, then dropped too, since a caller
/// cannot wait here for the event loop it holds itself. Every drop is
/// counted, by level, and reported in one warning (`dropped 12 log
/// records (12 INFO) since ...`) once less than 80% of both wait again.
/// A batch whose [writeAll] fails is lost:
/// the first failure is logged with its error, then the lost records are
/// counted and logged once a batch is written again. What [writeAll] logs
/// itself (the lines of the client it calls) is not queued again, so a
/// failing service does not feed itself. [flush] writes what waits, and
/// [close] (the context's close, for a bean) writes the last batch,
/// awaited by `closeAsync()` for at most `logging.async.max-flush-time`.
///
/// Declare it as a bean, which the starter adds to the logging system and
/// closes with the context, or add it with `LoggingSystem.addAppender`.
///
/// Records that wait are work that outlives the call that logged them. A
/// platform that stops its process when a request is answered (an edge
/// function) is told through [workTracker]: while records wait, one
/// `Future` that ends when none waits any more is handed to it, in the
/// zone of the call that queued the first record, so the instance is kept
/// until the batches are written. The starter sets [workTracker] of an
/// appender bean to the context's `BackgroundWorkTracker` bean; without
/// one the records are written as they always were, and nobody waits.
///
/// ```dart
/// // Warnings and errors, 50 at a time, into the `app_log` table.
/// @Component()
/// class AppLogAppender extends BatchLogAppender {
///   AppLogAppender(this.logs)
///     : super(threshold: SpringLogLevel.warning, batchSize: 50);
///
///   final AppLogRepository logs;
///
///   @override
///   Future<void> writeAll(List<SpringLogRecord> records) => logs.saveAll([
///     for (final record in records)
///       AppLog(
///         level: record.level.name,
///         logger: record.loggerName,
///         message: record.message,
///         loggedAt: record.time,
///       ),
///   ]);
/// }
/// ```
///
/// Spring (Java): no counterpart in Logback, whose appenders are called on
/// the logging thread; services ship their own (the batching of a Loki or
/// Elasticsearch appender).
abstract class BatchLogAppender extends LogAppender {
  /// An appender writing [batchSize] records at a time, at the latest
  /// [interval] after the first one waits, keeping at most [queueSize]
  /// records and [maxInMemorySize] bytes waiting (a record counted as 128
  /// bytes and two a character of its message).
  BatchLogAppender({
    super.threshold,
    this.batchSize = 100,
    this.interval = const Duration(seconds: 1),
    int queueSize = 8192,
    int maxInMemorySize = 32 * 1024 * 1024,
  }) : _policy = LogOverflowPolicy(
         queueSize: queueSize,
         maxInMemorySize: maxInMemorySize,
       ) {
    if (batchSize < 1) {
      throw ArgumentError.value(batchSize, 'batchSize', 'must be positive');
    }
  }

  /// Told about the records that wait, so a platform that stops after a
  /// request keeps its instance until they are written. The starter sets
  /// it for an appender bean to the context's `BackgroundWorkTracker`
  /// bean; [UnawaitedWorkTracker] (nobody waits) until then.
  BackgroundWorkTracker workTracker = const UnawaitedWorkTracker();

  /// The most records one [writeAll] gets.
  final int batchSize;

  /// How long a record waits at most for its batch to fill up.
  final Duration interval;

  /// How many records may wait; from 80% of it on, records below WARN are
  /// dropped.
  int get queueSize => _policy.queueSize;

  /// How many bytes the waiting records may be counted as; from 80% of it
  /// on, records below WARN are dropped.
  int get maxInMemorySize => _policy.maxInMemorySize;

  final LogOverflowPolicy _policy;
  final _queue = ListQueue<SpringLogRecord>();
  var _queueBytes = 0;
  var _writing = 0;
  var _writingBytes = 0;
  Timer? _timer;
  // Whether [_timer] writes on the next turn of the event loop: a full
  // batch waits.
  var _writeSoon = false;
  var _closed = false;
  var _flushing = false;
  Completer<void>? _idle;
  // Ends when no record waits; handed to [workTracker] when the first one
  // is queued, in the zone of the call that logged it.
  Completer<void>? _round;
  // While writing fails: the records lost since the failure was logged.
  var _failing = false;
  var _lost = 0;

  // Forked from the root zone, never from a caller's (a request's zone
  // values must not reach later batches); an error [writeAll] leaves
  // unhandled (a future nobody awaits) is logged, not an end of the
  // isolate.
  late final Zone _zone = Zone.root.fork(
    specification: ZoneSpecification(
      handleUncaughtError: (self, parent, zone, error, stackTrace) => self.run(
        () => _log.error(
          '$runtimeType left an error unhandled while writing log '
          'records: $error',
          error: error,
          stackTrace: stackTrace,
        ),
      ),
    ),
    zoneValues: {_writingBatch: true},
  );

  /// The records queued or being written.
  int get waiting => _queue.length + _writing;

  /// The bytes the records queued or being written are counted as.
  int get waitingBytes => _queueBytes + _writingBytes;

  /// Writes [records], at most [batchSize] of them, to the service; the
  /// next batch waits for the returned future. A failure loses the batch
  /// (see the class). Called in the application's isolate, never for two
  /// batches at once.
  Future<void> writeAll(List<SpringLogRecord> records);

  @override
  void append(SpringLogRecord record) {
    if (Zone.current[_writingBatch] == true) {
      return;
    }
    super.append(record);
  }

  @override
  void write(SpringLogRecord record) {
    if (_closed) {
      return;
    }
    final size = LogOverflowPolicy.sizeOf(record);
    switch (_policy.admit(record.level, size, waiting, waitingBytes)) {
      case LogAdmission.admitted:
        break;
      case LogAdmission.discarded:
        return;
      case LogAdmission.full:
        _policy.drop(record.level);
        return;
    }
    _queue.add(record);
    _queueBytes += size;
    _trackRound();
    if (_writing > 0) {
      return;
    }
    if (_queue.length >= batchSize) {
      if (!_writeSoon) {
        _writeSoon = true;
        _timer?.cancel();
        _timer = _zone.createTimer(Duration.zero, _writeNext);
      }
    } else {
      _timer ??= _zone.createTimer(interval, _writeNext);
    }
  }

  void _writeNext() {
    _timer?.cancel();
    _timer = null;
    _writeSoon = false;
    if (_writing > 0) {
      return;
    }
    if (_queue.isEmpty) {
      _becameIdle();
      return;
    }
    final batch = <SpringLogRecord>[];
    var bytes = 0;
    while (batch.length < batchSize && _queue.isNotEmpty) {
      final record = _queue.removeFirst();
      bytes += LogOverflowPolicy.sizeOf(record);
      batch.add(record);
    }
    _queueBytes -= bytes;
    _writing = batch.length;
    _writingBytes = bytes;
    unawaited(
      _zone
          .run(() => _invoke(batch))
          .then(
            (_) => _written(batch.length),
            onError: (Object error) => _failed(batch.length, error),
          ),
    );
  }

  Future<void> _invoke(List<SpringLogRecord> batch) {
    try {
      return writeAll(batch);
    } on Object catch (error, stackTrace) {
      return Future.error(error, stackTrace);
    }
  }

  void _written(int count) {
    _writing = 0;
    _writingBytes = 0;
    if (_failing) {
      _failing = false;
      final lost = _lost;
      _lost = 0;
      _report(
        () => _log.warning(
          '$runtimeType writes again: $lost log records were lost while it '
          'failed',
        ),
      );
    }
    _next();
  }

  void _failed(int count, Object error) {
    _writing = 0;
    _writingBytes = 0;
    if (_failing) {
      _lost += count;
    } else {
      _failing = true;
      _report(
        () => _log.error(
          '$runtimeType cannot write $count log records, which are lost '
          '(later losses are counted until it writes again): $error',
        ),
      );
    }
    _next();
  }

  void _next() {
    final dropped = _policy.takeDropped(waiting, waitingBytes);
    if (dropped != null) {
      _report(
        () => _log.warning(
          '$runtimeType dropped $dropped: it fell behind (queueSize '
          '$queueSize, maxInMemorySize ${describeDataSize(maxInMemorySize)})',
        ),
      );
    }
    if (_queue.isEmpty) {
      _becameIdle();
    } else if (_queue.length >= batchSize || _flushing || _closed) {
      _writeNext();
    } else {
      _timer ??= _zone.createTimer(interval, _writeNext);
    }
  }

  // Logged in the writing zone: the other outputs get the line, the
  // batch appenders do not.
  void _report(void Function() log) => _zone.run(log);

  void _trackRound() {
    if (_round != null) {
      return;
    }
    final round = Completer<void>();
    _round = round;
    workTracker.track(round.future);
  }

  void _becameIdle() {
    _flushing = false;
    _round?.complete();
    _round = null;
    final idle = _idle;
    _idle = null;
    idle?.complete();
  }

  /// Writes every record waiting now, batch after batch, without waiting
  /// for [interval]; completes when none waits. `LoggingSystem.flush`
  /// calls it.
  @override
  Future<void> flush() {
    if (waiting == 0) {
      return Future.value();
    }
    _flushing = true;
    final idle = (_idle ??= Completer<void>()).future;
    if (_writing == 0) {
      _writeNext();
    }
    return idle;
  }

  /// Writes the last batches and takes no more records; `null` when none
  /// waits. Called when the appender is removed from the logging system,
  /// and when the context of an appender bean closes.
  @override
  FutureOr<void> close() {
    _closed = true;
    if (waiting == 0) {
      _timer?.cancel();
      _timer = null;
      _writeSoon = false;
      _becameIdle();
      return null;
    }
    return flush();
  }
}
