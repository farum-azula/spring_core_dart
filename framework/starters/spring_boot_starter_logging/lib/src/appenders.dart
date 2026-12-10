import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/log_pattern.dart';

/// One output of the logging system: it receives every log record that
/// passes the logger levels and writes it somewhere.
///
/// The starter's outputs are appenders too: the console
/// ([ConsoleAppender]), the in-memory buffer (`LogBuffer`) and the log
/// file (`FileAppender`). Extend this class when records must also go
/// somewhere else, such as a crash reporter, a remote log service or a
/// database; implement [write], and set [threshold] to keep only the
/// important records. Declare it as a bean, or add it with
/// `LoggingSystem.addAppender`. An appender that throws does not stop the
/// others. For a service that takes records in batches, over the network,
/// extend `BatchLogAppender` instead.
///
/// ```dart
/// // Errors also go to the crash reporter, with their stack trace.
/// @Component()
/// class CrashReportAppender extends LogAppender {
///   CrashReportAppender(this.reporter)
///     : super(threshold: SpringLogLevel.error);
///
///   final CrashReporter reporter;
///
///   @override
///   void write(SpringLogRecord record) =>
///       reporter.log(record.message, record.error, record.stackTrace);
/// }
/// ```
///
/// Spring (Java): a Logback `Appender`, usually an `AppenderBase`
/// subclass declared in `logback-spring.xml`. Here it is a bean, or added
/// in code.
abstract class LogAppender {
  /// An appender that writes records of [threshold] and above (every
  /// level by default).
  LogAppender({this.threshold = SpringLogLevel.trace});

  /// The lowest level this appender writes, checked after the logger
  /// levels; [SpringLogLevel.off] writes nothing.
  ///
  /// The logger levels decide which records exist at all; the threshold
  /// lets one output keep fewer of them, such as a console that shows
  /// only warnings while the file gets everything. The starter sets it on
  /// its outputs from `logging.threshold.console`, `.file` and `.buffer`.
  /// It can be changed at any time.
  SpringLogLevel threshold;

  /// Called by the logging system for each record: passes it to [write]
  /// when it is at or above [threshold], and drops it otherwise.
  void append(SpringLogRecord record) {
    if (threshold != SpringLogLevel.off &&
        record.level.index >= threshold.index) {
      write(record);
    }
  }

  /// Writes [record] to this output. Implement it in a subclass; the
  /// record has already passed [threshold]. It runs synchronously on the
  /// logging call, so slow work (a network call) should be queued, as
  /// `BatchLogAppender` does.
  void write(SpringLogRecord record);

  /// Writes what the appender holds back, such as the lines of a file
  /// waiting for the end of the microtask; a `Future` when that takes
  /// time (a network call). Does nothing by default.
  /// `LoggingSystem.flush` calls it on every appender.
  FutureOr<void> flush() {}

  /// Releases what the appender holds, such as an open file, after
  /// writing what it holds back. Called by `LoggingSystem.removeAppender`
  /// and, for an appender bean, when its context closes; a returned
  /// `Future` is awaited by the context's `closeAsync()` for at most
  /// `logging.async.max-flush-time`. Does nothing by default.
  FutureOr<void> close() {}
}

/// The console output: formats each record with a [LogPattern] and
/// writes the text to the console of the platform ([output]), or to [out]
/// when it is set.
///
/// The logging system has one, `LoggingSystem.console`, set up from
/// `logging.pattern.console`, `logging.threshold.console`,
/// `logging.console.target` and `spring.output.ansi.enabled`;
/// applications rarely create another. The console of each platform
/// keeps the record's level where the platform has levels (logcat and
/// the system log of release builds, the browser's `console.warn`, ...);
/// see `PlatformConsole`. [out], when set, receives every line instead,
/// without its final line break: in Flutter, `debugPrint` keeps long
/// lines from being cut by the device log.
///
/// ```dart
/// // Flutter: before the application starts.
/// LoggingSystem.instance.console.out = debugPrint;
/// ```
///
/// Spring (Java): Logback's `ConsoleAppender`, which Spring Boot's default
/// configuration declares.
class ConsoleAppender extends LogAppender {
  /// A console appender writing with [pattern] to [output], the console of
  /// the platform by default (`PlatformConsole.current`), or to [out] when
  /// given. By default the pattern is Spring Boot's console pattern
  /// ([LogPattern.defaultConsolePattern]), with colours where [output]
  /// shows them (`PlatformConsole.supportsAnsi`), as
  /// `spring.output.ansi.enabled=detect` has it.
  ConsoleAppender({
    LogPattern? pattern,
    PlatformConsole? output,
    this.out,
    super.threshold,
  }) : pattern =
           pattern ??
           LogPattern(
             LogPattern.defaultConsolePattern,
             ansi: (output ?? PlatformConsole.current).supportsAnsi,
           ),
       output = output ?? PlatformConsole.current;

  /// How a record becomes a line; replace it to change the format at
  /// runtime.
  LogPattern pattern;

  /// The console the lines go to while [out] is `null`: standard output
  /// (or standard error, `logging.console.target=stderr`) on the Dart VM,
  /// the device log in Flutter, the browser's console on the web.
  PlatformConsole output;

  /// Receives each formatted record instead of [output], without the
  /// final line break; `null` (the default) writes to [output], with the
  /// record's level. With `logging.async.enabled` it is still called on
  /// the logging call where the log isolate writes the console (the
  /// function stays in its isolate).
  void Function(String line)? out;

  /// Whether every line of a record starts with [LogPattern.recordBar] in
  /// the level's colour (`logging.console.record-bar`), so a multi-line
  /// record reads as one. Off by default; the colour follows
  /// [LogPattern.ansi] of [pattern]. A line the terminal or the browser's
  /// console wraps itself is not marked.
  bool recordBar = false;

  @override
  void write(SpringLogRecord record) {
    final line = _line(record);
    final out = this.out;
    if (out == null) {
      output.write(line, record.level);
    } else {
      out(line);
    }
  }

  /// Writes [records], each at or above [threshold], in one write where
  /// the console can (standard output): what the log isolate of
  /// `logging.async.enabled` does with a batch.
  void writeAll(List<SpringLogRecord> records) {
    final lines = <String>[];
    final levels = <SpringLogLevel>[];
    for (final record in records) {
      if (threshold != SpringLogLevel.off &&
          record.level.index >= threshold.index) {
        lines.add(_line(record));
        levels.add(record.level);
      }
    }
    final out = this.out;
    if (out == null) {
      output.writeAll(lines, levels);
    } else {
      lines.forEach(out);
    }
  }

  String _line(SpringLogRecord record) {
    final line = pattern.formatLine(record);
    return recordBar
        ? LogPattern.withBar(line, record.level, ansi: pattern.ansi)
        : line;
  }

  /// Completes once the lines written have left the program, where the
  /// console buffers them (standard output).
  @override
  Future<void> flush() => output.flush();
}
