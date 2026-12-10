import 'dart:async';
import 'dart:convert';

import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_logging/src/appenders.dart';
import 'package:spring_boot_starter_logging/src/file_appender.dart';
import 'package:spring_boot_starter_logging/src/log_buffer.dart';
import 'package:spring_boot_starter_logging/src/log_pattern.dart';
import 'package:spring_boot_starter_logging/src/outputs/async_logging.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_output_settings.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_outputs.dart';
import 'package:spring_boot_starter_logging/src/outputs/log_outputs_factory.dart';
import 'package:spring_boot_starter_logging/src/properties/logging_properties.dart';
import 'package:spring_boot_starter_logging/src/properties/properties_beans.dart';

const _log = SpringLog('spring_boot_starter_logging');

/// Reads a size written in a property, such as
/// `logging.file.rolling-policy.max-file-size`, and returns it in bytes.
///
/// Accepts `10MB`, `512 KB`, `1GB`, `100B` or a plain number of bytes
/// (`1024`); the unit is case-insensitive. Units are binary, as in
/// Spring's `DataSize`: 1 KB is 1024 bytes. Throws a [FormatException]
/// for anything else, such as `10 megabytes` or `-1MB`.
///
/// ```dart
/// parseDataSize('10MB'); // 10485760
/// ```
int parseDataSize(String value) {
  final match = RegExp(
    r'^\s*(\d+)\s*(B|KB|MB|GB|TB)?\s*$',
    caseSensitive: false,
  ).firstMatch(value);
  if (match == null) {
    throw FormatException('Not a data size (e.g. 10MB)', value);
  }
  final unit = switch (match.group(2)?.toUpperCase()) {
    'KB' => 1024,
    'MB' => 1024 * 1024,
    'GB' => 1024 * 1024 * 1024,
    'TB' => 1024 * 1024 * 1024 * 1024,
    _ => 1,
  };
  return int.parse(match.group(1)!) * unit;
}

/// Where log records go once this starter is installed: it receives every
/// record written through `SpringLog` and sends it to the [console], the
/// in-memory [buffer], the log [file] and any appender you added.
///
/// `SpringLog` alone only prints plain lines. This class gives an
/// application Spring Boot's logging: formatted, coloured console lines, a
/// log file that rolls over, a buffer for an in-app log screen, and
/// logger levels that can change while the application runs. There is one
/// per process, [instance]. With Spring Boot, the starter configures it
/// from the `logging.*` properties and installs it as the context starts,
/// so most applications only write properties. Code uses it to change a
/// level at runtime, to add an output with [addAppender], or, in Flutter,
/// to set [fileDirectory] before the application starts. Without Spring
/// Boot, call [configure] and [install] yourself.
///
/// ```dart
/// // An admin action turns on debug lines for the checkout, no restart.
/// @Service()
/// class LogLevels {
///   LogLevels(this.logging); // the starter's `loggingSystem` bean
///
///   final LoggingSystem logging;
///
///   void debugCheckout() =>
///       logging.setLogLevel('neon.checkout', SpringLogLevel.debug);
/// }
/// ```
///
/// Spring Boot (Java):
/// ```java
/// LoggingSystem logging = LoggingSystem.get(classLoader);
/// logging.setLogLevel("neon.checkout", LogLevel.DEBUG);
/// ```
///
/// The properties it reads (`lib/resources/application.properties`); the
/// `logging.level.*` and `logging.group.*` ones are applied by
/// `spring_boot_dart` itself:
///
/// ```properties
/// logging.level.root=info                 # handled by spring_boot_dart
/// logging.level.neon.checkout=debug
/// logging.pattern.console=%d{HH:mm:ss} %-5p [%logger] %m%X%n%ex
/// logging.pattern.dateformat=yyyy-MM-dd HH:mm:ss.SSS
/// logging.pattern.level=%5p
/// logging.include-application-name=true   # [spring.application.name] in lines
/// logging.threshold.console=warn          # console: warnings only
/// spring.output.ansi.enabled=detect       # colours: detect (default)/always/never
/// logging.console.enabled=true
/// logging.console.record-bar=true       # ▌ before every line of a record
/// logging.buffer.enabled=true
/// logging.buffer.capacity=2000
/// logging.threshold.buffer=debug
/// logging.file.name=logs/shop.log         # or logging.file.path=logs (spring.log)
/// logging.pattern.file=%d %5p [%logger] %m%X%n%ex
/// logging.threshold.file=info
/// logging.file.rolling-policy.max-file-size=10MB   # shop.log.1, .2, ...
/// logging.file.rolling-policy.max-history=7        # rolled-over files kept
/// logging.file.rolling-policy.total-size-cap=0B    # total (0B: no limit)
/// logging.file.rolling-policy.clean-history-on-start=false
/// logging.async.enabled=true              # console and file off the caller
/// logging.async.queue-size=8192           # waiting records; 80%: drop < WARN
/// logging.async.max-in-memory-size=32MB   # waiting bytes; 80%: drop < WARN
/// logging.async.never-block=false         # full queue: WARN+ waits (false)
/// logging.async.max-flush-time=1s         # how long closing waits for them
/// logging.message.max-length=8192         # longer messages are cut
/// logging.enabled=false                   # leave SpringLog alone
/// ```
///
/// Relative file locations are resolved against [fileDirectory] when it is
/// set (for example the app's documents directory in Flutter), else
/// against the working directory. Files are not written on the web.
///
/// In a pool of isolates (the web server's `server.isolates.*`) each
/// isolate other than the first writes a file named after it, as its
/// lines name it (`%t`): `logs/shop-isolate-1.log`, `logs/shop-isolate-2.log`
/// next to the first isolate's `logs/shop.log`; with [asyncEnabled] the
/// one log isolate writes `logs/shop.log` for all of them.
///
/// With [asyncEnabled] (`logging.async.enabled`) the console and the file
/// are written later and in batches, off the logging call: by one log
/// isolate per process where `Isolate.spawn` exists, on the next turn of
/// the event loop elsewhere (a browser, an edge function). The buffer and
/// the appenders you add are still called on the logging call, and so is
/// a console the log isolate cannot make (`console.out`, a
/// `PlatformConsole` without `inAnotherIsolate`).
final class LoggingSystem {
  LoggingSystem._();

