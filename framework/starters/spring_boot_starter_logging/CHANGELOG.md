## 0.12.7

- No changes of its own; released with the family version 0.12.7.

## 0.12.6

- No changes of its own; released with the family version 0.12.6.

## 0.12.5

- **Changed:** the repository is now `farum-azula/spring_dart`; the package's `repository` and the links of its README point there. Nothing in the code changed.

## 0.12.4

- No changes of its own; released with the family version 0.12.4.

## 0.12.3

- No changes of its own; released with the family version 0.12.3.

## 0.12.2

- No changes of its own; released with the family version 0.12.2.

## 0.12.1

- No changes of its own; released with the family version 0.12.1.

## 0.12.0

- Fix: the records a `BatchLogAppender` queues are not lost when a function stops its instance after the response. `BatchLogAppender.workTracker` takes one `Future` for the records that wait, handed over when the first one is queued (in the zone of the call that logged it, so a request's `waitUntil` is found) and ended when none waits; the starter sets it for an appender bean to the context's `BackgroundWorkTracker` bean (`LogAppenderBeanPostProcessor`). Without a tracker, on a server or outside a request, nothing changes.

- **Added:** `logging.async.enabled` (default `false`) writes the console and the file off the logging call, in batches. Where `Isolate.spawn` exists (the Dart VM, an AOT executable, a Flutter app on a phone or a desktop) one log isolate per process formats the records and writes the console (one write per batch) and the file, with its roll-over; the isolate that logs hands the records of a microtask over in one message (at most 512), as text and numbers. The isolates of a pool (`server.isolates.*` of the web starter) join the same log isolate through spring_core_dart's `IsolateHandoff`, so the process has one writer of the file. In a browser and an edge function the records of one turn of the event loop are written on the next. The queue of each isolate that logs has two ceilings: `logging.async.queue-size` (8192) records and `logging.async.max-in-memory-size` (32MB) bytes, a record counted as 128 bytes and two a character of its text; from 80% of either on, records below WARN are dropped. A warning or an error that finds the queue full waits, as with Logback's `AsyncAppender`, until the log isolate has written enough for it, so the lines stay whole and in order and the file keeps its one writer; when the log isolate writes nothing for `logging.async.max-flush-time` (a console nobody reads), the record is dropped, and so are the next ones until it writes again. `logging.async.never-block: true` (Logback's `neverBlock`) drops at once, so the call never waits. In a browser and an edge function, where nothing can wait, a full queue is written on the call, or dropped with `never-block`. Every drop is counted by level and reported in one warning once less than 80% wait: `Dropped 1205 log records (1200 INFO, 5 WARN) since 2026-12-10T20:58:01.123456Z: the log output fell behind (logging.async.queue-size=8192, logging.async.max-in-memory-size=32MB)`. `logging.async.max-flush-time` (1 s) is also how long `closeAsync()` waits for the records still waiting; while some wait, the logging isolate is kept alive, so the end of `main` does not cut them. `exit()`, a crash and a killed process lose the last records: `await LoggingSystem.instance.flush()` before `exit()`. A failed start writes on the logging call again before the failure is reported, so the report reaches the console and the file. The buffer, the appenders and a console the log isolate cannot make again (`console.out`, a `PlatformConsole` without `inAnotherIsolate`) stay on the call. In code: `LoggingSystem.asyncEnabled`, `asyncQueueSize`, `asyncMaxInMemorySize`, `asyncNeverBlock`, `asyncMaxFlushTime`, `flush()`. The module (`springBootStarterLoggingAsyncAutoConfiguration`) is in the build only when `application.yml` or `application.properties` without a profile sets `logging.async.enabled: true`; without it the application has none of the code (about 64 KB of an AOT executable), and the property set elsewhere is reported at the start. `benchmark/async_logging_benchmark.dart`: per record, the code that logs pays 16.8 µs on the call for a console into a pipe and 2.0 µs with the log isolate, 142.5 µs and 1.9 µs into a pipe read at 1 MB/s, 7.9 µs and 1.8 µs for the file (AOT, efficiency cores of an Apple M5). `benchmark/async_logging_flood_benchmark.dart`: a flood of 1 KB warnings keeps the process at 61 MB, the caller logging as fast as the lines get out (a queue without ceilings for warnings and errors held 6 GB after 4 seconds and grew until the process ran out of memory); `benchmark/async_logging_drain_benchmark.dart`: the log isolate writes 287,000 such warnings a second through the ceilings, as fast as before them (281,000); `benchmark/async_logging_stall_benchmark.dart`: a standard output nobody reads stops every isolate of the program, with the log isolate or without it, as the Dart VM's next garbage collection waits for the write blocked in the operating system.
- **Added:** `BatchLogAppender`, an appender for a table or a remote service: implement `Future<void> writeAll(List<SpringLogRecord>)`; records are queued on the logging call and written `batchSize` (100) at a time, at the latest `interval` (1 s) after the first waits, one batch after another. Its queue has the ceilings of `logging.async.*`, set in its constructor: `queueSize` (8192) records and `maxInMemorySize` (32 MB) bytes. From 80% of either on, records below WARN are dropped, and at a ceiling warnings and errors too, as the code that logs cannot wait for a service its own event loop writes to; the drops are counted by level and reported in one warning once there is room: `AppLogAppender dropped 13 log records (12 INFO, 1 ERROR) since 2026-12-10T20:58:01.123456Z: it fell behind (queueSize 2000, maxInMemorySize 4MB)`. A batch whose `writeAll` fails is lost: the first failure is logged with its error, later losses counted and logged once a batch is written again. What `writeAll` logs itself (the SQL of a store, an HTTP client's lines) is not queued again; it runs outside the caller's zone, and an error it leaves unhandled is logged. `flush()` writes what waits; `close()` writes the last batch, which `closeAsync()` waits for up to `logging.async.max-flush-time`.
- **Added:** every `LogAppender` bean is added to the logging system as it is created, and removed and closed as its context closes (`LogAppenderBeanPostProcessor`, the bean `logAppenderBeanPostProcessor`); the starter's own outputs and an appender added already are left as they are. `LoggingSystem.addAppender` stays for code without a bean.
- **Added:** the console writes to the console of each platform (spring_core_dart's `PlatformConsole`), with the record's level where the platform keeps levels: standard output (or standard error) on the Dart VM, `print` in a Flutter debug or profile build, logcat in an Android release build, the unified system log in an iOS or macOS release build, `console.debug` to `console.error` on the web. `ConsoleAppender.writeAll` writes a batch at once.
- **Breaking:** `ConsoleAppender.out` is `null` by default and, when set, receives the lines instead of `ConsoleAppender.output`, the `PlatformConsole` they go to (`PlatformConsole.current` by default; the constructor takes `output:`); it was a function, standard output or `print`. `logging.console.target` sets `output` (standard output or standard error) and clears an `out` of the application.
- **Breaking:** `LogAppender.close()` returns `FutureOr<void>` (was `void`), and `LogAppender.flush()` is new: an appender that writes its last records over the network returns a `Future`, which `LoggingSystem.flush()` and the context's `closeAsync()` wait for. An override returning `void` still compiles.
- **Breaking:** with `logging.async.enabled` off, each isolate of a pool (`server.isolates.*` of the web starter) other than the first writes a file of its own, named after the isolate as its lines name it: `logs/shop-isolate-1.log`, `logs/shop-isolate-2.log` next to the first isolate's `logs/shop.log` (`logging.file.name: logs/shop.log`), each rolled over, kept (`max-history`) and capped (`total-size-cap`) on its own. They all wrote the first isolate's file, overwriting each other's lines, and each rolled it over on its own count of bytes, so the roll-over of one moved the file the others were writing and the archives shifted more than once. With `logging.async.enabled` on, the one log isolate still writes `logs/shop.log` for all of them.
- **Breaking:** `spring.output.ansi.enabled` is `detect` by default, as in Spring Boot: the console is coloured where it shows the codes as colours (`PlatformConsole.supportsAnsi`: a terminal on standard output, `flutter run` and the IDE's console of a Flutter debug or profile build but not on iOS, a browser's console as CSS), and plain into a file or a pipe, where a log shipper kept the codes as text. Unset, it coloured every console but those that show the codes as text (iOS, the native logs of a release build, an edge function's log). `always` and `never` are as they were. A `ConsoleAppender` made in code colours its default pattern only where its `output` `supportsAnsi`; it always coloured it.
- **Breaking:** the console and the file write the message (`%m`), the fields (`%X`, `%kvp`) and the error (`%ex`) with their control characters made harmless, so text from outside (a user name, a path, a header) cannot forge a record or drive the terminal: a line break goes on as a line indented by two spaces, which never reads as a record of its own; a carriage return alone is written `\r`; the escape that starts a terminal sequence and every other control character but the tab (C0, DEL, C1) are written as text (`\x1B`, `\x00`, `\x9B`), the Unicode line and paragraph separators as `\u2028` and `\u2029`; an error and its stack trace keep their line breaks, on the lines after the record. The next lines of a message are indented (those of the `APPLICATION FAILED TO START` report too), and colour codes in a message show as text; the pattern's own colours (`%clr`, `%highlight`) are kept. A message without such characters is written as it is, with no copy made. The records keep the message as logged: the buffer, the appenders and a `BatchLogAppender` get it unchanged, so an appender that writes JSON escapes it once, its own way.
- **Breaking:** `logging.message.max-length` (8192 characters) cuts a longer message for every output (the console, the file, the buffer, the queue of `logging.async.*`, the appenders) and ends it with how much was left out (`...[cut 91813 characters]`), never between the two halves of a surrogate pair, so one record cannot fill a queue, the buffer or the disk; in code `LoggingSystem.maxMessageLength`, a value below 1 refused. A message was kept whole, whatever its length.
- The pattern layout makes the text of `%d` once a millisecond (once a second for a format without `SSS`) instead of for each record, and looks for control characters in a message four characters at a time: Spring Boot's console pattern formats a short record in 648 ns instead of 1158, its file pattern in 401 instead of 845, and a warning of 1 KB in 1125 and 856 instead of 1215 and 980, the search included (`benchmark/log_pattern_benchmark.dart`, AOT, foreground, Apple M5).
- Fix: a `FileAppender` writes after the lines another writer of the file appended since its last write, not over them (Dart opens a file at its end once, without `O_APPEND`): two processes writing one file overwrote each other's lines.
- Docs: the package's page on pub.dev links to its own folder of the repository (`repository`, under `framework/` since the move) and to its own page of the documentation site (`documentation`).

## 0.11.2

- No changes of its own; released with the family version 0.11.2.

## 0.11.1

- **Breaking:** `logging.file.max-size`, `logging.file.max-history`, `logging.file.total-size-cap` and `logging.file.clean-history-on-start` stop the start, naming the `logging.file.rolling-policy.*` key each is now, as the other renamed keys do (spring_boot_dart), where they were ignored with a warning.

## 0.11.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.11.0.

## 0.10.1

- No changes of its own; released with the family version 0.10.1.

## 0.10.0

- `logging.console.record-bar` (default `false`): every line of a console record, the first, the lines of a multi-line message, the stack trace and its causes, starts with `▌` and a space, in the colour `%clr` gives the level (errors red, warnings yellow, the others green) when `spring.output.ansi.enabled` allows colours, plain otherwise; so a multi-line record reads as one, as in the Flutter debug console. It is applied after `logging.pattern.console`, so it works with any pattern (`LogPattern.withBar`, `ConsoleAppender.recordBar`). Lines the terminal wraps itself are not marked. Off, it costs one bool check per record. Core's `printLogHandler`, used without this starter, has no bar.
- `logging.console.record-bar`: a colour the pattern sets (`%clr(%m){red}`) is set again after the bar on every next line of a multi-line record, so the bar no longer resets it.

## 0.9.0

- Its code names the introspection classes by their new names (`Introspector`, `Introspection`, `IntrospectedProperty`, `IntrospectedMethod`, `IntrospectedConstructor`, `IntrospectedParameter`; spring_core_dart's renames); nothing changes for its users.

## 0.8.4

- No changes of its own; released with the family version 0.8.4.

## 0.8.3

- No changes of its own; released with the family version 0.8.3.

## 0.8.2

- No changes of its own; released with the family version 0.8.2.

## 0.8.1

- No changes of its own; released with the family version 0.8.1.

## 0.8.0

- No changes of its own; released with the family version 0.8.0.

## 0.7.4

- No changes of its own; released with the family version 0.7.4.

## 0.7.3

- No changes of its own; released with the family version 0.7.3.

## 0.7.2

- README: the link goes to the package's own page on farum-azula.org, and what the README says was checked against the code and brought up to date.
- Docs: without the starter `SpringLog` shows INFO and above; the predefined `web` and `sql` groups are documented.
- The package's page on pub.dev links its documentation, [farum-azula.org](https://farum-azula.org) (`documentation` in `pubspec.yaml`).

## 0.7.1

- No changes of its own; released with the family version 0.7.1.

## 0.7.0

- No changes of its own: its generated code (`lib/spring_gen/`) is regenerated with spring_core_dart_generator 0.7.0.

## 0.6.3

- `LoggingSystem.configure` binds the `logging.*`, `spring.output.ansi.*` and `spring.application.group` settings through the `@ConfigurationProperties` classes (`lib/src/properties/logging_properties.dart`) instead of reading each key by name, so the editor metadata and the reading cannot drift apart. It takes a `ConfigurableEnvironment` (was `PropertyResolver`), as does `LoggingSystemInitializer`. A value that cannot be read (a level, a number, a size, an on/off value, `logging.console.target`, `spring.output.ansi.enabled`) now fails with a `ConfigurationPropertiesBindException` listing the property, not a `FormatException`; an invalid pattern or charset is still a `FormatException`. Keys, defaults and accepted values are unchanged: log patterns keep their `${...}` as written (`@RawValue`), `logging.console.target` still accepts `System.out` / `System.err`.
- A Flutter app on iOS logs without colours by default: its system log
  escaped the codes (`flutter: \^[[32m INFO`). The layout of the line is the
  same on every platform; `spring.output.ansi.enabled=always` still forces
  colours.

## 0.6.2

- No changes of its own; released with the family version 0.6.2.

## 0.6.1

- No changes of its own; released with the family version 0.6.1.

## 0.6.0

### Breaking

- Properties renamed: `logging.logback.rollingpolicy.*` is `logging.file.rolling-policy.*` (there is no Logback). An old name stops the start, naming the new one. The names from before Spring Boot 2.4 (`logging.file.max-size`, ...) are still ignored with a warning, which now names the new keys.

### Changes

- `logging.console.target` (`stdout` or `stderr`) chooses the console's stream on the Dart VM, as Logback's `ConsoleAppender` target; it is not a Spring Boot property.
- The console writes to standard output on the VM (it was `print`), and uses `print` in Flutter and on the web.

## 0.5.0

### Changes

- A log file that cannot be written breaks nothing else, as in Logback: one that cannot be opened at the start (a read-only directory) is reported on the console and the application starts without it (it failed the start).
- When writing fails later (a full disk), the error is reported once, the lines are dropped, and writing is tried again after a pause that grows from 20 ms to about 5 minutes; once a line is written again, one line says how many were lost (`FileAppender.isFailing` tells meanwhile).
- A roll-over that fails is reported once and tried again a minute later, the lines going on into the current file; an old archive that cannot be deleted is kept, with a warning.
- Errors of the file no longer escape as uncaught errors from `flush`, a roll-over or `close()`, and the previous log handler is always given back when logging shuts down.

## 0.4.3

- Flutter security (#15)
- feat: single sign-on with OAuth 2.0 / OpenID Connect (spring_boot_sta… (#11)
- docs: the READMEs and docs/ rewritten: what it is, why and when you need it, an example, then Spring (#10)

## 0.4.2

- Docs (#9)

## 0.4.1

- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs
- feat: guides replace the examples; optional parameters from Dart nullability; coloured logs

## 0.4.0

- feat: spring_security_core, spring_boot_starter_security and a CI quality gate

## 0.3.2

- feat: hot reload on the Dart VM, flutter_notes example, fixes for example resources and workspace builds

## 0.3.1

- The example is a Spring Boot application; the logger comes from `@Log` (the README shows `@Log` first and the hand-made `SpringLog('name')` as the alternative for code outside a scan).
- `spring_auto_configuration.dart` re-exports `spring_boot_dart`'s auto-configuration, so a test naming `springBootAutoConfiguration` (`ApplicationContextRunner`) needs no other dependency.

## 0.3.0

- feat(spring_boot_starter_flutter): themes from properties, free reads in Spring widgets

## 0.2.3

- add spring application handling
- docs(spring_boot_starter_flutter): add an example for pub.dev

## 0.2.2

- ci: run only the tests of the packages a change affects

## 0.2.1

- feat: spring_boot_starter_flutter, @Log, --dart-define properties, Flutter counter example

## 0.2.0

- `logging.logback.rollingpolicy.max-history=0` (`FileAppender(maxHistory: 0)`) keeps every archive, like Logback (it deleted them all).
- `logging.charset.*` takes Java's charset aliases too (`utf8`, `ISO8859_1`, `ascii7`, ...).
- Logback's colour words `%black` ... `%white`, `%gray`, `%boldRed` ..., `%highlight`; `%replace(...){regex, replacement}`, `%kvp`, `%prefix(...)`, `%property{key}`.
- `logging.charset.file` (UTF-8, ISO-8859-1, US-ASCII; `FileAppender(encoding:)`); `logging.charset.console` is checked.
- `logging.logback.rollingpolicy.file-name-pattern` is ignored with a warning (rolling is by size only).
- On/off properties (`logging.console.enabled`, `logging.buffer.enabled`, `logging.include-application-name` / `-group`, `logging.logback.rollingpolicy.clean-history-on-start`, `logging.enabled`) take true / false in any case (and on / off, yes / no, 1 / 0); anything else fails the start (`FALSE` and `nope` were on).
- An empty `logging.pattern.console=` turns the console off (it printed empty lines); an empty `logging.pattern.file=` writes no file.
- A threshold of `false` (YAML's `off`) is OFF.
- Lines logged while the application starts, before the logging system is set up, are replayed into the file, the buffer and added appenders.
- A failed start: the logging system stays installed until the failure is logged, so the report (or `Application run failed` with the error) reaches the log file.
- `%r` / `%relative` is never negative: records older than the first pattern (buffered before the logging system started) move the origin back.

## 0.1.7

- Breaking: Spring Boot's default console and file lines (`LogPattern.defaultConsolePattern` / `defaultFilePattern`, replacing `LogPattern.defaultPattern`): ISO-8601 time with offset, PID, `--- [app]`, `[isolate]`, `%-40.40logger{39} :`; `logging.pattern.dateformat`, `logging.pattern.level`, `logging.pattern.correlation`, `logging.exception-conversion-word`, `logging.include-application-name` / `-group`, `spring.output.ansi.enabled`
- Breaking: `LogPattern` follows Logback: format modifiers (`%-40.40`, `%.-10`), `%logger{n}` abbreviation, `%t` / `%thread`, Java date patterns (`'T'`, `XXX`; `%d` alone is `yyyy-MM-dd HH:mm:ss,SSS`), `%ex` without a leading line break (write `%n%ex`), errors printed also without `%ex` (`%nopex` turns that off), Boot's `%clr(...)`, `%esb`, `%wEx`, `${PID}` / `${NAME:-default}`; anything it cannot parse fails the start; appenders use `LogPattern.formatLine`
- Breaking: `logging.logback.rollingpolicy.max-file-size`, `.max-history`, `.clean-history-on-start` and the new `.total-size-cap` replace `logging.file.max-size`, `logging.file.max-history`, `logging.file.clean-history-on-start` (now ignored with a warning); `FileAppender(maxSize:)` is `maxFileSize:`, new `totalSizeCap:`
- Breaking: `LoggingSystem.setLevel` is `setLogLevel` (Boot's name); `ROOT` in any case (or `null`) is the root logger, also in `logging.level.ROOT`

## 0.1.6

- update road map
- ci: release with a button on main, skip new packages when publishing; shorter pubspec descriptions

## 0.1.5

- add feign runner + web socket runner
- add web core + faign starter for http calling

## 0.1.4

- feat: ObjectMapper in core — JSON on generated metadata (@Introspected, @JsonProperty/@JsonIgnore/@JsonInclude/@JsonCreator/@JsonValue), spring.jackson.* in Boot

## 0.1.3

- add scheduling + cache starters
- fix extension add aop docs

## 0.1.2

- ci: release only from the release branch; fix version-dependent test; Node 24 actions
- fix tests

## 0.1.1

- Example on pub.dev (`example/`) and a description within 180 characters.

## 0.1.0

Initial version.

- Auto-configured `LoggingSystem` behind `SpringLog` (off with
  `logging.enabled=false`), installed before application beans are created
  and uninstalled when the context closes.
- `ConsoleAppender` with Logback-like `LogPattern`s
  (`logging.pattern.console`), thresholds per appender
  (`logging.threshold.console` / `.buffer`).
- `LogBuffer`: the last records in memory with `LogQuery` filtering,
  `watch` streams (one event per burst), counters, logger names and export.
- `FileAppender` (`logging.file.name` / `logging.file.path`,
  `logging.pattern.file`, `logging.threshold.file`) with size-based
  rollover (`logging.file.max-size`, `max-history`,
  `clean-history-on-start`), `LoggingSystem.fileDirectory` for relative
  locations, and a web stub (`FileAppender.isSupported`).
- `parseDataSize` (`10MB`, `512KB`, ...).
- Custom `LogAppender`s; runtime level changes.
