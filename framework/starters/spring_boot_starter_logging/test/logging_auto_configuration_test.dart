import 'package:spring_boot_starter_logging/spring_auto_configuration.dart';
import 'package:spring_boot_starter_logging/spring_boot_starter_logging.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

class CollectingAppender extends LogAppender {
  final messages = <String>[];

  @override
  void write(SpringLogRecord record) => messages.add(record.message);
}

class BrokenAppender extends LogAppender {
  @override
  void write(SpringLogRecord record) => throw StateError('broken');
}

const log = SpringLog('neon.shop');

// A console that shows ANSI colours, or one that would show the codes as
// text (a file, a pipe).
final class AnsiConsole extends PlatformConsole {
  const AnsiConsole({required this.supportsAnsi});

  @override
  final bool supportsAnsi;

  @override
  void write(String line, SpringLogLevel level) {}
}

void main() {
  final runner = const ApplicationContextRunner()
      .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
      .withPropertyValues([
        'logging.pattern.console=%-5p [%logger] %m%X',
        'spring.output.ansi.enabled=never',
      ]);
  final system = LoggingSystem.instance;
  final console = <String>[];
  late SpringLogLevel savedLevel;

  setUp(() {
    savedLevel = SpringLog.level;
    console.clear();
    system
      ..console.out = console.add
      ..buffer.clear();
  });
  tearDown(() {
    SpringLog.level = savedLevel;
    SpringLog.resetLevels();
  });

  test('installs the logging system behind SpringLog', () {
    final previous = SpringLog.handler;
    runner.run((context) {
      expect(context, hasSingleBean<LoggingSystem>());
      expect(context.getBean<LogBuffer>(), same(system.buffer));
      expect(system.isInstalled, isTrue);
      expect(SpringLog.level, SpringLogLevel.info); // Boot's default root

      log
        ..info('order placed', fields: {'order': 7})
        ..debug('hidden');
    });
    expect(console, ['INFO  [neon.shop] order placed {order=7}']);
    expect(system.buffer.records.single.fields, {'order': 7});
    // Closing the context restores the previous handler.
    expect(system.isInstalled, isFalse);
    expect(SpringLog.handler, previous);
  });

  test('logging.* properties', () {
    SpringLog.setLevel('neon.shop', SpringLogLevel.debug);
    runner
        .withPropertyValues([
          'logging.level.root=warn',
          'logging.pattern.console=%p|%m',
          'logging.threshold.console=info',
          'logging.buffer.capacity=2',
          'logging.threshold.buffer=debug',
        ])
        .run((context) {
          expect(context.hasFailed, isFalse);
          // Root set: left to spring_boot_dart, not reset to info.
          expect(SpringLog.level, savedLevel);
          log
            ..debug('d1')
            ..info('i1')
            ..warning('w1');
        });
    expect(console, ['INFO|i1', 'WARN|w1']);
    expect(system.buffer.capacity, 2);
    expect(system.buffer.records.map((r) => r.message), ['i1', 'w1']);
    system
      ..buffer.capacity = 1000
      ..buffer.threshold = SpringLogLevel.trace
      ..console.threshold = SpringLogLevel.trace;
  });

  test('console and buffer can be switched off', () {
    runner
        .withPropertyValues([
          'logging.console.enabled=false',
          'logging.buffer.enabled=false',
        ])
        .run((context) => log.warning('nowhere'));
    expect(console, isEmpty);
    expect(system.buffer.isEmpty, isTrue);
    system
      ..consoleEnabled = true
      ..bufferEnabled = true;
  });

  test('logging.enabled=false leaves SpringLog alone', () {
    runner.withPropertyValues(['logging.enabled=false']).run((context) {
      expect(context, doesNotHaveBean<LoggingSystem>());
      expect(context, doesNotHaveBean<LoggingSystemInitializer>());
      expect(system.isInstalled, isFalse);
    });
  });

  test('bad configuration fails the start', () {
    runner
        .withPropertyValues(['logging.pattern.console=%m %bogus'])
        .run((context) => expect(context, hasFailed()));
    runner
        .withPropertyValues([r'logging.pattern.console=${NOPE} %m'])
        .run((context) => expect(context, hasFailed()));
    runner
        .withPropertyValues(['spring.output.ansi.enabled=sometimes'])
        .run((context) => expect(context, hasFailed()));
    runner
        .withPropertyValues(['logging.buffer.capacity=many'])
        .run((context) => expect(context, hasFailed()));
    runner
        .withPropertyValues(['logging.threshold.console=loud'])
        .run((context) => expect(context, hasFailed()));
    expect(system.isInstalled, isFalse);
  });

  test('custom appenders; a broken one does not stop the others', () {
    final collecting = CollectingAppender();
    final broken = BrokenAppender();
    system
      ..addAppender(broken)
      ..addAppender(collecting);
    addTearDown(() {
      system
        ..removeAppender(broken)
        ..removeAppender(collecting);
    });
    runner.run((context) => log.info('to all'));
    expect(collecting.messages, ['to all']);
    expect(console, ['INFO  [neon.shop] to all']);
    expect(system.removeAppender(collecting), isTrue);
    expect(system.removeAppender(collecting), isFalse);
  });

  test('a LogAppender bean is added as it is created and removed as its '
      "context closes; the starter's own outputs are not added twice", () {
    late CollectingAppender appender;
    runner
        .withBean<CollectingAppender>(() => appender = CollectingAppender())
        .run((
          context,
        ) {
          expect(system.appenders, contains(appender));
          expect(
            system.appenders.where(
              (output) => identical(output, system.buffer),
            ),
            hasLength(1),
            reason: 'the logBuffer bean is the buffer already',
          );
          log.info('to the bean');
        });
    expect(appender.messages, ['to the bean']);
    expect(system.appenders, isNot(contains(appender)));
  });

  test('an appender added already is not added again by its bean', () {
    final appender = CollectingAppender();
    system.addAppender(appender);
    addTearDown(() => system.removeAppender(appender));
    runner.withBean<CollectingAppender>(() => appender).run((context) {
      expect(system.appenders.where((output) => output == appender), [
        appender,
      ]);
      log.info('once');
    });
    expect(appender.messages, ['once']);
  });

  test('runtime level changes (like /actuator/loggers)', () {
    runner.run((context) {
      final logging = context.getBean<LoggingSystem>()
        ..setLogLevel('neon', SpringLogLevel.debug);
      expect(logging.levelOf('neon.shop'), SpringLogLevel.debug);
      expect(logging.loggerLevels, {'neon': SpringLogLevel.debug});
      log.debug('now visible');
      logging.rootLevel = SpringLogLevel.error;
      expect(logging.rootLevel, SpringLogLevel.error);
    });
    expect(console, ['DEBUG [neon.shop] now visible']);
  });

  test('without Boot: configure and install by hand', () {
    final environment = StandardEnvironment(systemEnvironment: const {})
      ..propertySources.addFirst(
        const MapPropertySource('p', {
          'logging.level.root': 'debug',
          'logging.pattern.console': '%-5p [%logger] %m%X',
          'spring.output.ansi.enabled': 'never',
        }),
      );
    SpringLog.level = SpringLogLevel.debug;
    system
      ..configure(environment)
      ..install()
      ..install(); // idempotent
    addTearDown(system.uninstall);
    log.debug('by hand');
    expect(SpringLog.level, SpringLogLevel.debug); // root configured: kept
    expect(console, ['DEBUG [neon.shop] by hand']);
  });

  group("Spring Boot's console line", () {
    final boot = const ApplicationContextRunner()
        .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
        .withPropertyValues(['spring.output.ansi.enabled=never']);

    test('the default pattern, with spring.application.name', () {
      boot
          .withPropertyValues(['spring.application.name=shop'])
          .run((context) => log.info('order placed', fields: {'order': 7}));
      expect(
        console.single,
        matches(
          RegExp(
            r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}(Z|[+-]\d\d:\d\d)  INFO '
            r'\d+ --- \[shop\] \[.{15}\] neon\.shop {32}: order placed '
            r'\{order=7\}$',
          ),
        ),
      );
    });

    test('logging.pattern.dateformat, logging.pattern.level and '
        'logging.include-application-name', () {
      boot
          .withPropertyValues([
            'spring.application.name=shop',
            'logging.include-application-name=false',
            'logging.pattern.dateformat=HH:mm',
            'logging.pattern.level=%-5level',
          ])
          .run((context) => log.info('x'));
      expect(
        console.single,
        matches(
          RegExp(r'^\d\d:\d\d INFO  \d+ --- \[.{15}\] neon\.shop {32}: x$'),
        ),
      );
    });

    test(r'patterns are read as written: ${PID}, ${spring...}, %clr', () {
      boot
          .withPropertyValues([
            'spring.application.name=shop',
            // One element, split for the line width.
            // ignore: no_adjacent_strings_in_list
            r'logging.pattern.console=${PID:-} ${spring.application.name} '
                '%clr(%m){red}',
          ])
          .run((context) => log.info('x'));
      expect(console.single, matches(RegExp(r'^\d+ shop x$')));
      console.clear();
      boot
          .withPropertyValues([
            'spring.output.ansi.enabled=always',
            'logging.pattern.console=%clr(%m){red}',
          ])
          .run((context) => log.info('x'));
      expect(console.single, '\x1B[31mx\x1B[0;39m');
    });
  });

  group('spring.output.ansi.enabled: detect by default', () {
    final coloured = const ApplicationContextRunner().withAutoConfiguration(
      springBootStarterLoggingAutoConfiguration,
    );

    // The console the lines are written for: one that shows colours (a
    // terminal), or not (a file, a pipe).
    void consoleShowing({required bool colours}) {
      final previous = system.console.output;
      system.console.output = AnsiConsole(supportsAnsi: colours);
      addTearDown(() => system.console.output = previous);
    }

    test('on a console that shows colours, a pattern without colours gets '
        "Spring Boot's", () {
      consoleShowing(colours: true);
      coloured
          .withPropertyValues(['logging.pattern.console=%d{HH} %5p %logger %m'])
          .run((context) => log.warning('x'));
      expect(
        console.single,
        matches(
          RegExp(
            r'^\x1B\[2m\d\d\x1B\[0;39m \x1B\[33m WARN\x1B\[0;39m '
            r'\x1B\[36mneon\.shop\x1B\[0;39m x$',
          ),
        ),
      );
    });

    test('a pattern with its own colours keeps them only', () {
      consoleShowing(colours: true);
      coloured
          .withPropertyValues(['logging.pattern.console=%p %clr(%m){red}'])
          .run((context) => log.info('x'));
      expect(console.single, 'INFO \x1B[31mx\x1B[0;39m');
    });

    test("Spring Boot's pattern", () {
      consoleShowing(colours: true);
      coloured.run((context) => log.info('x'));
      expect(console.single, contains('\x1B[32m INFO\x1B[0;39m'));
    });

    test('on a file or a pipe, plain text: no escape code at all', () {
      consoleShowing(colours: false);
      coloured
          .withPropertyValues(['logging.pattern.console=%p %logger %m'])
          .run((context) => log.info('x'));
      expect(console.single, 'INFO neon.shop x');
      console.clear();
      coloured.run((context) => log.info('x'));
      expect(console.single, isNot(contains('\x1B')));
    });

    test('always colours on any console; never on none', () {
      consoleShowing(colours: false);
      coloured
          .withPropertyValues([
            'logging.pattern.console=%p %m',
            'spring.output.ansi.enabled=always',
          ])
          .run((context) => log.info('x'));
      expect(console.single, '\x1B[32mINFO\x1B[0;39m x');
      console.clear();
      consoleShowing(colours: true);
      coloured
          .withPropertyValues([
            'logging.pattern.console=%p %m',
            'spring.output.ansi.enabled=never',
          ])
          .run((context) => log.info('x'));
      expect(console.single, 'INFO x');
    });

    test('a ConsoleAppender made in code colours as its console shows', () {
      expect(
        ConsoleAppender(output: const AnsiConsole(supportsAnsi: true))
            .pattern
            .ansi,
        isTrue,
      );
      expect(
        ConsoleAppender(output: const AnsiConsole(supportsAnsi: false))
            .pattern
            .ansi,
        isFalse,
      );
    });
  });

  group('logging.message.max-length', () {
    test('a longer message is cut there, and says how much was left out; '
        'the rest of the record stays', () {
      runner.withPropertyValues(['logging.message.max-length=10']).run((
        context,
      ) {
        log.error('0123456789abcdef', error: 'boom', fields: {'order': 7});
      });
      expect(
        console.single,
        'ERROR [neon.shop] 0123456789...[cut 6 characters] {order=7}\nboom',
      );
      final record = system.buffer.records.last;
      expect(record.message, '0123456789...[cut 6 characters]');
      expect(record.error, 'boom');
      expect(record.fields, {'order': 7});
    });

    test('a surrogate pair at the cut is kept whole', () {
      runner.withPropertyValues(['logging.message.max-length=10']).run((
        context,
      ) {
        log.info('abcdefghi\u{1F600}xyz');
      });
      expect(
        system.buffer.records.last.message,
        'abcdefghi...[cut 5 characters]',
      );
    });

    test('8192 characters by default: such a message is whole, a longer one '
        'cut', () {
      runner.run((context) {
        log
          ..info('x' * 8192)
          ..info('y' * 8193);
      });
      final records = system.buffer.records;
      expect(records[records.length - 2].message, 'x' * 8192);
      expect(records.last.message, '${'y' * 8192}...[cut 1 character]');
    });

    test('below 1 fails the start', () {
      runner
          .withPropertyValues(['logging.message.max-length=0'])
          .run((context) => expect(context, hasFailed()));
      expect(() => system.maxMessageLength = 0, throwsArgumentError);
    });
  });

  test('ROOT in any case is the root logger; setLogLevel', () {
    final environment = StandardEnvironment(systemEnvironment: const {})
      ..propertySources.addFirst(
        const MapPropertySource('p', {
          'logging.level.ROOT': 'error',
          'logging.level.neon': 'debug',
        }),
      );
    SpringApplication.applyLoggingLevels(environment);
    expect(SpringLog.level, SpringLogLevel.error);
    expect(SpringLog.configuredLevels, {'neon': SpringLogLevel.debug});
    system.configure(environment); // root configured: not reset to info
    expect(SpringLog.level, SpringLogLevel.error);

    system.setLogLevel('root', SpringLogLevel.warning);
    expect(SpringLog.level, SpringLogLevel.warning);
    system.setLogLevel('Root', SpringLogLevel.trace);
    expect(system.levelOf('ROOT'), SpringLogLevel.trace);
    system.setLogLevel(null, SpringLogLevel.info);
    expect(system.rootLevel, SpringLogLevel.info);
    expect(
      () => system.setLogLevel(LoggingSystem.rootLoggerName, null),
      throwsArgumentError,
    );
    system
      ..setLogLevel('neon.shop', SpringLogLevel.error)
      ..setLogLevel('neon.shop', null); // inherits again
    expect(system.levelOf('neon.shop'), SpringLogLevel.debug);
    expect(system.loggerLevels, {'neon': SpringLogLevel.debug});
  });

  group('logging.console.record-bar', () {
    final failure = StackTrace.fromString('#0 pay (checkout.dart:1)\n#1 main');

    test('is off by default', () {
      runner.run((context) => log.info('a\nb'));
      expect(console.single, 'INFO  [neon.shop] a\n  b');
      expect(system.console.recordBar, isFalse);
    });

    test('marks every line: the message, the error and the stack trace', () {
      runner
          .withPropertyValues(['logging.console.record-bar=true'])
          .run(
            (context) => log.error(
              'payment\nfailed',
              error: StateError('timeout'),
              stackTrace: failure,
            ),
          );
      expect(
        console.single,
        '▌ ERROR [neon.shop] payment\n'
        '▌   failed\n'
        '▌ Bad state: timeout\n'
        '▌ #0 pay (checkout.dart:1)\n'
        '▌ #1 main',
      );
      expect(system.console.recordBar, isTrue);
    });

    test('a custom pattern: the bar comes after the formatting', () {
      runner
          .withPropertyValues([
            'logging.console.record-bar=true',
            'logging.pattern.console=<%m>%n%ex{1}',
          ])
          .run(
            (context) =>
                log.warning('x\ny', error: 'cause', stackTrace: failure),
          );
      expect(
        console.single,
        '▌ <x\n▌   y>\n▌ cause\n▌ #0 pay (checkout.dart:1)',
      );
    });

    test("with colours, the level's colour of the pattern", () {
      SpringLog.setLevel('neon.shop', SpringLogLevel.trace);
      const ApplicationContextRunner()
          .withAutoConfiguration(springBootStarterLoggingAutoConfiguration)
          .withPropertyValues([
            'logging.console.record-bar=true',
            'logging.pattern.console=%clr(%p) %m',
            'spring.output.ansi.enabled=always',
          ])
          .run((context) {
            log
              ..error('e\ne')
              ..warning('w')
              ..info('i')
              ..debug('d')
              ..trace('t');
          });
      String bar(String code) => '\x1B[${code}m▌\x1B[0;39m ';
      String level(String code, String name) => '\x1B[${code}m$name\x1B[0;39m';
      expect(console, [
        '${bar('31')}${level('31', 'ERROR')} e\n${bar('31')}  e',
        '${bar('33')}${level('33', 'WARN')} w',
        '${bar('32')}${level('32', 'INFO')} i',
        '${bar('32')}${level('32', 'DEBUG')} d',
        '${bar('32')}${level('32', 'TRACE')} t',
      ]);
    });

    test('without colours, the plain bar', () {
      runner
          .withPropertyValues(['logging.console.record-bar=true'])
          .run((context) => log.error('x'));
      expect(console.single, '▌ ERROR [neon.shop] x');
      expect(console.single, isNot(contains('\x1B')));
    });
  });
}