  /// The logging system of this process. There is only one because
  /// `SpringLog` is global; the starter's `loggingSystem` bean is this
  /// object.
  static final instance = LoggingSystem._();

  /// The console output. The starter sets its pattern, colours and
  /// threshold from `logging.pattern.console`,
  /// `spring.output.ansi.enabled` and `logging.threshold.console`; its
  /// lines go to the console of the platform (`PlatformConsole`):
  /// standard output on the Dart VM (`logging.console.target=stderr` for
  /// standard error), the device log in Flutter, with each record's level
  /// in a release build, the browser's console on the web; or to
  /// `console.out` when you set it.
  final console = ConsoleAppender();

  /// The last records in memory, for an in-app log screen; also the
  /// `logBuffer` bean. It keeps `logging.buffer.capacity` records, 1000 by
  /// default.
  final buffer = LogBuffer();

  final _appenders = <LogAppender>[];
  SpringLogHandler? _previous;
  FileAppender? _file;
  // The file as the last configure described it: opened here, or by the
  // asynchronous outputs.
  FileOutputSettings? _fileSettings;
  // Where each record goes, in order; made again when the outputs change.
  List<LogAppender> _targets = const [];
  // The asynchronous outputs, while they run, and what makes them: set
  // only by asyncEnabled, so a build that never turns them on has none of
  // their code.
  LogOutputs? _outputs;
  LogOutputsFactory? _outputsFactory;
  late final _outputsTarget = _OutputsAppender(this);
  late final _outputSource = _SystemOutputSource(this);
  // What closing waits for: appenders and outputs still writing.
  final _closing = <Future<void>>{};

  /// The directory a relative `logging.file.name` or `logging.file.path`
  /// is resolved against; `null` uses the working directory.
  ///
  /// Set it before the application starts, as it is read when the
  /// properties are applied. A Flutter app needs it, since its writable
  /// directory is only known at runtime:
  ///
  /// ```dart
  /// LoggingSystem.instance.fileDirectory =
  ///     (await getApplicationDocumentsDirectory()).path; // path_provider
  /// ```
  String? fileDirectory;

  /// The log file set up from `logging.file.*`, in an isolate of a pool
  /// other than the first the one named after it
  /// (`logs/shop-isolate-2.log` for `logs/shop.log`); `null` when no file
  /// is configured, on the web, when `logging.pattern.file` is empty, when
  /// the file cannot be opened, and while [asyncEnabled] has the log
  /// isolate write it.
  FileAppender? get file => _file;

  /// Whether [console] receives records. The starter sets it from
  /// `logging.console.enabled`, and to `false` when
  /// `logging.pattern.console` is empty.
  bool get consoleEnabled => _consoleEnabled;

  set consoleEnabled(bool enabled) {
    _consoleEnabled = enabled;
    _retarget();
  }

  bool _consoleEnabled = true;

  /// Whether [buffer] receives records (`logging.buffer.enabled`, `true`
  /// by default).
  bool get bufferEnabled => _bufferEnabled;

  set bufferEnabled(bool enabled) {
    _bufferEnabled = enabled;
    _retarget();
  }

  bool _bufferEnabled = true;

  /// The outputs that receive records now, in the order they get them:
  /// [console] and [buffer] when enabled, [file] when there is one, then
  /// the ones added with [addAppender] and the `LogAppender` beans. An
  /// unmodifiable snapshot.
  List<LogAppender> get appenders => List.unmodifiable([
    if (consoleEnabled) console,
    if (bufferEnabled) buffer,
    ?_file,
    ..._appenders,
  ]);

  /// Sends every record from now on to [appender] as well, after the
  /// built-in outputs. It stays until [removeAppender], also across
  /// [uninstall] and a new start. A `LogAppender` bean is added when it is
  /// created and removed when its context closes, without this call.
  void addAppender(LogAppender appender) {
    _appenders.add(appender);
    _retarget();
  }

  /// Stops sending records to [appender], an appender added with
  /// [addAppender] (or a `LogAppender` bean), and closes it. Returns
  /// `false`, and does nothing, when it was not added. An error closing it
  /// is logged, not thrown; a close that returns a `Future` (an appender
  /// writing its last batch) is awaited by the context's `closeAsync()`,
  /// for at most [asyncMaxFlushTime].
  bool removeAppender(LogAppender appender) {
    final removed = _appenders.remove(appender);
    if (removed) {
      _retarget();
      try {
        _wait(appender.close(), 'close the log appender $appender');
      } on Object catch (error) {
        _log.warning('Cannot close the log appender $appender: $error');
      }
    }
    return removed;
  }

  // Keeps [closing] until it completes, for flush and the context's close.
  void _wait(FutureOr<void> closing, String what) {
    if (closing is! Future<void>) {
      return;
    }
    late final Future<void> waiting;
    waiting = closing
        .then<void>(
          (_) {},
          onError: (Object error) => _log.warning('Cannot $what: $error'),
        )
        .whenComplete(() => _closing.remove(waiting));
    _closing.add(waiting);
  }

