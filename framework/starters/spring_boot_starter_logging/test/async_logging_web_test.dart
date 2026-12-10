// logging.async.enabled in a browser, where no isolate can be started:
// the console is written on the next turn of the event loop.
//
//   dart test -p chrome test/async_logging_web_test.dart
//   dart test -p chrome -c dart2wasm test/async_logging_web_test.dart
@TestOn('browser')
library;

import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';
import 'package:test/test.dart';

const log = SpringLog('neon.shop');

final class _RecordingConsole extends PlatformConsole {
  final lines = <String>[];

  @override
  void write(String line, SpringLogLevel level) =>
      lines.add('${level.name} $line');

  @override
  bool get supportsAnsi => false;
}

final class _RecordingConsoleFactory implements PlatformConsoleFactory {
  const _RecordingConsoleFactory(this.console);

  final _RecordingConsole console;

  @override
  bool supports(ConsolePlatform platform) => true;

  @override
  PlatformConsole create(
    ConsolePlatform platform, {
    required bool standardError,
  }) => console;
}

void main() {
  // Before anything asks for the console of this page.
  final recording = _RecordingConsole();
  PlatformConsole.factories.insert(0, _RecordingConsoleFactory(recording));

  test('the records of one turn are written on the next, in order, with '
      'their levels', () async {
    final system = LoggingSystem.instance;
    addTearDown(() {
      system
        ..uninstall()
        ..asyncEnabled = false;
    });
    system
      ..asyncEnabled = true
      ..configure(
        StandardEnvironment(systemEnvironment: const {})
          ..propertySources.addFirst(
            const MapPropertySource('test', {
              'logging.pattern.console': '%m',
              'spring.output.ansi.enabled': 'never',
            }),
          ),
      )
      ..install();
    expect(system.console.output, same(recording));
    log
      ..info('order placed')
      ..warning('stock low');
    expect(recording.lines, isEmpty, reason: 'not on the logging call');
    await Future<void>.delayed(Duration.zero);
    expect(recording.lines, ['info order placed', 'warning stock low']);
  });
}
