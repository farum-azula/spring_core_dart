// The browser's console (dart2js and dart2wasm) over a recording
// `console`: the method of each level, ANSI colours as `%c` CSS, a line
// that is never read as a format, a host without CSS, and the console
// this page gets.
//
//   dart test -p chrome test/core/log_console_web_test.dart
//   dart test -p chrome -c dart2wasm test/core/log_console_web_test.dart
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart/src/core/log_console_web.dart';
import 'package:test/test.dart';

JSFunction _function(List<String> parameters, String body) =>
    (globalContext['Function']! as JSFunction).callAsConstructorVarArgs([
      for (final parameter in parameters) parameter.toJS,
      body.toJS,
    ]);

// Replaces the console's methods with ones that keep their arguments in
// `globalThis.loggedCalls`; the returned function puts them back.
JSFunction _recordConsole() =>
    _function([], '''
  globalThis.loggedCalls = [];
  const kept = {};
  for (const method of ['debug', 'info', 'warn', 'error', 'log']) {
    kept[method] = console[method];
    console[method] = (...args) =>
      globalThis.loggedCalls.push([method, ...args.map(String)]);
  }
  return () => Object.assign(console, kept);
''').callAsFunction()!
        as JSFunction;

List<List<String>> _calls() => [
  for (final call in (globalContext['loggedCalls']! as JSArray).toDart)
    [for (final part in (call! as JSArray).toDart) (part! as JSString).toDart],
];

void main() {
  late JSFunction restore;
  setUp(() => restore = _recordConsole());
  tearDown(() => restore.callAsFunction());

  test('each level its console method, so the level filter of the '
      'developer tools works on the records', () {
    const console = BrowserConsole();
    for (final level in SpringLogLevel.values) {
      console.write(level.name, level);
    }
    expect(_calls(), [
      ['debug', 'trace'],
      ['debug', 'debug'],
      ['info', 'info'],
      ['warn', 'warning'],
      ['error', 'error'],
      ['error', 'off'],
    ]);
  });

  test('ANSI colours become %c CSS, the text of each piece a %s argument, '
      'so a % in the text stays text', () {
    const BrowserConsole().write(
      '[\x1B[36mtest.log\x1B[0;39m] \x1B[33mWARNING\x1B[0;39m: 100%s done',
      SpringLogLevel.warning,
    );
    expect(_calls(), [
      [
        'warn',
        '%c%s%c%s%c%s%c%s%c%s',
        '',
        '[',
        'color: #2aa1b3',
        'test.log',
        '',
        '] ',
        'color: #c69026',
        'WARNING',
        '',
        ': 100%s done',
      ],
    ]);
  });

  test('a line without colours is the only argument, never a format', () {
    const BrowserConsole().write('100%c of %s', SpringLogLevel.info);
    expect(_calls(), [
      ['info', '100%c of %s'],
    ]);
  });

  test('without CSS (a host whose log is text) a line goes as it is', () {
    const BrowserConsole(css: false).write(
      '\x1B[32mINFO\x1B[0;39m ready',
      SpringLogLevel.info,
    );
    expect(_calls(), [
      ['info', '\x1B[32mINFO\x1B[0;39m ready'],
    ]);
  });

  test('a page gets the browser console with colours, and printLogHandler '
      'colours by default', () {
    expect(ConsolePlatform.current.web, isTrue);
    expect(ConsolePlatform.current.operatingSystem, 'browser');
    expect(PlatformConsole.current, isA<BrowserConsole>());
    expect(PlatformConsole.current.supportsAnsi, isTrue);
    expect(PlatformConsole.current.escapesAnsi, isFalse);
    expect(printLogHandlerColours, isTrue);
    expect(printLogHandlerOut, isNull);
  });

  test('an edge host gets the console without CSS', () {
    final console = PlatformConsole.select(
      const ConsolePlatform(operatingSystem: 'javascript', web: true),
    );
    expect(console, isA<BrowserConsole>());
    expect((console as BrowserConsole).css, isFalse);
    expect(console.supportsAnsi, isFalse);
    expect(console.escapesAnsi, isTrue);
  });
}
