import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/file_appender.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_output_settings.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_outputs.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_overflow_policy.dart';
import 'package:spring_boot_starter_logging/src/platform.dart' as platform;

const _log = SpringLog('spring_boot_starter_logging');

/// The outputs where no isolate can be started (a browser, an edge
/// function, compiled to JavaScript or WebAssembly): the records of one
/// turn of the event loop are written together on the next turn, in this
/// isolate. A burst of logging returns at once; the lines follow.
///
/// A warning or an error that finds the queue full is written at once
/// with everything that waits, on the logging call, as without
/// `logging.async.enabled`; with `logging.async.never-block` it is dropped
/// and counted instead.
final class EventLoopLogOutputs implements LogOutputs {
  /// Outputs writing as [settings] say, with the console [source] gives.
  EventLoopLogOutputs(LogOutputSettings settings, this.source)
    : _settings = settings,
      _policy = LogOverflowPolicy(
        queueSize: settings.queueSize,
        maxInMemorySize: settings.maxInMemorySize,
      ) {
    _openFile(settings.file);
  }

  /// Where the console comes from.
  final LogOutputSource source;

  LogOutputSettings _settings;
  LogOverflowPolicy _policy;
  FileAppender? _file;
  var _records = <SpringLogRecord>[];
  var _bytes = 0;
  var _scheduled = false;
  var _closed = false;

  @override
  int get waiting => _records.length;

  @override
  int get waitingBytes => _bytes;

  @override
  bool get inThisIsolate => true;

  @override
  void add(SpringLogRecord record) {
    if (_closed) {
      return;
    }
    final size = LogOverflowPolicy.sizeOf(record);
    switch (_policy.admit(record.level, size, _records.length, _bytes)) {
      case LogAdmission.admitted:
        break;
      case LogAdmission.discarded:
        return;
      case LogAdmission.full:
        if (_settings.neverBlock) {
          _policy.drop(record.level);
          return;
        }
        // The caller writes what waits: back-pressure, in this isolate,
        // which writes the lines anyway.
        _drain();
    }
    _records.add(record);
    _bytes += size;
    if (!_scheduled) {
      _scheduled = true;
      // Outside the caller's zone: a zone with a clock of its own (a fake
      // one in a test) does not hold the lines back, and a request's zone
      // values stay with the request.
      Zone.root.createTimer(Duration.zero, _drain);
    }
  }

  @override
  void replay(List<SpringLogRecord> records) {
    _drain();
    final file = _file;
    if (file == null || records.isEmpty) {
      return;
    }
    records.forEach(file.append);
    file.flush();
  }

  // Writes what waits; the count of dropped records, logged after its
  // batch, is written in the same call.
  void _drain() {
    _scheduled = false;
    while (_records.isNotEmpty) {
      final batch = _records;
      _records = <SpringLogRecord>[];
      _bytes = 0;
      try {
        source.asyncConsole?.writeAll(batch);
      } on Object catch (_) {
        // A broken console must not keep the lines from the file.
      }
      if (_file case final file?) {
        batch.forEach(file.append);
        file.flush();
      }
      final dropped = _policy.takeDropped(_records.length, _bytes);
      if (dropped != null) {
        _log.warning(droppedRecordsMessage(dropped, _settings));
      }
    }
  }

  @override
  void configure(LogOutputSettings settings) {
    _policy = _policy.resized(
      queueSize: settings.queueSize,
      maxInMemorySize: settings.maxInMemorySize,
    );
    _settings = settings;
    _drain();
    _file?.close();
    _file = null;
    _openFile(settings.file);
  }

  void _openFile(FileOutputSettings? settings) {
    if (settings == null) {
      return;
    }
    try {
      _file = settings.open(thread: () => platform.isolateName);
    } on Object catch (error) {
      _log.error(
        'Cannot open the log file ${settings.path} (logging goes on '
        'without it): $error',
      );
    }
  }

  @override
  UnsentLogRecords takeUnsent() {
    final unsent = _records;
    _records = <SpringLogRecord>[];
    _bytes = 0;
    return (records: unsent, replayed: const []);
  }

  @override
  Future<void> flush(Duration timeout) async => _drain();

  @override
  FutureOr<void> close(Duration timeout) {
    _drain();
    _closed = true;
    _file?.close();
    _file = null;
  }
}
