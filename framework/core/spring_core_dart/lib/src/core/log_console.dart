import 'package:spring_core_dart/src/core/log.dart';
import 'package:spring_core_dart/src/core/log_console_stub.dart'
    if (dart.library.io) 'package:spring_core_dart/src/core/log_console_io.dart'
    if (dart.library.js_interop) 'package:spring_core_dart/src/core/log_console_web.dart';

/// The console of the platform the program runs on: where log lines go
/// when nothing else is said.
///
/// `printLogHandler` writes through it, and so does the console of
/// `spring_boot_starter_logging`, so both reach the same place on every
/// platform, with the level of each record where the platform keeps
/// levels:
///
/// - Dart VM: standard output (or standard error), with ANSI colours in a
///   terminal.
/// - Flutter debug and profile builds: `print`, which `flutter run` and
///   the IDEs show with colours (iOS without).
/// - Flutter release on Android: `__android_log_write` of liblog, so
///   logcat shows each line with the record's priority.
/// - Flutter release on iOS and macOS: `syslog`, the unified system log,
///   with the record's level.
/// - Flutter release elsewhere: `print`.
/// - Web: `console.debug`, `console.info`, `console.warn` and
///   `console.error` by level; in a browser the colours as CSS (`%c`),
///   elsewhere (an edge function) without colours.
///
/// Each isolate chooses its console once, the first time it is asked
/// for ([current]): [factories] are asked in order, and the first that
/// supports the platform makes it. Every console works in any isolate.
/// Insert a factory of your own before the built-in ones for a platform
/// they do not cover, or for a log of your own:
///
/// ```dart
/// // Before the first line is logged: Windows' debugger output.
/// PlatformConsole.factories.insert(0, DebuggerConsoleFactory());
///
/// // A line of your own, with the level of an error.
/// PlatformConsole.current.write('disk full', SpringLogLevel.error);
/// ```
///
/// Spring has no counterpart: a JVM writes to `System.out`.
abstract class PlatformConsole {
  /// A console; subclasses implement [write] and [supportsAnsi].
  const PlatformConsole();

  static PlatformConsole? _current;
  static PlatformConsole? _standardError;

  /// The console of this isolate's platform, made by the first of
  /// [factories] that supports [ConsolePlatform.current], the first time
  /// it is asked for.
  static PlatformConsole get current =>
      _current ??= select(ConsolePlatform.current);

  /// The console for standard error where the platform has one (the Dart
  /// VM; `logging.console.target=stderr`); elsewhere a console like
  /// [current].
  static PlatformConsole get standardError => _standardError ??= select(
    ConsolePlatform.current,
    standardError: true,
  );

  /// How the console of a platform is made, asked in order by [select]:
  /// the native logs of Flutter release builds, `print` in Flutter, then
  /// standard output; the browser's console on the web. Insert a factory
  /// before them to take a platform over. [current] reads it once per
  /// isolate, so change it before the first line is logged.
  static final List<PlatformConsoleFactory> factories = [
    ...builtInConsoleFactories(),
  ];

  /// The console the first of [from] ([factories] unless given) that
  /// supports [platform] makes, for standard error when [standardError]
  /// is set; `print` when none supports it.
  static PlatformConsole select(
    ConsolePlatform platform, {
    bool standardError = false,
    List<PlatformConsoleFactory>? from,
  }) {
    for (final factory in from ?? factories) {
      if (factory.supports(platform)) {
        return factory.create(platform, standardError: standardError);
      }
    }
    return const PrintConsole();
  }

  /// Writes [line], the text of one record of [level], without its final
  /// line break.
  void write(String line, SpringLogLevel level);

  /// Writes [lines], the records of [levels] (one level per line), at
  /// once where the console can (one write to standard output), else one
  /// by one.
  void writeAll(List<String> lines, List<SpringLogLevel> levels) {
    for (var i = 0; i < lines.length; i++) {
      write(lines[i], levels[i]);
    }
  }