  /// Whether the console and the file are written later and in batches,
  /// off the logging call (`logging.async.enabled`, off by default).
  ///
  /// A burst of log lines then costs the caller only handing the records
  /// over: one log isolate per process formats them and writes the
  /// console and the file, with its roll-over, where `Isolate.spawn`
  /// exists (the Dart VM, a Flutter app on a phone or a desktop); on the
  /// web and in an edge function they are written on the next turn of the
  /// event loop. The isolates of a pool (`server.isolates.*` of the web
  /// starter) hand their records to the same log isolate, so the process
  /// has one writer of the file. The [buffer] and the appenders you add
  /// are still called on the logging call, and so is a console the log
  /// isolate cannot make again: `console.out`, or a `PlatformConsole` of
  /// yours without `inAnotherIsolate`.
  ///
  /// The queue has two ceilings, [asyncQueueSize] records and
  /// [asyncMaxInMemorySize] bytes. From 80% of either on, the records
  /// below WARN are dropped; a warning or an error that finds it full
  /// makes the caller wait until the outputs have written enough for it,
  /// as Logback's `AsyncAppender` does, so the lines stay whole and in
  /// order. While they write nothing for [asyncMaxFlushTime] (a console
  /// nobody reads), the caller goes on and the record is dropped, and so
  /// are the next ones until they write again; with [asyncNeverBlock] a
  /// full queue drops at once, as it does on the web and in an edge
  /// function, where nothing can wait. Every drop is counted, by level,
  /// and reported in one warning once less than 80% wait again:
  /// `Dropped 1205 log records (1200 INFO, 5 WARN) since ...`. Closing the
  /// context waits at most [asyncMaxFlushTime] for the records still
  /// waiting. `exit()`, a crash and a killed process may lose the last
  /// records: `await LoggingSystem.instance.flush()` before `exit()`.
  ///
  /// Set it before the application starts, or at any time: the outputs
  /// start when the system is installed, at once when it already is.
  /// Turning it off writes on the logging call again. With Spring Boot,
  /// `logging.async.enabled: true` in `application.yml` (or
  /// `application.properties`) without a profile puts the code into the
  /// build and turns it on; a build without it has none of this code.
  ///
  /// ```dart
  /// // Without Spring Boot: before the first line is logged.
  /// LoggingSystem.instance
  ///   ..asyncEnabled = true
  ///   ..install();
  /// ```
  bool get asyncEnabled => _outputsFactory != null;

  set asyncEnabled(bool enabled) {
    _outputsFactory = enabled ? createLogOutputs : null;
    _reconcile();
  }

  /// How many records may wait for the asynchronous outputs
  /// (`logging.async.queue-size`, 8192 by default); from 80% of it on,
  /// records below WARN are dropped (see [asyncEnabled]). Read when the
  /// outputs start or are configured.
  int asyncQueueSize = 8192;

  /// How many bytes the records waiting for the asynchronous outputs may
  /// be counted as (`logging.async.max-in-memory-size`, 32 MB by default),
  /// a record as 128 bytes and two a character of its message (and of its
  /// error, stack trace and fields once they are text); from 80% of it
  /// on, records below WARN are dropped (see [asyncEnabled]). Read when
  /// the outputs start or are configured.
  int asyncMaxInMemorySize = LogOutputSettings.defaultMaxInMemorySize;

  /// Whether a warning or an error that finds the queue of the
  /// asynchronous outputs full is dropped and counted
  /// (`logging.async.never-block`), instead of the caller waiting for room
  /// (`false`, the default; see [asyncEnabled]). Read when the outputs
  /// start or are configured.
  bool asyncNeverBlock = false;

  /// The most characters (UTF-16 code units) of a message that reach the
  /// outputs (`logging.message.max-length`, 8192 by default): a longer
  /// message is cut there, a surrogate pair kept whole, and ends with
  /// `...[cut N characters]`, N the characters left out. One record then
  /// cannot fill the queue, the [buffer] or the file. It must be
  /// positive. [configure] sets it from the property, as it does the
  /// `async*` settings: a value of your own goes after it.
  int get maxMessageLength => _maxMessageLength;

  set maxMessageLength(int length) {
    if (length < 1) {
      throw ArgumentError.value(length, 'maxMessageLength', 'must be positive');
    }
    _maxMessageLength = length;
  }

  int _maxMessageLength = 8192;

  /// How long closing the context waits for the records still waiting:
  /// those of the asynchronous outputs, the last batch of a
  /// `BatchLogAppender` (`logging.async.max-flush-time`, 1 second by
  /// default).
  Duration asyncMaxFlushTime = const Duration(seconds: 1);

  /// Writes what waits now: the asynchronous outputs, the batches of the
  /// `BatchLogAppender`s, the lines a file holds for the end of the
  /// microtask. Completes when all is written, or after
  /// [asyncMaxFlushTime]. Await it before `exit()`.
  Future<void> flush() async {
    final waiting = <Future<void>>[
      for (final appender in appenders)
        if (_flushOf(appender) case final Future<void> flushing) flushing,
      ?_outputs?.flush(asyncMaxFlushTime),
      ..._closing,
    ];
    if (waiting.isEmpty) {
      return;
    }
    await Future.wait(waiting).timeout(asyncMaxFlushTime, onTimeout: () => []);
  }

  static FutureOr<void> _flushOf(LogAppender appender) {
    try {
      return appender.flush();
    } on Object {
      return null;
    }
  }

