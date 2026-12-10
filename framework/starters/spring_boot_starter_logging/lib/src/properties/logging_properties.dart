import 'package:spring_boot_dart/spring_boot_dart.dart';

// The `logging.*` settings. `LoggingSystem.configure` binds these classes
// from the environment (the system is set up before any application bean
// exists), and the editor metadata (`spring_gen/spring_metadata.json`) is
// generated from the same classes, so the description and the reading
// cannot drift apart.

// The levels a property takes: the names of `SpringLogLevel`, and the
// aliases `warn` and `fatal`, which an enum field could not accept.
const _levels = [
  'trace',
  'debug',
  'info',
  'warn',
  'warning',
  'error',
  'fatal',
  'off',
];

/// Where the console writes on the Dart VM.
enum ConsoleTarget {
  /// Standard output.
  stdout,

  /// Standard error.
  stderr,

  /// Logback's name for standard output (`System.out`), the same as
  /// `stdout`.
  systemOut,

  /// Logback's name for standard error (`System.err`), the same as
  /// `stderr`.
  systemErr,
}

/// Whether the console output uses ANSI colours.
enum AnsiOutput {
  /// Colours where the console shows them: a terminal on the Dart VM (not
  /// a file or a pipe), the device log of a Flutter debug or profile build
  /// (not on iOS), a browser's developer tools. The default.
  detect,

  /// Always colours, also where the console shows the codes as text (a
  /// file, a pipe, a Flutter app's log on iOS, an edge function's log).
  always,

  /// Never colours.
  never,
}

/// The `logging.*` settings.
@ConfigurationProperties('logging')
class LoggingProperties {
  /// Whether the starter installs the logging system; false leaves
  /// `SpringLog` with its plain output.
  bool enabled = true;

  /// The level of the logger named by the key, for example
  /// `logging.level.neon.checkout=debug`. `root` is the level of every
  /// logger without a level of its own or of an ancestor (`info` when not
  /// set). Also `warn` and `fatal`; `false` (YAML's `off`) is `off`.
  @PropertyValues(_levels)
  Map<String, String> level = {};

  /// A name for several loggers, usable in `logging.level.<group>`.
  Map<String, List<String>> group = {};

  /// How exceptions are printed.
  @RawValue()
  String exceptionConversionWord = '%wEx';

  /// Puts `[spring.application.group]` into the default patterns.
  bool includeApplicationGroup = true;

  /// Puts `[spring.application.name]` into the default patterns.
  bool includeApplicationName = true;

  /// The line formats.
  LoggingPatternProperties pattern = LoggingPatternProperties();

  /// The lowest level each output keeps.
  LoggingThresholdProperties threshold = LoggingThresholdProperties();

  /// The console output.
  LoggingConsoleProperties console = LoggingConsoleProperties();

  /// The in-memory buffer (the `logBuffer` bean).
  LoggingBufferProperties buffer = LoggingBufferProperties();

  /// The log file.
  LoggingFileProperties file = LoggingFileProperties();

  /// The character sets of the outputs.
  LoggingCharsetProperties charset = LoggingCharsetProperties();

  /// The console and the file written off the logging call.
  LoggingAsyncProperties async = LoggingAsyncProperties();

  /// The messages of the records.
  LoggingMessageProperties message = LoggingMessageProperties();
}

/// `logging.async.*`.
class LoggingAsyncProperties {
  /// Writes the console and the file later and in batches, off the
  /// logging call: in one log isolate per process, or on the next turn of
  /// the event loop on the web. Read by the build too: without it set to
  /// true in application.yml or application.properties (no profile) the
  /// code is not in the application.
  bool enabled = false;

  /// How many records may wait to be written; from 80% of it on, records
  /// below WARN are dropped and counted, and at it a warning or an error
  /// waits for room (or is dropped, with never-block).
  @Range(1, 10000000)
  int queueSize = 8192;

  /// How many bytes the waiting records may take, each counted as 128
  /// plus two a character of its message (and of its error, stack trace
  /// and fields once they are text); from 80% of it on, records below WARN
  /// are dropped and counted, and at it a warning or an error waits for
  /// room (or is dropped, with never-block).
  DataSize maxInMemorySize = DataSize.ofMegabytes(32);