  /// Completes once what was written has left the program, for a console
  /// that buffers; at once by default. The built-in consoles write at
  /// once: standard output is written synchronously (a line written
  /// before `exit` is not lost), and its `flush` would make a line
  /// written meanwhile fail.
  Future<void> flush() async {}

  /// Whether ANSI colour codes in a line show as colours here: a terminal
  /// that understands them on standard output (not a file or a pipe), the
  /// device log of a Flutter debug or profile build (not on iOS), a
  /// browser's console (as CSS). It decides `printLogHandlerColours` and
  /// the colours of the console of `spring_boot_starter_logging` under
  /// `spring.output.ansi.enabled=detect`, its default.
  bool get supportsAnsi;

  /// Whether ANSI codes show as text here, wherever the program's output
  /// goes: iOS's system log (`\^[[32m`), the native logs of release
  /// builds, an edge function's log. Such a console never [supportsAnsi];
  /// only `spring.output.ansi.enabled=always` writes the codes to it.
  bool get escapesAnsi => false;

  /// What makes this console again in another isolate of the program,
  /// writing where this one writes: the log isolate of
  /// `spring_boot_starter_logging` (`logging.async.enabled`) writes
  /// through it. `null` (the default) when it cannot be made there; the
  /// lines of such a console are written in the isolate that logs them.
  ///
  /// The built-in consoles have one, unless they write with a function of
  /// yours (`PrintConsole(print: ...)`). A console of yours can return a
  /// function that another isolate can receive: a top-level function, or
  /// a closure over values it can.
  ///
  /// ```dart
  /// final class KioskConsole extends PlatformConsole {
  ///   const KioskConsole();
  ///
  ///   @override
  ///   void write(String line, SpringLogLevel level) =>
  ///       stderr.writeln('kiosk: $line');
  ///
  ///   @override
  ///   bool get supportsAnsi => false;
  ///
  ///   @override
  ///   PlatformConsole Function() get inAnotherIsolate => KioskConsole.new;
  /// }
  /// ```
  PlatformConsole Function()? get inAnotherIsolate => null;
}

/// What decides the console of a platform: the facts a
/// [PlatformConsoleFactory] is asked about.
///
/// [current] describes the platform the code runs on; a test describes
/// another one to see which console it gets.
///
/// ```dart
/// final android = ConsolePlatform(
///   operatingSystem: 'android',
///   flutter: true,
///   release: true,
/// );
/// PlatformConsole.select(android); // logcat, with priorities
/// ```
final class ConsolePlatform {
  /// A platform with these facts.
  const ConsolePlatform({
    required this.operatingSystem,
    this.flutter = false,
    this.release = false,
    this.web = false,
  });

  /// The platform this code runs on: the operating system, and whether it
  /// is a Flutter app (`dart.library.ui`), a release build
  /// (`dart.vm.product`) and a browser.
  static ConsolePlatform get current => currentConsolePlatform();

  /// The operating system as `Platform.operatingSystem` names it
  /// (`android`, `ios`, `macos`, `linux`, `windows`, `fuchsia`);
  /// `browser` on the web.
  final String operatingSystem;

  /// Whether the program is a Flutter app.
  final bool flutter;

  /// Whether it is a release build: an app built with
  /// `flutter build --release`, a program compiled with `dart compile exe`.
  final bool release;

  /// Whether it runs in a browser (or another JavaScript or WebAssembly
  /// host, such as an edge function).
  final bool web;

  @override
  String toString() =>
      'ConsolePlatform($operatingSystem'
      '${flutter ? ', flutter' : ''}${release ? ', release' : ''}'
      '${web ? ', web' : ''})';
}

