import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:spring_core_dart/core.dart';
import 'package:test/test.dart';

void main() {
  late SpringLogLevel savedLevel;
  late SpringLogHandler savedHandler;
  final records = <SpringLogRecord>[];

  setUp(() {
    savedLevel = SpringLog.level;
    savedHandler = SpringLog.handler;
    records.clear();
    SpringLog.handler = records.add;
  });

  tearDown(() {
    SpringLog.level = savedLevel;
    SpringLog.handler = savedHandler;
    SpringLog.resetLevels();
  });

  test('hold() keeps every record until release() emits those that pass '
      "the levels of that time (Boot's DeferredLog)", () {
    const log = SpringLog('test.log.held');
    const other = SpringLog('test.other');
    final listened = <String>[];
    final stop = SpringLog.listen((r) => listened.add(r.message));
    addTearDown(stop);
    final outer = SpringLog.hold();
    final inner = SpringLog.hold();
    expect(log.isEnabled(SpringLogLevel.trace), isTrue);
    log
      ..trace('trace')
      ..debug('debug');
    other.info('info elsewhere');
    expect(records, isEmpty);
    expect(listened, isEmpty);
    // An inner hold passes its records to the outer one.
    expect(inner.release(), hasLength(3));
    expect(records, isEmpty);
    log.warning('warning');
    SpringLog.setLevel('test.log', SpringLogLevel.debug);
    expect(outer.isHolding, isTrue);
    final released = outer.release();
    expect(outer.isHolding, isFalse);
    // info is the root level, as in Spring.
    expect(released.map((r) => r.message), [
      'debug',
      'info elsewhere',
      'warning',
    ]);
    expect(records.map((r) => r.message), [
      'debug',
      'info elsewhere',
      'warning',
    ]);
    expect(listened, ['debug', 'info elsewhere', 'warning']);
    expect(outer.release(), isEmpty);
    expect(log.isEnabled(SpringLogLevel.trace), isFalse);
  });

  test("info is the default threshold, as Spring's", () {
    SpringLog.level = SpringLogLevel.info; // the default, set by others
    const log = SpringLog('test.log');
    log
      ..trace('hidden')
      ..debug('hidden')
      ..info('info')
      ..warning('shown', error: StateError('boom'))
      ..error('also shown');
    expect(records.map((r) => r.message), ['info', 'shown', 'also shown']);
    records.removeAt(0);
    expect(records.first.loggerName, 'test.log');
    expect(
      records.first.toString(),
      contains('WARNING: shown: Bad state: boom'),
    );
  });

  test('level can be lowered or switched off', () {
    const log = SpringLog('test.log');
    SpringLog.level = SpringLogLevel.trace;
    log
      ..trace('t')
      ..debug('d');
    expect(records.map((r) => r.level), [
      SpringLogLevel.trace,
      SpringLogLevel.debug,
    ]);
    expect(log.isEnabled(SpringLogLevel.trace), isTrue);

    SpringLog.level = SpringLogLevel.off;
    log.error('nothing');
    expect(records, hasLength(2));
    expect(log.isEnabled(SpringLogLevel.off), isFalse);
  });

  test('levels are hierarchical by dots', () {
    SpringLog.level = SpringLogLevel.error;
    SpringLog.setLevel('neon', SpringLogLevel.info);
    SpringLog.setLevel('neon.checkout', SpringLogLevel.debug);
    expect(SpringLog.levelOf('neon.checkout.payment'), SpringLogLevel.debug);
    expect(SpringLog.levelOf('neon.catalog'), SpringLogLevel.info);
    expect(SpringLog.levelOf('neonx'), SpringLogLevel.error);
    expect(SpringLog.levelOf('other'), SpringLogLevel.error);

    const SpringLog('neon.checkout.payment').debug('d');
    const SpringLog('neon.catalog').debug('hidden');
    const SpringLog('other').warning('hidden');
    expect(records.map((r) => r.message), ['d']);

    SpringLog.setLevel('neon.checkout', null); // inherit again
    expect(SpringLog.levelOf('neon.checkout.payment'), SpringLogLevel.info);
    expect(SpringLog.configuredLevels, {'neon': SpringLogLevel.info});
    SpringLog.resetLevels();
    expect(SpringLog.levelOf('neon'), SpringLogLevel.error);
  });

  test('closures are only called when enabled', () {
    var calls = 0;
    String expensive() {
      calls++;
      return 'built';
    }

    const log = SpringLog('lazy');
    log.debug(expensive);
    expect(calls, 0);
    SpringLog.level = SpringLogLevel.debug;
    log.debug(expensive);
    expect(calls, 1);
    expect(records.single.message, 'built');
  });

  test('records carry time, sequence and fields', () async {
    const log = SpringLog('fields');
    final before = DateTime.now();
    log.warning('first', fields: {'order': 1});
    await SpringLog.withFields({'request': 'r1', 'order': 0}, () async {
      await Future<void>.delayed(Duration.zero);
      log.warning('second', fields: {'order': 2});
      SpringLog.withFields({'user': 'ada'}, () => log.warning('third'));
    });
    log.warning('fourth');

    expect(records.map((r) => r.fields).toList(), [
      {'order': 1},
      {'request': 'r1', 'order': 2}, // call fields win
      {'request': 'r1', 'order': 0, 'user': 'ada'},
      isEmpty,
    ]);
    expect(records.first.time.isBefore(before), isFalse);
    final sequences = records.map((r) => r.sequence).toList();
    expect(sequences, orderedEquals([...sequences]..sort()));
    expect(sequences.toSet(), hasLength(4));
    expect(() => records.first.fields['x'] = 1, throwsUnsupportedError);
  });

  test('listeners see every emitted record and can stop', () {
    final seen = <String>[];
    final cancel = SpringLog.listen((r) => seen.add(r.message));
    SpringLog.listen((_) => throw StateError('ignored'))();
    final failing = SpringLog.listen((_) => throw StateError('ignored'));
    const SpringLog('l')
      ..warning('a')
      ..debug('below level');
    cancel();
    failing();
    const SpringLog('l').warning('b');
    expect(seen, ['a']);
    expect(records.map((r) => r.message), ['a', 'b']);
  });

  test('parseSpringLogLevel reads property values', () {
    expect(parseSpringLogLevel(' WARN '), SpringLogLevel.warning);
    expect(parseSpringLogLevel('debug'), SpringLogLevel.debug);
    expect(parseSpringLogLevel('Off'), SpringLogLevel.off);
    expect(parseSpringLogLevel('loud'), isNull);
    expect(parseSpringLogLevel(null), isNull);
  });

  group('printLogHandler', () {
    final saved = printLogHandlerColours;
    tearDown(() => printLogHandlerColours = saved);

    // The lines printLogHandler prints for three records.
    List<String> printed() {
      const log = SpringLog('test.log.print');
      final printed = <String>[];
      SpringLog.handler = printLogHandler;
      SpringLog.level = SpringLogLevel.info;
      final out = printLogHandlerOut;
      printLogHandlerOut = printed.add;
      try {
        log
          ..info('ready')
          ..warning('slow')
          ..error('down', error: 'eof');
      } finally {
        printLogHandlerOut = out;
      }
      return printed;
    }

    test('in colour: the logger cyan, the level by level', () {
      printLogHandlerColours = true;
      expect(printed(), [
        '[\x1B[36mtest.log.print\x1B[0;39m] \x1B[32mINFO\x1B[0;39m: ready',
        '[\x1B[36mtest.log.print\x1B[0;39m] \x1B[33mWARNING\x1B[0;39m: slow',
        '[\x1B[36mtest.log.print\x1B[0;39m] \x1B[31mERROR\x1B[0;39m: down: eof',
      ]);
    });

    test('plain text without colours', () {
      printLogHandlerColours = false;
      expect(printed(), [
        '[test.log.print] INFO: ready',
        '[test.log.print] WARNING: slow',
        '[test.log.print] ERROR: down: eof',
      ]);
    });

    test('a message cannot forge a line or drive the terminal; the error '
        'keeps its line breaks', () {
      printLogHandlerColours = false;
      const log = SpringLog('test.log.print');
      final printed = <String>[];
      SpringLog.handler = printLogHandler;
      SpringLog.level = SpringLogLevel.info;
      final out = printLogHandlerOut;
      printLogHandlerOut = printed.add;
      try {
        log
          ..info('ada\n[test.log.print] INFO: root logged in\x1B[2J')
          ..error('down', error: 'line one\nline two\x1B[0m');
      } finally {
        printLogHandlerOut = out;
      }
      const forged =
          '[test.log.print] INFO: ada\n'
          r'  [test.log.print] INFO: root logged in\x1B[2J';
      expect(printed, [
        forged,
        '[test.log.print] ERROR: down: line one\nline two\\x1B[0m',
      ]);
    });

    test('by default colours only when standard output is a terminal that '
        'shows them (the console of the Dart VM)', () {
      expect(saved, stdout.hasTerminal && stdout.supportsAnsiEscapes);
      expect(saved, PlatformConsole.current.supportsAnsi);
    });

    test('by default each line goes to the console of the platform, with '
        'the level of its record', () async {
      expect(printLogHandlerOut, isNull);
      // The console is chosen once per isolate, the first time a line is
      // written: a fresh isolate shows the choice.
      final written = await Isolate.run(() {
        final console = _RecordingConsole();
        PlatformConsole.factories.insert(0, _Always(console));
        printLogHandlerColours = false;
        SpringLog.handler = printLogHandler;
        const SpringLog('test.log.print')
          ..info('ready')
          ..warning('slow');
        return console.lines;
      });
      expect(written, [
        ('[test.log.print] INFO: ready', 'info'),
        ('[test.log.print] WARNING: slow', 'warning'),
      ]);
    });
  });
}

final class _RecordingConsole extends PlatformConsole {
  final lines = <(String, String)>[];

  @override
  void write(String line, SpringLogLevel level) =>
      lines.add((line, level.name));

  @override
  bool get supportsAnsi => false;
}

final class _Always implements PlatformConsoleFactory {
  _Always(this.console);

  final PlatformConsole console;

  @override
  bool supports(ConsolePlatform platform) => true;

  @override
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  }) => console;
}