  // Starts, configures or stops the asynchronous outputs and the file
  // after a change, then says where records go.
  // [openFile]: configure opens the file before the system is installed,
  // as it always did; other changes only while it is installed.
  void _reconcile({bool openFile = false}) {
    final factory = _outputsFactory;
    if (factory != null) {
      _closeFile();
      if (isInstalled) {
        final settings = _outputSettings();
        final outputs = _outputs;
        if (outputs == null) {
          _outputs = factory(settings, _outputSource);
        } else {
          outputs.configure(settings);
        }
      }
    } else {
      _stopOutputs();
      if (_file == null && (openFile || isInstalled)) {
        if (_fileToOpen() case final settings?) {
          _openFile(settings);
        }
      }
    }
    _retarget();
  }

  LogOutputSettings _outputSettings() => LogOutputSettings(
    file: _fileToOpen(),
    origin: logPatternOrigin,
    queueSize: asyncQueueSize,
    maxInMemorySize: asyncMaxInMemorySize,
    neverBlock: asyncNeverBlock,
    maxFlushTime: asyncMaxFlushTime,
  );

  void _stopOutputs() {
    final outputs = _outputs;
    _outputs = null;
    if (outputs != null) {
      _wait(
        outputs.close(asyncMaxFlushTime),
        'write the last log records',
      );
    }
  }

  void _retarget() {
    final outputs = _outputs != null;
    _targets = List.unmodifiable([
      if (outputs) _outputsTarget else if (consoleEnabled) console,
      if (bufferEnabled) buffer,
      if (!outputs) ?_file,
      ..._appenders,
    ]);
  }

  // The console the asynchronous outputs write: any console when they
  // write in this isolate (the event loop's); else one another isolate
  // can make again (the built-in consoles), not an `out` function or a
  // console that cannot be made there, which stay in this isolate.
  ConsoleAppender? get _asyncConsole {
    if (!consoleEnabled) {
      return null;
    }
    if (_outputs?.inThisIsolate ?? false) {
      return console;
    }
    return console.out == null && console.output.inAnotherIsolate != null
        ? console
        : null;
  }

  /// Whether this system is the `SpringLog.handler` now, so records come
  /// here.
  bool get isInstalled => _previous != null;

  /// Makes this system receive every `SpringLog` record by becoming the
  /// `SpringLog.handler`; the handler it replaces is kept for
  /// [uninstall]. Does nothing when already installed.
  ///
  /// The starter calls it when the context starts. Call it yourself only
  /// without Spring Boot, after [configure].
  void install() {
    if (_uninstallPending) {
      uninstall();
    }
    if (isInstalled) {
      return;
    }
    _previous = SpringLog.handler;
    SpringLog.handler = _dispatch;
    _reconcile();
  }

  /// Gives `SpringLog` back the handler it had before [install], and closes
  /// the log file. The starter calls it when the context closes. When some
  /// other code has replaced the handler in between, that handler stays.
  /// With [asyncEnabled], the records still waiting are written for at
  /// most [asyncMaxFlushTime], then the log isolate ends.
  void uninstall() {
    _uninstallPending = false;
    try {
      _closeFile();
      _stopOutputs();
    } finally {
      final previous = _previous;
      if (previous != null) {
        if (SpringLog.handler == _dispatch) {
          SpringLog.handler = previous;
        }
        _previous = null;
      }
      _retarget();
    }
  }

  bool _uninstallPending = false;

  // A failed start: like Logback after Spring Boot's cleanUp, records still
  // reach the appenders (and the file) while the failure is reported;
  // uninstalled once the current work is done, or by the next install.
  void _uninstallAfterFailure() {
    if (!isInstalled && _file == null && _outputs == null) {
      return;
    }
    _writeHereAfterFailure();
    _uninstallPending = true;
    Timer.run(() {
      if (_uninstallPending) {
        uninstall();
      }
    });
  }

  // The process may end with the failure (an error thrown out of main):
  // the console and the file are written here again, and the records not
  // handed to the asynchronous outputs yet, the report of the failure
  // among them, are written at once.
  void _writeHereAfterFailure() {
    final outputs = _outputs;
    if (outputs == null) {
      return;
    }
    // A console the log isolate could not make (an `out` function) wrote
    // its lines on the logging call already.
    final asyncConsole = _asyncConsole;
    final (:records, :replayed) = outputs.takeUnsent();
    _outputsFactory = null;
    _reconcile();
    final file = _file;
    if (file != null) {
      replayed.forEach(file.append);
    }
    for (final record in records) {
      asyncConsole?.append(record);
      file?.append(record);
    }
    file?.flush();
  }

  void _dispatch(SpringLogRecord record) {
    final kept = _withinMaxLength(record);
    for (final appender in _targets) {
      try {
        appender.append(kept);
      } on Object catch (_) {
        // One broken appender must not hide the record from the others.
      }
    }
  }

  // [record], its message cut at maxMessageLength.
  SpringLogRecord _withinMaxLength(SpringLogRecord record) {
    final message = record.message;
    if (message.length <= _maxMessageLength) {
      return record;
    }
    var end = _maxMessageLength;
    final last = message.codeUnitAt(end - 1);
    if (last >= 0xD800 && last <= 0xDBFF) {
      end--;
    }
    final left = message.length - end;
    return SpringLogRecord(
      record.level,
      record.loggerName,
      '${message.substring(0, end)}...[cut $left '
      'character${left == 1 ? '' : 's'}]',
      error: record.error,
      stackTrace: record.stackTrace,
      fields: record.fields,
      time: record.time,
      sequence: record.sequence,
    );
  }