/// Makes the console of the platforms it [supports]: one entry of
/// [PlatformConsole.factories].
///
/// ```dart
/// // Windows' debugger output for a Flutter release build.
/// final class DebuggerConsoleFactory implements PlatformConsoleFactory {
///   @override
///   bool supports(ConsolePlatform platform) =>
///       platform.flutter &&
///       platform.release &&
///       platform.operatingSystem == 'windows';
///
///   @override
///   PlatformConsole create(
///     ConsolePlatform platform, {
///     required bool standardError,
///   }) => DebuggerConsole();
/// }
/// ```
abstract interface class PlatformConsoleFactory {
  /// Whether this factory makes the console of [platform].
  bool supports(ConsolePlatform platform);

  /// The console of [platform], for standard error when [standardError]
  /// is set and the console has one.
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  });
}

/// A console that writes each line with `print`: the device log of a
/// Flutter debug or profile build, and what a platform without a console
/// of its own gets.
final class PrintConsole extends PlatformConsole {
  /// A console writing with [print], which [supportsAnsi] colours (not by
  /// default) and [escapesAnsi] codes as text.
  const PrintConsole({
    this.supportsAnsi = false,
    this.escapesAnsi = false,
    this.print = _dartPrint,
  });

  /// What writes a line: `print` of `dart:core` unless given.
  final void Function(String line) print;

  @override
  final bool supportsAnsi;

  @override
  final bool escapesAnsi;

  @override
  void write(String line, SpringLogLevel level) => print(line);

  /// A `PrintConsole` with the same colours in another isolate; `null`
  /// when it writes with a function of yours.
  @override
  PlatformConsole Function()? get inAnotherIsolate {
    if (!identical(print, _dartPrint)) {
      return null;
    }
    final supportsAnsi = this.supportsAnsi;
    final escapesAnsi = this.escapesAnsi;
    return () =>
        PrintConsole(supportsAnsi: supportsAnsi, escapesAnsi: escapesAnsi);
  }
}

// The default of PrintConsole: dart:core's print, the device log in Flutter.
// ignore: avoid_print
void _dartPrint(String line) => print(line);

/// [line] cut where ANSI colour codes change the colour, each piece with
/// the CSS that shows its colour: how the browser's console shows the
/// colours of a terminal line (`%c`). A piece is `(text, css)`; the CSS is
/// empty where no colour is set. Codes other than colours and bold or
/// faint are dropped.
List<(String, String)> ansiToCss(String line) {
  final pieces = <(String, String)>[];
  var colour = '';
  var bold = false;
  var faint = false;
  var start = 0;
  String css() => [
    if (colour.isNotEmpty) 'color: $colour',
    if (colour.isEmpty && faint) 'color: gray',
    if (bold) 'font-weight: bold',
  ].join('; ');
  for (final match in _ansiCode.allMatches(line)) {
    if (match.start > start) {
      pieces.add((line.substring(start, match.start), css()));
    }
    start = match.end;
    final codes = match.group(1)!;
    for (final code in codes.isEmpty ? const ['0'] : codes.split(';')) {
      switch (code) {
        case '0' || '':
          colour = '';
          bold = false;
          faint = false;
        case '1':
          bold = true;
        case '2':
          faint = true;
        case '22':
          bold = false;
          faint = false;
        case '39':
          colour = '';
        default:
          colour = _cssColours[code] ?? colour;
      }
    }
  }
  if (start < line.length) {
    pieces.add((line.substring(start), css()));
  }
  return pieces;
}

final _ansiCode = RegExp('\x1B\\[([0-9;]*)m');

// Colours that read on the light and the dark themes of browser consoles.
const _cssColours = {
  '30': 'gray',
  '31': '#e5534b',
  '32': '#3fa142',
  '33': '#c69026',
  '34': '#4184e4',
  '35': '#b56fd6',
  '36': '#2aa1b3',
  '37': 'inherit',
  '90': 'gray',
  '91': '#ff6a69',
  '92': '#57c75f',
  '93': '#daaa3f',
  '94': '#6ca4f8',
  '95': '#d18ce8',
  '96': '#39c5cf',
  '97': 'inherit',
};
