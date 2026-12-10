// The console of each platform, chosen by PlatformConsole.select over
// described platforms (a test cannot run as a Flutter release build on a
// phone), the native logs' priorities and pieces through fake writers,
// the browser's CSS for ANSI colours, and the default of printLogHandler.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:spring_core_dart/core.dart';
import 'package:spring_core_dart/src/core/log_console.dart' show ansiToCss;
import 'package:spring_core_dart/src/core/log_console_io.dart';
import 'package:test/test.dart';

const _androidRelease = ConsolePlatform(
  operatingSystem: 'android',
  flutter: true,
  release: true,
);

void main() {
  group('PlatformConsole.select', () {
    test('standard output on the Dart VM and in an executable', () {
      for (final platform in const [
        ConsolePlatform(operatingSystem: 'linux'),
        ConsolePlatform(operatingSystem: 'macos', release: true),
        ConsolePlatform(operatingSystem: 'windows'),
      ]) {
        final console = PlatformConsole.select(platform);
        expect(console, isA<StandardOutputConsole>(), reason: '$platform');
        expect((console as StandardOutputConsole).sink, same(stdout));
        expect(
          (PlatformConsole.select(
            platform,
            standardError: true,
          ) as StandardOutputConsole).sink,
          same(stderr),
        );
      }
    });

    test('print with colours in a Flutter debug or profile build, without '
        'them on iOS, whose log shows ESC as text', () {
      final android = PlatformConsole.select(
        const ConsolePlatform(operatingSystem: 'android', flutter: true),
      );
      expect(android, isA<PrintConsole>());
      expect(android.supportsAnsi, isTrue);
      expect(android.escapesAnsi, isFalse);

      final ios = PlatformConsole.select(
        const ConsolePlatform(operatingSystem: 'ios', flutter: true),
      );
      expect(ios, isA<PrintConsole>());
      expect(ios.supportsAnsi, isFalse);
      expect(ios.escapesAnsi, isTrue);
    });

    test('logcat in a Flutter release build on Android, the unified '
        'system log on iOS and macOS, print elsewhere', () {
      expect(
        PlatformConsole.select(
          const ConsolePlatform(
            operatingSystem: 'android',
            flutter: true,
            release: true,
          ),
          from: [AndroidLogConsoleFactory(writer: (_, _, _) {})],
        ),
        isA<AndroidLogConsole>(),
      );
      for (final system in ['ios', 'macos']) {
        expect(
          PlatformConsole.select(
            ConsolePlatform(
              operatingSystem: system,
              flutter: true,
              release: true,
            ),
            from: [
              AndroidLogConsoleFactory(writer: (_, _, _) {}),
              SystemLogConsoleFactory(writer: (_, _, _) {}),
            ],
          ),
          isA<SystemLogConsole>(),
        );
      }
      final linux = PlatformConsole.select(
        const ConsolePlatform(
          operatingSystem: 'linux',
          flutter: true,
          release: true,
        ),
      );
      expect(linux, isA<PrintConsole>());
      expect(linux.supportsAnsi, isFalse);
    });

    test('the built-in factories cover the native logs before print and '
        'print before standard output', () {
      expect(PlatformConsole.factories.map((f) => f.runtimeType), [
        AndroidLogConsoleFactory,
        SystemLogConsoleFactory,
        FlutterPrintConsoleFactory,
        StandardOutputConsoleFactory,
      ]);
    });

    test('a factory of the application inserted first takes its platform '
        'over; print where no factory supports the platform', () {
      final lines = <String>[];
      final factories = [
        _WindowsReleaseFactory(lines.add),
        ...PlatformConsole.factories,
      ];
      const windowsRelease = ConsolePlatform(
        operatingSystem: 'windows',
        flutter: true,
        release: true,
      );
      PlatformConsole.select(
        windowsRelease,
        from: factories,
      ).write('ready', SpringLogLevel.info);
      expect(lines, ['INFO ready']);
      expect(
        PlatformConsole.select(
          const ConsolePlatform(operatingSystem: 'linux', flutter: true),
          from: factories,
        ),
        isA<PrintConsole>(),
      );
      expect(
        PlatformConsole.select(
          const ConsolePlatform(operatingSystem: 'browser', web: true),
          from: const [],
        ),
        isA<PrintConsole>(),
      );
    });

    test('this isolate gets its console once: standard output on the VM', () {
      expect(PlatformConsole.current, same(PlatformConsole.current));
      expect(PlatformConsole.current, isA<StandardOutputConsole>());
      expect(
        (PlatformConsole.standardError as StandardOutputConsole).sink,
        same(stderr),
      );
      expect(ConsolePlatform.current.flutter, isFalse);
      expect(ConsolePlatform.current.web, isFalse);
      expect(
        ConsolePlatform.current.operatingSystem,
        Platform.operatingSystem,
      );
    });
  });

  group('AndroidLogConsole', () {
    test('each level its priority, tagged flutter as Flutter print', () {
      final entries = <(int, String, String)>[];
      final console = AndroidLogConsole((p, t, x) => entries.add((p, t, x)));
      for (final level in SpringLogLevel.values) {
        console.write(level.name, level);
      }
      expect(entries, [
        (2, 'flutter', 'trace'),
        (3, 'flutter', 'debug'),
        (4, 'flutter', 'info'),
        (5, 'flutter', 'warning'),
        (6, 'flutter', 'error'),
        (6, 'flutter', 'off'),
      ]);
      expect(console.supportsAnsi, isFalse);
      expect(console.escapesAnsi, isTrue);
    });

    test('a record longer than an entry goes in several, cut at its line '
        'breaks', () {
      final entries = <String>[];
      final stack = List.generate(200, (i) => '#$i  frame.dart:$i:1').join(
        '\n',
      );
      AndroidLogConsole(
        (_, _, text) => entries.add(text),
      ).write('down\n$stack', SpringLogLevel.error);
      expect(entries.length, greaterThan(1));
      expect(entries.join('\n'), 'down\n$stack');
      for (final entry in entries) {
        expect(entry.length, lessThanOrEqualTo(AndroidLogConsole.entryLimit));
      }
    });
  });

  group('SystemLogConsole', () {
    test('trace and debug at LOG_INFO (LOG_DEBUG would be dropped), info at '
        'LOG_NOTICE, warnings at LOG_WARNING, errors at LOG_ERR', () {
      final entries = <(int, String)>[];
      final console = SystemLogConsole((p, _, x) => entries.add((p, x)));
      for (final level in SpringLogLevel.values) {
        console.write(level.name, level);
      }
      expect(entries, [
        (6, 'trace'),
        (6, 'debug'),
        (5, 'info'),
        (4, 'warning'),
        (3, 'error'),
        (3, 'off'),
      ]);
      expect(console.supportsAnsi, isFalse);
      expect(console.escapesAnsi, isTrue);
    });
  });

  group('inAnotherIsolate', () {
    test('standard error is made again in another isolate, writing to its '
        'standard error', () async {
      final make = StandardOutputConsole(stderr).inAnotherIsolate!;
      final made = await Isolate.run(() {
        final console = make();
        return console is StandardOutputConsole &&
            identical(console.sink, stderr);
      });
      expect(made, isTrue);
      expect(StandardOutputConsole(stdout).inAnotherIsolate, isNotNull);
    });

    test('print keeps its colours there; a function of yours stays in its '
        'isolate', () async {
      final make = const PrintConsole(
        supportsAnsi: true,
        escapesAnsi: true,
      ).inAnotherIsolate!;
      final colours = await Isolate.run(() {
        final console = make();
        return (console.supportsAnsi, console.escapesAnsi);
      });
      expect(colours, (true, true));
      expect(PrintConsole(print: (_) {}).inAnotherIsolate, isNull);
    });

    test('the native logs with a writer of yours stay in its isolate', () {
      expect(AndroidLogConsole((_, _, _) {}).inAnotherIsolate, isNull);
      expect(SystemLogConsole((_, _, _) {}).inAnotherIsolate, isNull);
      expect(
        AndroidLogConsoleFactory(
          writer: (_, _, _) {},
        ).create(_androidRelease, standardError: false).inAnotherIsolate,
        isNull,
      );
    });
  });

  group('splitForNativeLog', () {
    test('a text that fits is one piece', () {
      expect(splitForNativeLog('ready', 10), ['ready']);
      expect(splitForNativeLog('', 10), ['']);
    });

    test('lines gather in a piece up to the limit', () {
      expect(splitForNativeLog('aaaa\nbbbb\ncccc', 9), ['aaaa\nbbbb', 'cccc']);
    });

    test('a line longer than a piece is cut between characters, never '
        'inside one of several bytes', () {
      // 'é' is 2 bytes, '€' 3, '𝄞' 4.
      final pieces = splitForNativeLog('éééé€€𝄞𝄞', 7);
      expect(pieces.join(), 'éééé€€𝄞𝄞');
      for (final piece in pieces) {
        expect(utf8.encode(piece).length, lessThanOrEqualTo(7), reason: piece);
      }
      expect(pieces, ['ééé', 'é€', '€𝄞', '𝄞']);
    });
  });

  group('ansiToCss', () {
    test('cuts where the colour changes and gives each piece its CSS', () {
      expect(
        ansiToCss(
          '[\x1B[36mtest.log\x1B[0;39m] \x1B[33mWARNING\x1B[0;39m: slow',
        ),
        [
          ('[', ''),
          ('test.log', 'color: #2aa1b3'),
          ('] ', ''),
          ('WARNING', 'color: #c69026'),
          (': slow', ''),
        ],
      );
    });

    test('bold and faint stay until 22 or a reset', () {
      expect(ansiToCss('\x1B[1;31mdown\x1B[22m still red\x1B[0m plain'), [
        ('down', 'color: #e5534b; font-weight: bold'),
        (' still red', 'color: #e5534b'),
        (' plain', ''),
      ]);
      expect(ansiToCss('\x1B[2mfaint\x1B[39m'), [('faint', 'color: gray')]);
    });

    test('a line without codes is one piece without CSS', () {
      expect(ansiToCss('plain'), [('plain', '')]);
    });
  });

  group('printLogHandler', () {
    test('writes to the console of the platform unless printLogHandlerOut '
        'is set, coloured where that console shows colours', () {
      expect(printLogHandlerOut, isNull);
      expect(printLogHandlerColours, PlatformConsole.current.supportsAnsi);
      expect(
        PlatformConsole.current.supportsAnsi,
        stdout.hasTerminal && stdout.supportsAnsiEscapes,
      );
    });
  });
}

final class _WindowsReleaseFactory implements PlatformConsoleFactory {
  _WindowsReleaseFactory(this.out);

  final void Function(String line) out;

  @override
  bool supports(ConsolePlatform platform) =>
      platform.flutter &&
      platform.release &&
      platform.operatingSystem == 'windows';

  @override
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  }) => _LevelConsole(out);
}

final class _LevelConsole extends PlatformConsole {
  _LevelConsole(this.out);

  final void Function(String line) out;

  @override
  void write(String line, SpringLogLevel level) =>
      out('${level.name.toUpperCase()} $line');

  @override
  bool get supportsAnsi => false;
}