  /// Sets up the outputs from the `logging.*` properties of [environment],
  /// the ones listed on this class. It does not [install] the system.
  ///
  /// The root level becomes `info`, Spring Boot's default, unless
  /// `logging.level` or `logging.level.root` (in any case) is set
  /// (`SpringLog` starts at `info` without this starter too). The console
  /// gets `logging.pattern.console` or Spring Boot's pattern
  /// ([LogPattern.defaultConsolePattern]). An open log file is closed and
  /// a new one is opened from the current `logging.file.*` values.
  ///
  /// The properties are bound like any `@ConfigurationProperties` class
  /// ([LoggingProperties]): a value that cannot be read (a level, a
  /// number, a size, an on/off value, `spring.output.ansi.enabled`) throws
  /// a [ConfigurationPropertiesBindException], and so do a pattern or a
  /// charset that is invalid (a [FormatException]). In an application that
  /// fails the start. A log file that cannot be opened (a read-only
  /// directory) does not: the error is logged and the application runs
  /// without the file, as with Logback.
  void configure(ConfigurableEnvironment environment) {
    if (_uninstallPending) {
      uninstall();
    }
    final logging = _bind(environment, LoggingProperties());
    if (!_rootLevelConfigured(environment, logging)) {
      SpringLog.level = SpringLogLevel.info;
    }
    final consolePattern =
        logging.pattern.console ?? LogPattern.defaultConsolePattern;
    // An empty pattern turns the console off, as Logback's appender does
    // not start without one.
    consoleEnabled =
        logging.console.enabled && consolePattern.trim().isNotEmpty;
    bufferEnabled = logging.buffer.enabled;
    final variables = _variables(environment, logging);
    String? lookup(String name) => environment.getProperty(name);
    _charset(logging.charset.console, 'logging.charset.console');
    // Before the colours: `detect` asks the console of the target.
    _consoleTarget(logging.console.target);
    console.pattern = LogPattern(
      consolePattern.trim().isEmpty ? '%m' : consolePattern,
      variables: variables,
      lookup: lookup,
      ansi: switch (_bind(environment, AnsiProperties()).enabled) {
        AnsiOutput.detect => console.output.supportsAnsi,
        AnsiOutput.always => true,
        AnsiOutput.never => false,
      },
    );
    console.recordBar = logging.console.recordBar;
    console.threshold = _level(
      logging.threshold.console,
      'logging.threshold.console',
    );
    buffer
      ..threshold = _level(logging.threshold.buffer, 'logging.threshold.buffer')
      ..capacity = logging.buffer.capacity;
    _configureFile(environment, logging, variables, lookup);
    final maxInMemorySize = logging.async.maxInMemorySize.toBytes();
    if (maxInMemorySize < 1) {
      throw ArgumentError(
        'logging.async.max-in-memory-size must be positive, not '
        '${logging.async.maxInMemorySize}',
      );
    }
    asyncQueueSize = logging.async.queueSize;
    asyncMaxInMemorySize = maxInMemorySize;
    asyncNeverBlock = logging.async.neverBlock;
    asyncMaxFlushTime = logging.async.maxFlushTime;
    maxMessageLength = logging.message.maxLength;
    _reconcile(openFile: true);
  }

  // The introspections of the classes `configure` binds: this starter's
  // and `spring.application.name` of Boot's.
  static final _introspector = Introspector(
    introspections: [
      ...loggingConfigBeans.introspections,
      ...bootPropertiesBeans.introspections,
    ],
  );

  // [properties] filled from [environment]: the binding of a bean, which
  // the context cannot do yet (this runs before the beans are created).
  static T _bind<T extends Object>(
    ConfigurableEnvironment environment,
    T properties,
  ) {
    final name = '${properties.runtimeType}';
    return ConfigurationPropertiesBinder(
          environment,
          _introspector,
        ).postProcessBeforeInitialization(
          properties,
          '${name[0].toLowerCase()}${name.substring(1)}',
        )
        as T;
  }

  // `logging.level.root` (in any case) or the scalar `logging.level`.
  static bool _rootLevelConfigured(
    ConfigurableEnvironment environment,
    LoggingProperties logging,
  ) =>
      logging.level.keys.any((name) => name.toLowerCase() == 'root') ||
      environment.getProperty('logging.level') != null;

  // The values of Spring Boot's logging system properties, as pattern
  // variables (`${LOG_LEVEL_PATTERN:-%5p}` in the default patterns).
  static Map<String, String> _variables(
    ConfigurableEnvironment environment,
    LoggingProperties logging,
  ) {
    final application = _bind(environment, ApplicationProperties());
    final group = _bind(environment, ApplicationGroupProperties());
    return {
      'LOG_LEVEL_PATTERN': ?_blankToNull(logging.pattern.level),
      'LOG_DATEFORMAT_PATTERN': ?_blankToNull(logging.pattern.dateformat),
      'LOG_EXCEPTION_CONVERSION_WORD': ?_blankToNull(
        logging.exceptionConversionWord,
      ),
      'LOG_CORRELATION_PATTERN': ?_blankToNull(logging.pattern.correlation),
      if (logging.includeApplicationName)
        'APPLICATION_NAME': ?_blankToNull(application.name),
      if (logging.includeApplicationGroup)
        'APPLICATION_GROUP': ?_blankToNull(group.group),
      'LOG_FILE': ?_blankToNull(logging.file.name),
      'LOG_PATH': ?_blankToNull(logging.file.path),
    };
  }

