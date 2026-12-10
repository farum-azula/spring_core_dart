import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:spring_core_dart/src/core/log.dart';
import 'package:spring_core_dart/src/core/log_console.dart';

/// The platform this code runs on: a browser (a page or a worker), or
/// another JavaScript or WebAssembly host, such as an edge function's.
ConsolePlatform currentConsolePlatform() => ConsolePlatform(
  operatingSystem: _browser() ? 'browser' : 'javascript',
  // Not redundant: only false where analyzed (the VM).
  // ignore: avoid_redundant_argument_values
  flutter: const bool.fromEnvironment('dart.library.ui'),
  // Not redundant: only false where analyzed (JIT).
  // ignore: avoid_redundant_argument_values
  release: const bool.fromEnvironment('dart.vm.product'),
  web: true,
);

// Every browser's user agent starts so, in a page and in a worker; Deno,
// Node.js, Bun and edge runtimes name themselves.
bool _browser() {
  final navigator = globalContext.getProperty<JSObject?>('navigator'.toJS);
  final agent = navigator?.getProperty<JSAny?>('userAgent'.toJS);
  return agent.isA<JSString>() &&
      (agent! as JSString).toDart.startsWith('Mozilla/');
}

/// The consoles of the web: the JavaScript console.
List<PlatformConsoleFactory> builtInConsoleFactories() => const [
  BrowserConsoleFactory(),
];

/// The JavaScript console of a browser or of another host:
/// [BrowserConsole], with CSS colours in a browser only.
final class BrowserConsoleFactory implements PlatformConsoleFactory {
  /// The factory.
  const BrowserConsoleFactory();

  @override
  bool supports(ConsolePlatform platform) => platform.web;

  @override
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  }) => BrowserConsole(css: platform.operatingSystem == 'browser');
}

/// Writes each record with the JavaScript console's method of its level:
/// `console.debug` for trace and debug, `console.info`, `console.warn`,
/// `console.error`, so the console's level filter works on them. With
/// [css], ANSI colours in a line become CSS (`%c`), so the logger and the
/// level are coloured as in a terminal; without it (an edge function,
/// whose log is text) a line is written as it is.
final class BrowserConsole extends PlatformConsole {
  /// The console, colouring with CSS when [css] (in a browser).
  const BrowserConsole({this.css = true});

  /// Whether ANSI colours become CSS: the developer tools of a browser
  /// show them; the log of another host would show the CSS as text.
  final bool css;

  @override
  void write(String line, SpringLogLevel level) {
    final method = switch (level) {
      SpringLogLevel.trace || SpringLogLevel.debug => 'debug',
      SpringLogLevel.info => 'info',
      SpringLogLevel.warning => 'warn',
      SpringLogLevel.error || SpringLogLevel.off => 'error',
    };
    final console = globalContext['console'];
    if (console == null) {
      return;
    }
    // A line alone is never read as a format: `%s` in it stays text.
    if (!css || !line.contains('\x1B')) {
      (console as JSObject).callMethodVarArgs(method.toJS, [line.toJS]);
      return;
    }
    final pieces = ansiToCss(line);
    final format = StringBuffer();
    final arguments = <JSAny?>[];
    for (final (text, css) in pieces) {
      format.write('%c%s');
      arguments
        ..add(css.toJS)
        ..add(text.toJS);
    }
    (console as JSObject).callMethodVarArgs(method.toJS, [
      format.toString().toJS,
      ...arguments,
    ]);
  }

  @override
  bool get supportsAnsi => css;

  // A log of text (an edge function's) shows the codes as they are.
  @override
  bool get escapesAnsi => !css;

  /// The same console, with or without CSS, in another isolate (a web
  /// worker of the same program).
  @override
  PlatformConsole Function() get inAnotherIsolate =>
      css ? _browserConsole : _textConsole;
}

PlatformConsole _browserConsole() => const BrowserConsole();

PlatformConsole _textConsole() => const BrowserConsole(css: false);
