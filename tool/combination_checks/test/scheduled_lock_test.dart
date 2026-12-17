// @Scheduled on two servers of one application that share a SQLite file
// (spring.task.scheduling.lock.registry=jdbc): each slot of a task runs on
// one of them, and a long run is never overlapped by the other. The
// scheduling starter does not depend on the data starter; this package has
// both, as an application would.
import 'dart:async';
import 'dart:io';

import 'package:combination_checks/spring_gen/main.spring.dart';
import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_scheduling/spring_auto_configuration.dart'
    show
        springBootStarterSchedulingAutoConfiguration,
        springBootStarterSchedulingLockAutoConfiguration;
import 'package:spring_boot_starter_scheduling/spring_boot_starter_scheduling.dart'
    show Scheduled;
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

/// The SQLite driver the generator wired into the application.
BeanModule _sqliteDriver() => BeanModule('sqlite', [
  for (final definition in $application.definitions)
    if (definition.name == 'sqlite3JdbcDriver') definition,
]);

final class _Runs {
  final runs = <(String, String, DateTime)>[];
  int running = 0;
  int mostAtOnce = 0;
}

class _Jobs {
  _Jobs(this.node, this.runs);

  final String node;
  final _Runs runs;

  void _ran(String method) => runs.runs.add((node, method, DateTime.now()));

  void tick() => _ran('tick');

  void poll() => _ran('poll');

  Future<void> slow() async {
    _ran('slow');
    runs.running++;
    if (runs.running > runs.mostAtOnce) {
      runs.mostAtOnce = runs.running;
    }
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    runs.running--;
  }
}

BeanDefinition<_Jobs> _jobs(_Jobs jobs, Map<String, Scheduled> methods) =>
    BeanDefinition<_Jobs>(
      name: 'jobs',
      create: (_) => jobs,
      annotatedMethods: [
        for (final MapEntry(key: name, value: scheduled) in methods.entries)
          IntrospectedMethod<_Jobs>(
            name,
            invoke: (bean, arguments) => switch (name) {
              'tick' => bean.tick(),
              'poll' => bean.poll(),
              'slow' => bean.slow(),
              _ => throw ArgumentError(name),
            },
            annotations: [scheduled],
          ),
      ],
    );

void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('scheduled_lock');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  ApplicationContextRunner server(
    String name,
    _Runs runs,
    Map<String, Scheduled> methods,
  ) => const ApplicationContextRunner()
      // spring_boot_dart's module, which every application has, binds the
      // lock properties.
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterDataAutoConfiguration)
      .withAutoConfiguration(
        springBootStarterDataLockRegistryAutoConfiguration,
        const AutoConfigurationModule(
          after: ['springBootStarterDataAutoConfiguration'],
        ),
      )
      .withAutoConfiguration(springBootStarterSchedulingAutoConfiguration)
      .withAutoConfiguration(springBootStarterSchedulingLockAutoConfiguration)
      .withUserConfiguration(_sqliteDriver())
      .withUserConfiguration(
        BeanModule('app', [_jobs(_Jobs(name, runs), methods)]),
      )
      .withPropertyValues([
        'spring.datasource.url=sqlite:file:${directory.path}/locks.db',
        'spring.data.jdbc.lock-registry.initialize-schema=always',
        'spring.task.scheduling.lock.enabled=true',
        'spring.task.scheduling.lock.registry=jdbc',
        // A run going on ends before its server's database closes.
        'spring.task.scheduling.shutdown.await-termination=true',
      ]);

  Future<void> twoServers(
    Map<String, Scheduled> methods,
    _Runs runs,
    Duration duration,
  ) => server('first', runs, methods).runAsync((first) async {
    expect(first.startupFailure, isNull);
    await server('second', runs, methods).runAsync((second) async {
      expect(second.startupFailure, isNull);
      await Future<void>.delayed(duration);
    });
  });

  test('a cron task and a fixed-rate task run once per slot', () async {
    final runs = _Runs();
    await twoServers(
      {
        'tick': const Scheduled(cron: '* * * * * *'),
        'poll': const Scheduled(fixedRate: Duration(milliseconds: 250)),
      },
      runs,
      const Duration(milliseconds: 3200),
    );
    final ticks = [
      for (final (_, method, at) in runs.runs)
        if (method == 'tick') at.millisecondsSinceEpoch ~/ 1000,
    ];
    expect(ticks.length, greaterThanOrEqualTo(2));
    // One run a second, on either server.
    expect(ticks.toSet(), hasLength(ticks.length));
    // The fixed rate stays on the server that took its lock first: the
    // other finds it held at each of its own slots.
    final polls = [
      for (final (node, method, _) in runs.runs)
        if (method == 'poll') node,
    ];
    expect(polls.length, greaterThanOrEqualTo(6));
    expect(polls.toSet(), hasLength(1));
  });

  test('a run longer than the period is not overlapped by the other '
      'server', () async {
    final runs = _Runs();
    await twoServers(
      {'slow': const Scheduled(fixedRate: Duration(milliseconds: 400))},
      runs,
      const Duration(milliseconds: 3500),
    );
    expect(runs.mostAtOnce, 1);
    expect(runs.runs, isNotEmpty);
    expect({for (final (node, _, _) in runs.runs) node}, hasLength(1));
  });
}
