# spring_boot_starter_logging

> **No backward compatibility before 1.0.** Any release may rename or
> change APIs, properties and behaviour; the breaking changes are listed
> in each package's CHANGELOG.

**Documentation:** [farum-azula.org/components/spring-boot-starter-logging](https://farum-azula.org/components/spring-boot-starter-logging)

Logging for [`spring_boot_dart`](https://pub.dev/packages/spring_boot_dart)
applications: formatted console lines on the console of each platform
(standard output, logcat and the system log of a release build, the
browser's console), log files that roll over, an in-memory list of recent
records for an in-app log screen, outputs of your own (one record at a
time, or in batches to a table or a remote service), and logger levels you
set in properties or change while the application runs. When a slow
console or disk must not hold up the code that logs, one log isolate
writes the console and the file instead (`logging.async.enabled`).

`SpringLog`, the logger of `spring_core_dart`, alone prints plain lines
at `info` and above. Add this starter and its lines come out in Spring
Boot's format, at Spring Boot's default level (`info`),
configured by the same `logging.*` properties a Spring Boot application
uses. No code is needed: the generator finds the starter, and a
`LoggingSystem` is installed behind `SpringLog` when the application
starts.

Every application that logs wants it; the other starters (web,
RestClient, WebSocket, scheduling, cache) bring it along. It is the Dart counterpart
of `spring-boot-starter-logging`, with Logback's pattern syntax.

## Install

```yaml
dependencies:
  spring_boot_starter_logging: ^0.11.2
```

## A first log line

`@Log()` on a class gives it a `log` getter. The generator writes the
getter into the `spring_gen/log.spring.dart` of the directory that holds
the class (`lib/spring_gen/log.spring.dart` for a class of `lib/`,
whatever scans it), so import that file:

```dart
// lib/checkout.dart
import 'package:neon/spring_gen/log.spring.dart'; // the loggers of lib/
import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

@Service()
@Log(topic: 'neon.checkout') // the logger's name; without topic: <package>.<Class>
class Checkout {
  // The order goes along as a field: searchable, and printed after the message.
  void pay(int order, double amount) =>
      log.info('paid $amount', fields: {'order': order});

  // Static code reads the same logger as a constant of the generated class.
  static void audit() => CheckoutLog.log.info('audited');
}
```

A class of `bin/` gets its logger in `bin/spring_gen/log.spring.dart`,
which `bin/main.dart` imports as `import 'spring_gen/log.spring.dart';`.

The console line, in Spring Boot's format (with
`spring.application.name=shop`):

```text
2026-10-23T23:08:01.580+02:00  INFO 4711 --- [shop] [           main] neon.checkout                            : paid 12.5 {order=1}
```

Lombok's `@Slf4j(topic = "neon.checkout")` is the Java counterpart of
`@Log(topic: 'neon.checkout')`. Without the annotation (a script, a
top-level function, a library that keeps one logger for all its code),
create the logger yourself: `const log = SpringLog('neon.checkout');`.

*In the guides:* [server, 11. Logging](https://github.com/farum-azula/spring_core_dart/tree/main/example/server_guide#11-logging), [app, 10. Logging](https://github.com/farum-azula/spring_core_dart/tree/main/example/flutter_guide#10-logging).

## Properties

Everything is set with Spring Boot's `logging.*` properties. The
`logging.level.*` and `logging.group.*` ones are applied by
`spring_boot_dart` itself; the starter reads the rest.

```properties
# Levels: which records exist at all.
logging.level.root=info                  # Boot's default with this starter (ROOT in any case)
logging.level.neon.checkout=debug        # a logger and its descendants
logging.group.payments=neon.card,neon.cash
logging.level.payments=trace             # every logger of the group

# The console.
logging.pattern.console=%d{HH:mm:ss.SSS} %5p [%logger{20}] %m%X%n%ex   # default: Boot's
logging.pattern.dateformat=yyyy-MM-dd'T'HH:mm:ss.SSSXXX  # the %d of the default patterns
logging.pattern.level=%5p                # the level of the default patterns
logging.pattern.correlation=             # after [thread] in the default patterns
logging.exception-conversion-word=%wEx   # the error of the default patterns
logging.include-application-name=true    # [spring.application.name] in the default patterns
logging.include-application-group=true   # [spring.application.group]
spring.output.ansi.enabled=always        # console colours: always (default), detect, never
logging.threshold.console=warn           # console: warnings and errors only
logging.console.enabled=true
logging.console.target=stderr            # stdout (default), stderr
logging.console.record-bar=true          # ▌ in the level's colour before every line of a record (default false)

# The in-memory buffer (see "A log screen").
logging.buffer.enabled=true
logging.buffer.capacity=1000
logging.threshold.buffer=debug

# A log file (see "Log files").
logging.file.name=logs/shop.log          # or logging.file.path=logs: logs/spring.log
logging.pattern.file=%d %5p [%logger] %m%X%n%ex   # default: Boot's
logging.threshold.file=info
logging.charset.file=UTF-8               # also ISO-8859-1, US-ASCII
logging.file.rolling-policy.max-file-size=10MB  # then roll over into shop.log.1, .2, ...
logging.file.rolling-policy.max-history=7       # rolled-over files kept; 0: all
logging.file.rolling-policy.total-size-cap=0B   # their total size; 0B: no limit
logging.file.rolling-policy.clean-history-on-start=false

# The console and the file off the logging call (see "Writing off the logging call").
logging.async.enabled=true               # default false; read by the build too
logging.async.queue-size=8192            # records waiting; from 80% on, those below WARN are dropped
logging.async.max-flush-time=1s          # how long closing waits for them

logging.enabled=false                    # turn the starter off
```

- A level property applies to the logger and every logger below it:
  `neon` covers `neon.checkout`, unless that one has a level of its own.
  An environment variable works too:
  `LOGGING_LEVEL_NEON_CHECKOUT=debug dart run bin/main.dart`.
- The **thresholds** let one output keep fewer records than the levels
  allow, such as a console that shows only warnings while the file gets
  everything. Levels are `trace`, `debug`, `info`, `warn`, `error`, `off`
  in any case.
- `spring.output.ansi.enabled` is `always` by default, except where the
  console shows the codes as text (iOS, the native logs of a release
  build, an edge function's log): there the default is `never`. `detect`
  colours only a terminal on standard output, a Flutter debug or profile
  build (not on iOS) and a browser's console. See
  [The console on each platform](#the-console-on-each-platform).
- `logging.console.record-bar=true` starts every line of a console record
  with `▌` and a space, coloured by level as the level column is (errors
  red, warnings yellow, the others green; plain without colours), so a
  stack trace or a multi-line message reads as one record:

  ```text
  ▌ 2026-03-07T09:05:02.042Z ERROR 4711 --- [main] n.checkout.Payments : payment failed
  ▌ StateError: timeout
  ▌ #0 pay (checkout.dart:1)
  ```

  The bar is added after `logging.pattern.console`, so any pattern works
  with it. It marks the line breaks in the text: a long line that the
  terminal wraps itself continues without a bar. Only the console has it
  (not the file or the buffer), and only with this starter: core's
  `printLogHandler` stays plain.
- The on/off properties take `true` / `false` in any case, and also
  `on` / `off`, `yes` / `no`, `1` / `0`; other values fail the start. For
  `logging.enabled`, only `false` turns the starter off: as with Spring
  Boot's `@ConditionalOnProperty`, `off`, `no` or `0` leave it on.
- A value the starter cannot read (a pattern, a level, a number, a size, a
  charset) fails the start rather than logging badly.
- The names from before Spring Boot 2.4 (`logging.file.max-size`,
  `logging.file.max-history`, `logging.file.total-size-cap`,
  `logging.file.clean-history-on-start`), which Spring Boot no longer
  reads either, stop the start (`APPLICATION FAILED TO START`) and the
  report names the current one, as for the other renamed keys
  ([docs/configuration.md](../../../docs/configuration.md#renamed-properties)).

## Patterns

`logging.pattern.console` and `logging.pattern.file` describe a log line.
The syntax is Logback's `PatternLayout` with Spring Boot's converters, so
the patterns of a Spring Boot application work here as they are. In code
the class is `LogPattern`.

| Conversion | Output |
|---|---|
| `%d`, `%date{pattern[, UTC]}` | the time; Java pattern letters (`yyyy-MM-dd'T'HH:mm:ss.SSSXXX`, `EEE`, `MMM`, `a`, ...), or `ISO8601` (the default: `yyyy-MM-dd HH:mm:ss,SSS`) |
| `%p`, `%le`, `%level` | `TRACE DEBUG INFO WARN ERROR` |
| `%c`, `%lo`, `%logger{n}` | the logger name, shortened as Logback does (`%logger{15}`: `n.c.Payments`; `{0}`: the last segment) |
| `%m`, `%msg`, `%message` | the message |
| `%t`, `%thread` | the isolate name (`main`) |
| `%X{key}`, `%X{key:-default}`, `%X` | one field; `%X` alone gives all fields as ` {k=v, ...}` |
| `%ex`, `%exception`, `%throwable{short\|full\|n}`, `%xEx`, `%rEx` | the error and its stack trace |
| `%wEx` | the same, between line breaks (Spring Boot) |
| `%nopex` | no error output |
| `%clr(...){color}` | colours its content (Spring Boot): `faint`, `red`, `green`, `yellow`, `blue`, `magenta`, `cyan`, `black`, `white`, `bright_*`; without a colour, by level |
| `%esb(...){VAR}` | `[value] ` of its content or of a variable, nothing when empty (Spring Boot) |
| `%red(...)`, `%boldRed(...)`, `%gray(...)`, ..., `%highlight(...)` | Logback's colours, always ANSI: `black red green yellow blue magenta cyan white gray` and `bold...`; `%highlight` by level |
| `%replace(...){regex, replacement}` | its content with every match replaced (`$1` for groups) |
| `%kvp{DOUBLE\|SINGLE\|NONE}` | the fields as `key="value"` pairs |
| `%prefix(...)` | each conversion inside as `name=value` (`level=INFO`) |
| `%property{key}` | a variable or property (`null` when there is none) |
| `%(...)` | groups content for a format modifier |
| `%r`, `%relative` | milliseconds since logging started |
| `%seq` | the record's sequence number |
| `%n`, `%%`, `\%`, `\(`, `\)` | a line break, `%`, `(`, `)` |

Format modifiers work as in Logback: `%5p` pads on the left, `%-5p` on
the right, `%.10c` keeps the last 10 characters, `%.-10c` the first 10,
and `%-40.40logger{39}` combines them.

`${NAME}` and `${NAME:-default}` are replaced before the pattern is read:
first Spring Boot's logging variables (`PID`, `APPLICATION_NAME`,
`LOG_DATEFORMAT_PATTERN`, `LOG_LEVEL_PATTERN`, ...), then properties
(`${spring.application.name}`). So `${PID}` and
`${LOG_LEVEL_PATTERN:-%5p}` work as in Spring Boot.

As in Logback, a pattern without an error conversion still prints the
error, on the lines after the record. Anything the parser cannot read (an
unknown word, an unclosed `(`, an unknown colour, date letter or
variable) fails the start.

## The console on each platform

The console lines go to the console of the platform the code runs on,
with each record's level where the platform keeps levels. Core's
`printLogHandler` (the output of `SpringLog` without this starter) writes
to the same place, in any isolate:

| Where | The lines go to | The record's level | Colours by default |
|---|---|---|---|
| Dart VM, `dart compile exe` | standard output (`logging.console.target=stderr`: standard error) | no | yes |
| Flutter debug and profile builds | `print`: `flutter run`, the IDE's console | no | yes, not on iOS |
| Flutter release build, Android | logcat, through liblog's `__android_log_write`, tag `flutter` | `VERBOSE`, `DEBUG`, `INFO`, `WARN`, `ERROR` | no |
| Flutter release build, iOS and macOS | the unified system log, through `syslog` | trace and debug as Info, the rest as Default | no |
| Flutter release build, Windows and Linux | `print` | no | yes |
| Web page | `console.debug`, `console.info`, `console.warn`, `console.error` | yes: the DevTools filter | as CSS (`%c`) |
| Edge function (JavaScript or WebAssembly outside a page) | `console.*` by level | yes | no |

- The native logs need no plugin: liblog and libSystem are in every app,
  and `dart:ffi` calls them. A record longer than one entry (about 4 KB
  in logcat, 1 KB in the system log) is cut at line breaks.
- The unified log of iOS and macOS has no type for errors through
  `syslog` (its Error and Fault types need `os_log`, a C macro): warnings
  and errors are of the Default type, shown and kept by default; trace and
  debug records are of the Info type, shown with "Include Info Messages"
  in Console or `log stream --info`.
- `spring.output.ansi.enabled=always` writes the codes everywhere,
  `never` nowhere, `detect` where the console shows them as colours
  (`PlatformConsole.supportsAnsi`).

The console is chosen once per isolate, by the first of
`PlatformConsole.factories` that supports the platform. Insert a factory
of yours before the built-in ones, before the first line is logged, for a
platform they do not cover or a log of your own. This one sends a Linux
desktop app's release build to standard error, with the level in front:

```dart
import 'dart:io';

import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

import 'spring_gen/main.spring.dart'; // the generated runApplication

/// Standard error, with the level in front of every line.
final class LevelledStderrConsole extends PlatformConsole {
  const LevelledStderrConsole();

  @override
  void write(String line, SpringLogLevel level) =>
      stderr.writeln('${level.name.toUpperCase()} $line');

  @override
  bool get supportsAnsi => false;

  /// The log isolate of `logging.async.enabled` makes it again with this.
  @override
  PlatformConsole Function() get inAnotherIsolate =>
      LevelledStderrConsole.new;
}

/// A Flutter release build on Linux.
final class LinuxReleaseConsoleFactory implements PlatformConsoleFactory {
  const LinuxReleaseConsoleFactory();

  @override
  bool supports(ConsolePlatform platform) =>
      platform.flutter &&
      platform.release &&
      platform.operatingSystem == 'linux';

  @override
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  }) => const LevelledStderrConsole();
}

void main(List<String> args) {
  PlatformConsole.factories.insert(0, const LinuxReleaseConsoleFactory());
  runApplication(args);
}
```

`ConsolePlatform` describes a platform, so a test can ask which console
another one gets:
`PlatformConsole.select(const ConsolePlatform(operatingSystem: 'android', flutter: true, release: true))`.
For the starter's console alone, set `LoggingSystem.instance.console.output`
(a `PlatformConsole`) or `console.out` (a function that takes each line).

## Log files

A server keeps its logs in files; an app may keep one to attach to bug
reports. `logging.file.name` (a file) or `logging.file.path` (a directory,
with `spring.log` in it) turns on a `FileAppender`:

- Lines logged in one synchronous burst are written together, in one
  write at the end of the microtask. Lines still waiting are written when
  the context closes.
- When the file would grow past `max-file-size`, it is renamed to
  `shop.log.1` and a new one is started; older files shift to `.2`, `.3`,
  and so on. Only `max-history` of them are kept (all of them with `0`, as
  in Logback), and the oldest are deleted while together they exceed
  `total-size-cap`.
- `clean-history-on-start=true` deletes the rolled-over files when the
  application starts.
- A file that cannot be written stops nothing else, as in Logback. One
  that cannot be opened at the start (a read-only directory) is reported
  on the console and the application starts without it. When writing
  fails later (a full disk), the error is reported once, the lines are
  dropped, and writing is tried again after a pause (20 ms, growing to
  about 5 minutes with each failed try); once a line is written again,
  one line says how many were lost (`FileAppender.isFailing` tells
  meanwhile), and a later failure is reported again. A roll-over that
  fails is reported once, and the lines go on into the current file until
  a roll-over works, tried again a minute later.
- Each write starts at the file's current end, so the lines another
  writer of the file appended in the meantime stay (Dart opens a file at
  its end once, without `O_APPEND`).
- In a pool of isolates (`server.isolates.*` of the web starter) with
  `logging.async.enabled` off, each isolate other than the first writes a
  file of its own, named after the isolate as its lines name it (`%t`):
  `logs/shop.log` for `main`, `logs/shop-isolate-1.log`,
  `logs/shop-isolate-2.log`, and so on for the others
  (`LoggingSystem.instance.file` in each). Each file rolls over
  (`shop-isolate-1.log.1`), keeps `max-history` files and stays under
  `total-size-cap` on its own, since only the one writer of a file can
  count its bytes. With `logging.async.enabled` on, the one log isolate
  writes `logs/shop.log` for all of them
  ([Writing off the logging call](#writing-off-the-logging-call)).

Relative locations are resolved against
`LoggingSystem.instance.fileDirectory` when it is set, else against the
working directory. A Flutter app's writable directory is only known at
runtime, so set it before starting the application:

```dart
// The app's documents directory, from path_provider.
LoggingSystem.instance.fileDirectory =
    (await getApplicationDocumentsDirectory()).path;
await runApplicationAsync(args);
```

On the web there is no file system: `logging.file.*` is ignored with a
warning, and `FileAppender.isSupported` is `false`.

## Writing off the logging call

By default the console and the file are written on the logging call: the
formatting (about 1 µs a record with Spring Boot's pattern) and the
write. When the console takes lines slowly (a pipe into a log shipper that
falls behind, a terminal over SSH) or the disk is busy, the code that logs
waits with it: a request, a frame. `logging.async.enabled` moves both off
the call.

In the configuration, `application.yml` (or `application.properties`)
without a profile:

```yaml
logging:
  async:
    enabled: true
    queue-size: 8192      # the default
    max-flush-time: 1s    # the default
```

The build reads the switch too, when `build_runner` runs: without
`logging.async.enabled: true` in a file without a profile, the
application has none of this code (about 64 KB of an AOT executable). Set
only in a profile or at run time (an environment variable), it is
reported as the application starts, and the lines are written on the
call.

In code, before the first line is logged; the code is then in the
application whatever the configuration says:

```dart
import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

import 'spring_gen/main.spring.dart'; // the generated runApplication

void main(List<String> args) {
  LoggingSystem.instance.asyncEnabled = true;
  runApplication(args);
}
```

How it works:

- Where `Isolate.spawn` exists (the Dart VM, an AOT executable, a Flutter
  app on a phone or a desktop), one log isolate per process formats the
  records and writes the console and the file, with its roll-over. The
  isolate that logs hands the records of each microtask over in one
  message (at most 512), as text and numbers.
- In a browser and an edge function, the records of one turn of the event
  loop are written together on the next turn, in the same isolate: the
  call returns at once, the work is the same.
- The isolates of a pool (`server.isolates.*` of the web starter) hand
  their records to the same log isolate: one writer of the file, rolled
  over once, the console lines of each isolate with its name (`%t`).
- Still on the call: the buffer (`LogBuffer`), the appenders you add (a
  `BatchLogAppender` queues by itself), and a console the log isolate
  cannot make again: `console.out`, or a `PlatformConsole` of yours
  without `inAnotherIsolate`.
- At most `logging.async.queue-size` records wait. From 80% of it on,
  records below WARN are dropped and counted; warnings and errors are
  always kept, past the size too, and the call never waits. Once fewer
  wait, one line says how many were dropped: `Dropped 93 log records below
  WARN: the log output fell behind (logging.async.queue-size=8192)`.
- Closing the context with `closeAsync()` (the shutdown hook does) waits
  up to `logging.async.max-flush-time` for the records still waiting.
  While records wait, the isolate that logged them stays alive, so the end
  of `main` does not cut the last lines.
- `exit()`, a crash and a killed process end the process at once, and the
  records still waiting are lost. Before `exit()`, wait for them:

  ```dart
  await LoggingSystem.instance.flush(); // at most max-flush-time
  exit(2);
  ```

- A start that fails writes on the call again before the failure is
  reported, so the `APPLICATION FAILED TO START` report reaches the
  console and the file even when the process ends with it.

What it saves the code that logs, per record (from
[`benchmark/async_logging_benchmark.dart`](benchmark/async_logging_benchmark.dart):
AOT, 50 000 records in bursts of 100, Spring Boot's patterns, on the
efficiency cores of an Apple M5, which format about 5 times slower than
a foreground run):

| Output | On the call | `logging.async.enabled` |
|---|---|---|
| Console into a pipe | 16.8 µs | 2.0 µs |
| Console into a pipe read at 1 MB/s | 142.5 µs | 1.9 µs |
| File | 7.9 µs | 1.8 µs |
| Console and file | 24.3 µs | 2.2 µs |
| Console, a pool of 4 isolates | 29.1 µs | 4.3 µs |

A flood like the benchmark's outruns the log isolate's formatting (about
9 µs a record on those cores): at the default queue size the records
below WARN are dropped, while a queue that holds them all writes every
record, later.

Spring: Logback's `AsyncAppender` in front of the console and the file
(`queueSize`, its default `discardingThreshold` of a fifth,
`maxFlushTime`). Logback's full queue makes the call wait, or with
`neverBlock` drops any record; here the call never waits, and warnings
and errors are kept.

## A log screen (Flutter)

A mobile or desktop app has no terminal its users can read. `LogBuffer`
keeps the most recent records in memory, so an app can offer a log
screen, a "send logs" button for bug reports, or an error badge in a
debug menu. It is a bean (`logBuffer`, inject it) and also
`LoggingSystem.instance.buffer`, and its API is made for a log viewer:

```dart
class LogScreen extends StatefulWidget { ... }

class _LogScreenState extends State<LogScreen> {
  final buffer = LoggingSystem.instance.buffer;
  var query = const LogQuery(minLevel: SpringLogLevel.info);

  @override
  Widget build(BuildContext context) => Column(children: [
    // The search box narrows the list as the user types.
    TextField(onChanged: (text) => setState(() => query = query.copyWith(text: text))),
    Expanded(
      child: StreamBuilder<List<SpringLogRecord>>(
        stream: buffer.watch(query), // the current list, then a new one per burst of records
        builder: (context, snapshot) {
          final records = snapshot.data ?? const [];
          return ListView.builder(
            itemCount: records.length,
            itemBuilder: (context, i) => ListTile(
              key: ValueKey(records[i].sequence), // stable while the list changes
              title: Text(records[i].message),
              subtitle: Text('${records[i].loggerName} · ${records[i].fields}'),
            ),
          );
        },
      ),
    ),
  ]);
}
```

| Need | API |
|---|---|
| A live filtered list | `buffer.watch(query)` → `Stream<List<SpringLogRecord>>` |
| A snapshot | `buffer.records`, `buffer.query(query)` |
| Every new record | `buffer.onRecord` |
| Badges | `buffer.counts[SpringLogLevel.error]`, `buffer.dropped` (records pushed out by the capacity) |
| A logger filter menu | `buffer.loggerNames` |
| Share or copy | `buffer.export(query)` (or with a `LogPattern`) |
| Clear | `buffer.clear()` |
| Filters | `LogQuery(minLevel, levels, logger, text, fields, since)`: immutable, changed with `copyWith` |
| Change levels at runtime | `loggingSystem.setLogLevel('neon', SpringLogLevel.debug)`, `setLogLevel('ROOT', ...)`, `rootLevel` |

`copyWith(minLevel: null)` (or `levels`, `logger`, `text`, `since`)
removes that criterion. `fields` is the exception: `copyWith(fields:
null)` keeps the current fields; pass `const {}` to remove them.

Records are immutable and carry `time`, `sequence` (a stable list key),
`level`, `loggerName`, `message`, `fields`, `error` and `stackTrace`.

The console of a Flutter app is its device log already, with each
record's level in a release build
([The console on each platform](#the-console-on-each-platform)).

There is no Spring counterpart of the buffer.

## Changing levels at runtime

To look into one part of a running application without a restart,
inject the `loggingSystem` bean and change a level:

```dart
// An admin action turns on debug lines for the checkout.
@Service()
class LogLevels {
  LogLevels(this.logging);
  final LoggingSystem logging;

  void debugCheckout() => logging.setLogLevel('neon.checkout', SpringLogLevel.debug);
}
```

A `null` level removes the logger's own level, so it inherits again.
`ROOT` (in any case) is the root logger, which always needs a level. This
is Spring Boot's `LoggingSystem.setLogLevel`.

## Your own appenders

An appender is one output of the logging system. To send records
somewhere else as well, such as a crash reporter, extend `LogAppender`.
Declare it as a bean, and the starter adds it to the logging system as it
is created and removes it (and closes it) as its context closes:

```dart
import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

/// The crash reporter of the application, a bean of its own.
abstract interface class CrashReporter {
  void record(Object error, StackTrace? stackTrace);
}

/// Errors also go to the crash reporter, with their stack trace.
@Component()
class CrashReportAppender extends LogAppender {
  CrashReportAppender(this.reporter) : super(threshold: SpringLogLevel.error);

  final CrashReporter reporter;

  @override
  void write(SpringLogRecord record) =>
      reporter.record(record.error ?? record.message, record.stackTrace);
}
```

Or add it in code, where no bean is at hand (before the application, in a
library):

```dart
final appender = CrashReportAppender(reporter);
LoggingSystem.instance.addAppender(appender);
// ...
LoggingSystem.instance.removeAppender(appender); // and closes it
```

`write` runs synchronously on the logging call, with or without
`logging.async.enabled`; a failing appender does not stop the others. An
added appender stays until `removeAppender`, also across application
restarts; a bean receives the records logged once it exists, not those of
the start before it. In Spring this is a Logback `Appender` declared in
`logback-spring.xml`.

### In batches: `BatchLogAppender`

A table or a remote service takes records better in batches, and its
call must not hold up the code that logs. Extend `BatchLogAppender` and
implement `writeAll`: records are queued on the logging call and written
`batchSize` at a time, at the latest `interval` after the first waits,
one batch after another. This one keeps warnings and errors in a table of
`spring_boot_starter_data`:

```dart
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';

@Table('app_log')
class AppLog {
  AppLog({
    required this.level,
    required this.logger,
    required this.message,
    required this.loggedAt,
    this.error,
    this.id,
  });

  @Id()
  int? id;
  String level;
  String logger;
  String message;
  String? error;
  DateTime loggedAt;
}

abstract interface class AppLogRepository
    implements CrudRepository<AppLog, int> {}

/// Warnings and errors, 50 at a time, into the app_log table.
@Component()
class AppLogAppender extends BatchLogAppender {
  AppLogAppender(this.logs)
    : super(
        threshold: SpringLogLevel.warning,
        batchSize: 50,
        interval: const Duration(seconds: 2),
      );

  final AppLogRepository logs;

  @override
  Future<void> writeAll(List<SpringLogRecord> records) => logs.saveAll([
    for (final record in records)
      AppLog(
        level: record.level.name,
        logger: record.loggerName,
        message: record.message,
        error: record.error?.toString(),
        loggedAt: record.time,
      ),
  ]);
}
```

In code it is added like any appender:
`LoggingSystem.instance.addAppender(AppLogAppender(repository))`.

- It keeps records as `logging.async.*` does: at most `queueSize` wait
  (8192 by default); from 80% of it on, records below WARN are dropped and
  counted, never warnings and errors, and the count is logged once the
  queue empties.
- A batch whose `writeAll` fails is lost: the first failure is logged
  with its error, later losses are counted and logged once a batch is
  written again.
- What `writeAll` logs itself (the SQL of the store, the lines of an HTTP
  client) is not queued again, so a failing table or service does not
  feed itself. It runs outside the caller's zone: no transaction or
  request of the code that logged reaches it, and a row is saved even
  when the request's transaction rolls back.
- `LoggingSystem.instance.flush()` writes what waits; the context's
  `closeAsync()` writes the last batch, waiting up to
  `logging.async.max-flush-time`.

## Without Spring Boot

Without `SpringApplication`, configure and install the logging system
yourself:

```dart
import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';

Future<void> main() async {
  final environment = StandardEnvironment()
    ..propertySources.addFirst(
      const MapPropertySource('logging', {
        'logging.file.name': 'logs/tool.log',
      }),
    );
  LoggingSystem.instance
    ..asyncEnabled = true      // optional: the log isolate writes
    ..configure(environment)   // the outputs: patterns, thresholds, buffer, file
    ..install();               // from now on SpringLog records come here
  const SpringLog('tool').info('started');
  await LoggingSystem.instance.flush(); // before exit(), with asyncEnabled
  LoggingSystem.instance.uninstall();
}
```

`configure` sets up the outputs and the default root level `info`. The
per-logger levels (`logging.level.*`, `logging.group.*`) are applied by
`SpringApplication.applyLoggingLevels(environment)`, or set them with
`setLogLevel`.

## Testing

`spring_boot_starter_test` records what the code logs through `SpringLog`
during each test, so a test can check a log line instead of reading the
console. The application starts with the starter as it does outside the
tests, and its levels and handler are put back after the last test. This
tests the `Checkout` of [A first log line](#a-first-log-line). As
functions, with `springBootTest` and `captureLogs`:

```dart
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../bin/spring_gen/main.spring.dart'; // the generated springApplication

void main() {
  final logs = captureLogs(); // emptied before every test
  final app = springBootTest(springApplication);

  test('a payment is logged with its order', () {
    app.getBean<Checkout>().pay(7, 12.5);
    expect(logs.messages, contains('paid 12.5'));
    expect(logs.ofLogger('neon.checkout').single.fields, {'order': 7});
  });
}
```

The same as a test class, with a `@CapturedOutput()` field:

```dart
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'spring_gen/checkout.test.spring.dart'; // generated from test/checkout_test.dart

@SpringBootTest()
class CheckoutTest {
  @CapturedOutput()
  late CapturedLogs logs; // emptied before every test

  @Autowired()
  late Checkout checkout;

  @Test()
  void aPaymentIsLoggedWithItsOrder() {
    checkout.pay(7, 12.5);
    expect(logs.messages, contains('paid 12.5'));
    expect(logs.ofLogger('neon.checkout').single.fields, {'order': 7});
  }
}

void main() => runSpringTests();
```

`captureLogs(level: SpringLogLevel.debug)` sets `SpringLog.level` during
each test and puts the old level back afterwards.

## Differences from Spring

- The rolling policy keys are `logging.file.rolling-policy.*`, not
  `logging.logback.rollingpolicy.*` (there is no Logback); the old names
  stop the start and name the new ones.
- One line per record: patterns are Logback's, but the console and the
  file add the line break, so a pattern's final `%n` is dropped
  (`LogPattern.formatLine`). Spring Boot's default patterns are used as
  they are (`%m%n%wEx`), with the record's fields (`%X`) after the
  message.
- `%thread` is the isolate name. `%X` prints ` {k=v, ...}`, with a
  leading space and nothing when there are no fields, instead of
  `k=v, k=v`.
- Caller data is impossible: a Dart record does not know the class,
  method, line or file that logged it. `%C`, `%M`, `%L`, `%F` and
  `%caller` stop the start as unknown words.
- Not supported: `%marker`, `%contextName`, `%d` time zones other than
  UTC (Dart has no time zone database), `logback.xml` /
  `logback-spring.xml`.
- The console is coloured by default (`spring.output.ansi.enabled=always`;
  Spring Boot's default is `detect`), except where it shows the codes as
  text: iOS, the native logs of a release build (logcat, the system log),
  an edge function's log. Besides `%clr`, a pattern that colours nothing
  itself (no `%clr`, no Logback colour) gets Spring Boot's colours: the
  time faint, the level by level, the logger cyan. So a short
  `logging.pattern.console=%d %5p [%logger] %m` is coloured too. Files are
  never coloured. Where a program reads standard output (a log collector,
  output redirected to a file), set `never`. Logback's colour words
  (`%red(...)`, `%boldRed(...)`, `%highlight(...)`) always write ANSI
  codes, as in Logback.
- `%kvp` prints the record's fields (Dart has no SLF4J key-value pairs).
  `%prefix` names conversions by Logback's long names (`level=`,
  `logger=`, `%X{key}` as `key=`). `%property` reads the pattern
  variables, then the environment.
- Rolling is by size only, into numbered files (`shop.log.1`, `.2`, ...).
  `logging.file.rolling-policy.file-name-pattern` (dates, `%i`, `.gz`)
  is ignored with a warning; `max-history` counts files, not days;
  archives are not compressed.
- `logging.charset.file` takes the encodings Dart knows (UTF-8,
  ISO-8859-1, US-ASCII, by their IANA or Java names such as `utf8`);
  characters it cannot encode are written as `?`, as in Java.
  `logging.charset.console` is only checked: the console of each
  platform takes text, not bytes.
- An empty `logging.pattern.console=` (or `logging.pattern.file=`) turns
  that output off, because Logback's appender does not start without a
  pattern (Logback also reports a status error).
- Lines logged while the application starts, before the logging system
  is set up during the refresh, are replayed into the file, the buffer and
  added appenders (Spring Boot's `DeferredLogs`). The console showed them
  already, through the `SpringLog.handler` of that moment and in its
  format.
- A failed start keeps the logging system installed until the failure
  report is logged, so the report reaches the file, then uninstalls it;
  with `logging.async.enabled`, the report is written on the logging
  call.
- An appender is a bean or is added in code (`addAppender`); there is no
  `logback-spring.xml`. `BatchLogAppender` has no Logback counterpart:
  the batching of a Loki or Elasticsearch appender, for any service.
- No structured logging (`logging.structured.*`), no `logging.config`.
  The predefined logger groups are Boot's names with this family's
  loggers: `web` (`spring.web`, `spring.websocket`) and `sql`
  (`spring.jdbc.core.JdbcTemplate`, `spring.jdbc.core.StatementCreatorUtils`);
  a `logging.group.web` of the application replaces the list.