  // Whether logging.console.target chose the console's output, to tell it
  // from one the application set: only ours is put back.
  var _targetSet = false;

  // `logging.console.target`: `stdout` (the default, Logback's
  // `System.out`) or `stderr` (`System.err`). Logback's ConsoleAppender
  // has the setting; Spring Boot has no property for it. Where there is
  // no standard error (Flutter, the web) both are the platform's console.
  // A target replaces an `out` function the application set; no target
  // leaves it.
  void _consoleTarget(ConsoleTarget? target) {
    final stderr = switch (target) {
      null => null,
      ConsoleTarget.stdout || ConsoleTarget.systemOut => false,
      ConsoleTarget.stderr || ConsoleTarget.systemErr => true,
    };
    if (stderr == null) {
      if (_targetSet) {
        console.output = PlatformConsole.current;
      }
      _targetSet = false;
      return;
    }
    console
      ..out = null
      ..output = stderr
          ? PlatformConsole.standardError
          : PlatformConsole.current;
    _targetSet = true;
  }

  void _configureFile(
    ConfigurableEnvironment environment,
    LoggingProperties logging,
    Map<String, String> variables,
    String? Function(String name) lookup,
  ) {
    _closeFile();
    _fileSettings = null;
    final name = _blankToNull(logging.file.name);
    final directory = _blankToNull(logging.file.path);
    if (name == null && directory == null) {
      return;
    }
    if (!FileAppender.isSupported) {
      _log.warning(
        'logging.file.* is ignored: no file system on this platform',
      );
      return;
    }
    final path = _resolve(name ?? '${_trimSlash(directory!)}/spring.log');
    const policy = 'logging.file.rolling-policy';
    if (environment.containsProperty('$policy.file-name-pattern')) {
      _log.warning(
        '$policy.file-name-pattern is not supported (ignored): files roll '
        'over by size only, to <file>.1, <file>.2, ...',
      );
    }
    final filePattern = logging.pattern.file ?? LogPattern.defaultFilePattern;
    // An empty pattern: no file, as Logback's appender does not start.
    if (filePattern.trim().isEmpty) {
      return;
    }
    final pattern = _filePattern = LogPattern(
      filePattern,
      variables: variables,
      lookup: lookup,
    );
    final encoding = _fileEncoding =
        _charset(logging.charset.file, 'logging.charset.file') ?? utf8;
    final rolling = logging.file.rollingPolicy;
    final maxFileSize = rolling.maxFileSize.toBytes();
    final maxHistory = rolling.maxHistory;
    final totalSizeCap = rolling.totalSizeCap?.toBytes() ?? 0;
    if (maxFileSize < 0 || maxHistory < 0 || totalSizeCap < 0) {
      throw ArgumentError(
        'logging.file.rolling-policy.max-file-size, max-history and '
        'total-size-cap must not be negative',
      );
    }
    _fileSettings = FileOutputSettings(
      path: path,
      pattern: logPatternSource(pattern),
      encoding: encoding.name,
      maxFileSize: maxFileSize,
      maxHistory: maxHistory,
      totalSizeCap: totalSizeCap,
      cleanHistoryOnStart: rolling.cleanHistoryOnStart,
      threshold: _level(logging.threshold.file, 'logging.threshold.file'),
    );
    _cleanPending = true;
  }

  // Rolled-over files are deleted on the first opening after configure
  // only, not when the file is opened again (asyncEnabled turned off).
  var _cleanPending = false;

  FileOutputSettings? _fileToOpen() {
    final settings = _fileSettings;
    if (settings == null) {
      return null;
    }
    final clean = _cleanPending && settings.cleanHistoryOnStart;
    _cleanPending = false;
    return settings.cleaning(clean: clean);
  }

  // The pattern and the charset of the file opened here: the pattern
  // reads the environment as it formats (`%property`), which the
  // settings of the log isolate cannot.
  LogPattern? _filePattern;
  Encoding _fileEncoding = utf8;

  void _openFile(FileOutputSettings settings) {
    final path = _fileOfThisIsolate(settings.path);
    try {
      _file = FileAppender(
        path,
        pattern: _filePattern,
        encoding: _fileEncoding,
        maxFileSize: settings.maxFileSize,
        maxHistory: settings.maxHistory,
        totalSizeCap: settings.totalSizeCap,
        cleanHistoryOnStart: settings.cleanHistoryOnStart,
        threshold: settings.threshold,
      );
    } on Exception catch (error) {
      // The file system's error (the values were read above). Logback
      // reports that its file appender did not start, and the
      // application starts without the file.
      _log.error(
        'Cannot open the log file $path (logging goes on without it): $error',
      );
    }
  }

  // The file this isolate writes on the logging call: the configured one
  // in the application's first isolate, one named after the isolate in
  // the others of a pool (`shop-isolate-2.log` for `shop.log`). Each
  // rolls its file over on its own count of bytes, which holds only while
  // it is the one writer of the file. The log isolate of asyncEnabled
  // writes the configured file for all of them.
  static String _fileOfThisIsolate(String path) {
    final isolate = IsolateInfo.current;
    if (isolate.primary) {
      return path;
    }
    final name = path.lastIndexOf(RegExp(r'[/\\]')) + 1;
    final extension = path.lastIndexOf('.');
    return extension > name
        ? '${path.substring(0, extension)}-${isolate.name}'
              '${path.substring(extension)}'
        : '$path-${isolate.name}';
  }