  /// Drops a warning or an error that finds the queue full, and counts
  /// it, instead of making the caller wait until the console and the file
  /// have taken enough records (at most max-flush-time while they take
  /// none). The drops are reported in one warning once there is room.
  bool neverBlock = false;

  /// How long closing the context waits for the records still waiting,
  /// and how long a caller waits at a full queue while the console and
  /// the file take no records.
  Duration maxFlushTime = const Duration(seconds: 1);
}

/// `logging.message.*`.
class LoggingMessageProperties {
  /// The most characters (UTF-16 code units) of a message that reach the
  /// outputs; a longer message is cut there and ends with
  /// `...[cut N characters]`.
  @Range(1, 1073741824)
  int maxLength = 8192;
}

/// `logging.pattern.*`.
class LoggingPatternProperties {
  /// The line format of the console. `${...}` stays as written: the
  /// pattern resolves it itself.
  @RawValue()
  String? console;

  /// The line format of the log file; empty switches the file off.
  @RawValue()
  String? file;

  /// The format of the level in a line.
  @RawValue()
  String level = '%5p';

  /// The correlation column. Default: empty.
  @RawValue()
  String? correlation;

  /// The format of `%d` in the default patterns (times are UTC).
  @RawValue()
  String dateformat = "yyyy-MM-dd'T'HH:mm:ss.SSSXXX";
}

/// `logging.threshold.*`.
class LoggingThresholdProperties {
  /// The lowest level the console shows.
  @PropertyValues(_levels)
  String console = 'trace';

  /// The lowest level the in-memory buffer keeps.
  @PropertyValues(_levels)
  String buffer = 'trace';

  /// The lowest level the log file keeps.
  @PropertyValues(_levels)
  String file = 'trace';
}

/// `logging.console.*`.
class LoggingConsoleProperties {
  /// The console output.
  bool enabled = true;

  /// Where the console writes on the Dart VM. Default: `stdout`; not
  /// setting it leaves the output an application set itself (Flutter's
  /// `debugPrint`).
  ConsoleTarget? target;

  /// Starts every line of a record with a bar (`▌`) in the level's
  /// colour, so a multi-line record (a stack trace) reads as one. Lines
  /// the terminal wraps itself are not marked.
  bool recordBar = false;
}

/// `logging.buffer.*`.
class LoggingBufferProperties {
  /// Whether the in-memory buffer (the `logBuffer` bean) receives records.
  bool enabled = true;

  /// How many records the in-memory buffer keeps.
  @Range(1, 1000000)
  int capacity = 1000;
}

/// `logging.file.*`.
class LoggingFileProperties {
  /// The log file; a relative path is resolved against
  /// `LoggingSystem.fileDirectory`.
  String? name;

  /// A directory; the file is `spring.log` in it.
  String? path;

  /// When and how the file rolls over.
  LoggingRollingPolicyProperties rollingPolicy =
      LoggingRollingPolicyProperties();
}

/// `logging.file.rolling-policy.*`.
class LoggingRollingPolicyProperties {
  /// Deletes the rolled files when the application starts.
  bool cleanHistoryOnStart = false;

  /// The size at which the file rolls over to `.1`, `.2`, ….
  DataSize maxFileSize = DataSize.ofMegabytes(10);

  /// How many rolled files are kept.
  int maxHistory = 7;

  /// The largest total size of the rolled files. Default: 0B (no limit).
  DataSize? totalSizeCap;
}

/// `logging.charset.*`.
class LoggingCharsetProperties {
  /// The character set of the console.
  String? console;

  /// The character set of the log file.
  String? file;
}

/// The application's group, which the default patterns show:
/// `spring.application.group`.
@ConfigurationProperties('spring.application')
class ApplicationGroupProperties {
  /// The application's group, shown in the default log patterns when
  /// `logging.include-application-group` is true.
  String? group;
}

/// The console colours: `spring.output.ansi.*`.
@ConfigurationProperties('spring.output.ansi')
class AnsiProperties {
  /// Colours on the console: `%clr`, or the time, level and logger of a
  /// pattern without colours. Default: `detect`, colours only where the
  /// console shows them.
  AnsiOutput enabled = AnsiOutput.detect;
}
