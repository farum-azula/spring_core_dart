import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/appenders.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_output_settings.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_overflow_policy.dart';

/// The console and the log file written later and in batches, not on the
/// logging call: `logging.async.enabled`.
///
/// Where `Isolate.spawn` exists, one log isolate per process formats and
/// writes them; elsewhere (a browser, an edge function) they are written
/// on the next turn of the event loop. Records wait in a queue of at most
/// `logging.async.queue-size` records and
/// `logging.async.max-in-memory-size` bytes (`LogOverflowPolicy`): from
/// 80% of either on, those below WARN are dropped and counted; a warning
/// or an error that finds the queue full waits for room, or with
/// `logging.async.never-block` is dropped and counted.
abstract interface class LogOutputs {
  /// Takes [record], which the console or the file keeps, to write later;
  /// at a full queue waits for room first, or drops it (see the class).
  void add(SpringLogRecord record);

  /// Takes [records] the console has shown already (logged before the
  /// logging system took over), to write to the file only.
  void replay(List<SpringLogRecord> records);

  /// The file and the other settings from now on.
  void configure(LogOutputSettings settings);

  /// The records taken and not written yet.
  int get waiting;

  /// The bytes the records of [waiting] are counted as
  /// (`LogOverflowPolicy.sizeOf`).
  int get waitingBytes;

  /// Whether the records are written in this isolate (the event loop's
  /// outputs), so any console can be written there, an `out` function
  /// too; else only a console another isolate can make again
  /// (`PlatformConsole.inAnotherIsolate`).
  bool get inThisIsolate;

  /// The records taken and not handed to the writer yet, which this
  /// isolate writes itself when the outputs stop at a failed start: the
  /// report of the failure is among them; [replay]ed ones apart, for the
  /// file only.
  UnsentLogRecords takeUnsent();

  /// Completes once every record taken so far is written, or after
  /// [timeout].
  Future<void> flush(Duration timeout);

  /// Writes what waits, for at most [timeout], and stops: the file is
  /// closed. `null` when nothing waits.
  FutureOr<void> close(Duration timeout);
}

/// What [LogOutputs.takeUnsent] gives back: `records` for the console and
/// the file, `replayed` for the file only.
typedef UnsentLogRecords = ({
  List<SpringLogRecord> records,
  List<SpringLogRecord> replayed,
});

/// What the outputs ask the logging system for each batch.
abstract interface class LogOutputSource {
  /// The console the outputs write now; `null` while they do not: it is
  /// off, or, for outputs in another isolate, it writes to an `out`
  /// function or to a console that cannot be made there, which stay in
  /// the isolate that logs.
  ConsoleAppender? get asyncConsole;
}

/// Makes the outputs of this platform.
typedef LogOutputsFactory = LogOutputs Function(
  LogOutputSettings settings,
  LogOutputSource source,
);

/// The line, a warning, that [LogOutputs] log once fewer records wait than
/// 80% of their queue, after they [dropped] some: `Dropped 1205 log
/// records (1200 INFO, 5 WARN) since 2026-12-10T20:58:01.123456Z: the log
/// output fell behind (logging.async.queue-size=8192,
/// logging.async.max-in-memory-size=32MB)`.
String droppedRecordsMessage(
  DroppedLogRecords dropped,
  LogOutputSettings settings,
) =>
    'Dropped $dropped: the log output fell behind '
    '(logging.async.queue-size=${settings.queueSize}, '
    'logging.async.max-in-memory-size='
    '${describeDataSize(settings.maxInMemorySize)})';