  String _resolve(String location) {
    final base = fileDirectory;
    final absolute =
        location.startsWith('/') ||
        location.startsWith(r'\\') || // Windows UNC path
        RegExp(r'^[A-Za-z]:[\\/]').hasMatch(location); // C:\ or C:/
    return absolute || base == null
        ? location
        : '${_trimSlash(base)}/$location';
  }

  static String _trimSlash(String path) =>
      path.length > 1 && (path.endsWith('/') || path.endsWith(r'\'))
      ? path.substring(0, path.length - 1)
      : path;

  static String? _blankToNull(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();

  void _closeFile() {
    final file = _file;
    _file = null;
    try {
      file?.close();
    } on Object catch (error) {
      _log.warning('Cannot close the log file ${file?.path}: $error');
    }
  }

  // A threshold: a level name (`warn` and `fatal` too), or `false`, which
  // is YAML's `off`, like Boot's lenient enum conversion.
  static SpringLogLevel _level(String value, String key) {
    if (value.trim().isEmpty) {
      return SpringLogLevel.trace;
    }
    if (value.trim().toLowerCase() == 'false') {
      return SpringLogLevel.off;
    }
    return parseSpringLogLevel(value) ??
        (throw FormatException('$key: unknown level', value));
  }

  // `logging.charset.*`: an encoding Dart knows (UTF-8, ISO-8859-1,
  // US-ASCII and their IANA or Java aliases, `Charset.forName`), or a
  // failed start.
  static Encoding? _charset(String? raw, String key) {
    final value = _blankToNull(raw);
    if (value == null) {
      return null;
    }
    final name = value.trim().toLowerCase();
    return Encoding.getByName(name) ??
        _javaCharsetAliases[name] ??
        (throw FormatException(
          '$key: unsupported charset (use UTF-8, ISO-8859-1 or US-ASCII)',
          value,
        ));
  }

  // Java's aliases of the charsets Dart knows, missing from the IANA names
  // `Encoding.getByName` takes.
  static const Map<String, Encoding> _javaCharsetAliases = {
    'utf8': utf8,
    'unicode-1-1-utf-8': utf8,
    'iso8859_1': latin1,
    'iso8859-1': latin1,
    'iso_8859_1': latin1,
    '8859_1': latin1,
    '819': latin1,
    'ibm-819': latin1,
    'ascii7': ascii,
    '646': ascii,
    'default': ascii,
  };

  // Records logged before this system took over (Spring Boot's
  // DeferredLogs): to every appender but the console, as the handler of
  // the time has shown them already.
  void _replay(List<SpringLogRecord> deferred) {
    final records = [for (final record in deferred) _withinMaxLength(record)];
    for (final record in records) {
      for (final appender in _targets) {
        if (identical(appender, console) ||
            identical(appender, _outputsTarget)) {
          continue;
        }
        try {
          appender.append(record);
        } on Object catch (_) {
          // As in _dispatch.
        }
      }
    }
    // The file of the asynchronous outputs, not their console.
    _outputs?.replay(records);
  }

  // Uninstalls, and gives what closing waits for: the records still
  // waiting, for at most asyncMaxFlushTime; null when nothing waits.
  FutureOr<void> _shutdown() {
    uninstall();
    if (_closing.isEmpty) {
      return null;
    }
    return Future.wait(
      _closing.toList(),
    ).timeout(asyncMaxFlushTime, onTimeout: () => const []).then((_) {});
  }

  /// The name that means the root logger in [setLogLevel] and [levelOf],
  /// matched in any case, as Spring Boot's
  /// `LoggingSystem.ROOT_LOGGER_NAME`.
  static const rootLoggerName = 'ROOT';

  static bool _isRoot(String? logger) =>
      logger == null ||
      logger.isEmpty ||
      logger.toUpperCase() == rootLoggerName;

  /// The level of every logger that has none of its own nor an ancestor
  /// with one (`logging.level.root`); setting it takes effect at once.
  SpringLogLevel get rootLevel => SpringLog.level;

  set rootLevel(SpringLogLevel level) => SpringLog.level = level;

  /// Changes the level of [loggerName] and its descendants while the
  /// application runs, as `logging.level.<name>` does at startup.
  ///
  /// `neon` also applies to `neon.checkout`, unless that logger has a level
  /// of its own. A `null` [level] removes the logger's own level, so it
  /// inherits again. `ROOT` (in any case), an empty name or `null` is the
  /// root logger; it needs a level, otherwise an [ArgumentError] is
  /// thrown.
  ///
  /// ```dart
  /// // Look into one part of the application, keep the rest quiet.
  /// logging.setLogLevel('neon.checkout', SpringLogLevel.debug);
  /// logging.setLogLevel('ROOT', SpringLogLevel.warning);
  /// ```
  void setLogLevel(String? loggerName, SpringLogLevel? level) {
    if (_isRoot(loggerName)) {
      if (level == null) {
        throw ArgumentError.value(
          level,
          'level',
          'The root logger needs a level',
        );
      }
      SpringLog.level = level;
      return;
    }
    SpringLog.setLevel(loggerName!, level);
  }

  /// The level that applies to [logger]: its own, else that of its
  /// nearest ancestor with one, else the root level. `ROOT` (in any case)
  /// gives the root level.
  SpringLogLevel levelOf(String logger) =>
      _isRoot(logger) ? SpringLog.level : SpringLog.levelOf(logger);

  /// The levels set for single loggers, by logger name, from
  /// `logging.level.*` and [setLogLevel]; the root level is not in it.
  Map<String, SpringLogLevel> get loggerLevels => SpringLog.configuredLevels;

  @override
  String toString() => 'LoggingSystem(installed: $isInstalled)';
}

/// The bean that ties the [LoggingSystem] to the life of an application
/// context. Applications never use it; the starter registers it.
///
/// It configures and installs the logging system as soon as the context
/// starts processing its beans (it is a `BeanFactoryPostProcessor`, so this
/// happens before any application bean exists), and uninstalls it when the
/// context closes. Lines logged earlier in the start, which Spring Boot
/// holds as `DeferredLogs`, are then written to the file, the buffer and
/// the added appenders; the console has shown them already. When the
/// start fails, the system stays installed until the failure has been
/// logged, so the report reaches the log file too; the asynchronous
/// outputs give way to writing on the logging call first, as the process
/// may end with the failure. Closing the context waits for the records
/// still waiting (`closeAsync()`), for at most
/// `logging.async.max-flush-time`.
final class LoggingSystemInitializer
    implements
        BeanFactoryPostProcessor,
        PriorityOrdered,
        DisposableBean,
        ApplicationContextAware {
  /// An initializer that configures [system] ([LoggingSystem.instance] by
  /// default) from [environment].
  LoggingSystemInitializer(this.environment, [LoggingSystem? system])
    : system = system ?? LoggingSystem.instance;

  /// Where the `logging.*` properties are read.
  final ConfigurableEnvironment environment;

  /// The logging system it configures and installs.
  final LoggingSystem system;

  @override
  int get order => Ordered.highestPrecedence;

  ApplicationContext? _context;
  bool _closing = false;
  // Whether this context's `logging.async.enabled` turned the outputs on,
  // so its close turns them off again.
  bool _asyncByContext = false;

  @override
  void setApplicationContext(ApplicationContext applicationContext) =>
      _context = applicationContext;

  @override
  void postProcessBeanFactory(ConfigurableListableBeanFactory beanFactory) {
    _enableAsync(beanFactory);
    system
      ..configure(environment)
      ..install();
    if (beanFactory.containsBean(DeferredLogs.beanName)) {
      final deferred = beanFactory.getBeanByName(DeferredLogs.beanName);
      if (deferred is DeferredLogs) {
        system._replay(deferred.switchOver());
      }
    }
    if (_context case final ConfigurableApplicationContext context) {
      context.addApplicationListener(_ContextListener(this));
    }
  }

  // `logging.async.enabled`: the bean of its module turns the outputs on.
  // A build without the module has none of their code, so the property
  // set only where the build does not read it does nothing: said once.
  void _enableAsync(ConfigurableListableBeanFactory beanFactory) {
    if (beanFactory.containsBean(AsyncLogging.beanName)) {
      final asyncLogging = beanFactory.getBeanByName(AsyncLogging.beanName);
      if (asyncLogging is AsyncLogging) {
        _asyncByContext = !system.asyncEnabled;
        asyncLogging.enable(system);
        return;
      }
    }
    final enabled = environment.getProperty('logging.async.enabled');
    if (enabled?.trim().toLowerCase() == 'true' && !system.asyncEnabled) {
      _log.warning(
        'logging.async.enabled is true, but this build has no asynchronous '
        'logging: set logging.async.enabled: true in application.yml (or '
        'application.properties) without a profile and run build_runner '
        'again, or set LoggingSystem.instance.asyncEnabled in code',
      );
    }
  }

  @override
  FutureOr<void> destroy() {
    // Destroyed without ContextClosedEvent: the refresh failed, and Spring
    // Boot is about to report it.
    if (_context != null && !_closing) {
      system._uninstallAfterFailure();
      _turnAsyncOff();
      return null;
    }
    final closing = system._shutdown();
    _turnAsyncOff();
    return closing;
  }

  void _turnAsyncOff() {
    if (_asyncByContext) {
      _asyncByContext = false;
      system._outputsFactory = null;
    }
  }
}

final class _ContextListener implements GenericApplicationListener {
  _ContextListener(this.initializer);

  final LoggingSystemInitializer initializer;

  @override
  bool supportsEvent(Object event) =>
      event is ContextClosedEvent || event is ApplicationFailedEvent;

  @override
  void onApplicationEvent(Object event) {
    if (event is ApplicationFailedEvent) {
      // Before Spring Boot logs the report: the process may end with it.
      initializer.system._writeHereAfterFailure();
    } else {
      initializer._closing = true;
    }
  }
}

// The console and the file of the asynchronous outputs, in the place
// they have among the appenders: a record either keeps goes to the
// outputs. A console they cannot write (an `out` function, for outputs in
// another isolate) stays on the logging call.
final class _OutputsAppender extends LogAppender {
  _OutputsAppender(this.system);

  final LoggingSystem system;

  @override
  void append(SpringLogRecord record) {
    final outputs = system._outputs;
    if (outputs == null) {
      return;
    }
    final level = record.level.index;
    var wanted = false;
    final console = system.console;
    if (system.consoleEnabled &&
        console.threshold != SpringLogLevel.off &&
        level >= console.threshold.index) {
      if (system._asyncConsole == null) {
        console.write(record);
      } else {
        wanted = true;
      }
    }
    if (!wanted) {
      final file = system._fileSettings;
      wanted =
          file != null &&
          file.threshold != SpringLogLevel.off &&
          level >= file.threshold.index;
    }
    if (wanted) {
      outputs.add(record);
    }
  }

  @override
  void write(SpringLogRecord record) {}
}

final class _SystemOutputSource implements LogOutputSource {
  _SystemOutputSource(this.system);

  final LoggingSystem system;

  @override
  ConsoleAppender? get asyncConsole => system._asyncConsole;
}
