import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/appenders.dart';
import 'package:spring_boot_starter_logging/src/file_appender.dart';
import 'package:spring_boot_starter_logging/src/log_pattern.dart';

/// The console as the asynchronous outputs write it, in a form another
/// isolate can receive: the pattern without its lookup, the record bar,
/// the threshold and what makes the console there
/// (`PlatformConsole.inAnotherIsolate`).
final class ConsoleOutputSettings {
  /// The settings of [console], whose console another isolate makes with
  /// [make].
  ConsoleOutputSettings.of(ConsoleAppender console, {required this.make})
    : pattern = logPatternSource(console.pattern),
      recordBar = console.recordBar,
      threshold = console.threshold;

  /// The console's pattern.
  final LogPatternSource pattern;

  /// `ConsoleAppender.recordBar`.
  final bool recordBar;

  /// The lowest level the console shows.
  final SpringLogLevel threshold;

  /// Makes the console in the isolate that writes: standard output or
  /// standard error (`logging.console.target`), the device log, ...
  final PlatformConsole Function() make;

  /// The console these settings describe, in this isolate; `%t` prints
  /// what [thread] returns.
  ConsoleAppender open({required String Function() thread}) => ConsoleAppender(
    pattern: logPatternFromSource(pattern, thread: thread),
    output: make(),
    threshold: threshold,
  )..recordBar = recordBar;
}

/// The log file as `logging.file.*` describes it, in a form another
/// isolate can receive: the starter opens it in the application's
/// isolate, or the log isolate of `logging.async.enabled` does.
final class FileOutputSettings {
  /// The settings of the file at [path].
  const FileOutputSettings({
    required this.path,
    required this.pattern,
    required this.encoding,
    required this.maxFileSize,
    required this.maxHistory,
    required this.totalSizeCap,
    required this.cleanHistoryOnStart,
    required this.threshold,
  });

  /// The file, resolved against `LoggingSystem.fileDirectory`.
  final String path;

  /// `logging.pattern.file`.
  final LogPatternSource pattern;

  /// The name of the charset (`logging.charset.file`).
  final String encoding;

  /// `logging.file.rolling-policy.max-file-size`, in bytes.
  final int maxFileSize;

  /// `logging.file.rolling-policy.max-history`.
  final int maxHistory;

  /// `logging.file.rolling-policy.total-size-cap`, in bytes.
  final int totalSizeCap;

  /// `logging.file.rolling-policy.clean-history-on-start`.
  final bool cleanHistoryOnStart;

  /// `logging.threshold.file`.
  final SpringLogLevel threshold;

  /// These settings, deleting the rolled-over files on opening only when
  /// [clean]: on the first opening after the starter read them.
  FileOutputSettings cleaning({required bool clean}) =>
      clean == cleanHistoryOnStart
      ? this
      : FileOutputSettings(
          path: path,
          pattern: pattern,
          encoding: encoding,
          maxFileSize: maxFileSize,
          maxHistory: maxHistory,
          totalSizeCap: totalSizeCap,
          cleanHistoryOnStart: clean,
          threshold: threshold,
        );

  /// Opens the file in this isolate; `%t` prints what [thread] returns.
  /// Throws what [FileAppender] throws when it cannot be opened.
  FileAppender open({required String Function() thread}) => FileAppender(
    path,
    pattern: logPatternFromSource(pattern, thread: thread),
    encoding: Encoding.getByName(encoding) ?? utf8,
    maxFileSize: maxFileSize,
    maxHistory: maxHistory,
    totalSizeCap: totalSizeCap,
    cleanHistoryOnStart: cleanHistoryOnStart,
    threshold: threshold,
  );
}

/// The outputs' settings that do not change with each batch: the file
/// (`null`: none), the origin of `%r`, the ceilings of the queue, what a
/// full queue does and the longest flush on close.
final class LogOutputSettings {
  /// The settings.
  const LogOutputSettings({
    required this.file,
    required this.origin,
    required this.queueSize,
    required this.maxFlushTime,
    this.maxInMemorySize = defaultMaxInMemorySize,
    this.neverBlock = false,
  });

  /// `logging.async.max-in-memory-size` unless set: 32 MB.
  static const int defaultMaxInMemorySize = 32 * 1024 * 1024;

  /// The log file; `null` when there is none.
  final FileOutputSettings? file;

  /// When `%r` counts from, in the application's isolate.
  final DateTime origin;

  /// `logging.async.queue-size`: the most records waiting to be written;
  /// from 80% of it on, the records below WARN are dropped.
  final int queueSize;

  /// `logging.async.max-in-memory-size`: the most bytes the waiting
  /// records are counted as (`LogOverflowPolicy.sizeOf`); from 80% of it
  /// on, the records below WARN are dropped.
  final int maxInMemorySize;

  /// `logging.async.never-block`: whether a warning or an error that
  /// finds the queue full is dropped and counted (`true`), or the caller
  /// waits until the outputs have written enough for it (`false`, the
  /// default).
  final bool neverBlock;

  /// `logging.async.max-flush-time`: how long closing waits for the
  /// records still waiting, and how long a caller waits at a full queue
  /// while the outputs write nothing.
  final Duration maxFlushTime;
}
