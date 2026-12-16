// The locks of @Scheduled (spring.task.scheduling.lock.*): two nodes of
// one application on one LockRegistry run each slot of a task once and
// never at the same time, a node that stops leaves the task to the other
// when its lease runs out, the application's own registry is used as is,
// and every way of getting it wrong stops the start with what to set. The
// lock code is in the build only with spring.task.scheduling.lock.enabled.
import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_starter_scheduling/spring_auto_configuration.dart';
import 'package:spring_boot_starter_scheduling/spring_boot_starter_scheduling.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'fake_clock.dart';

final start = DateTime.utc(2026, 1, 1, 12);

/// What the runs of every node did, in one list.
final class Runs {
  final runs = <(String, String, DateTime)>[];
  int running = 0;
  int mostAtOnce = 0;

  List<DateTime> of(String method) => [
    for (final (_, name, at) in runs)
      if (name == method) at,
  ];

  List<String> nodesOf(String method) => [
    for (final (node, name, _) in runs)
      if (name == method) node,
  ];
}

class Jobs {
  Jobs(this.node, this.runs, this.clock);

  final String node;
  final Runs runs;
  final FakeClock clock;

  void _ran(String method) => runs.runs.add((node, method, clock.now()));

  void refresh() => _ran('refresh');
  void report() => _ran('report');
  void twice() => _ran('twice');

  /// Three minutes long.
  Future<void> slow() {
    _ran('slow');
    runs.running++;
    if (runs.running > runs.mostAtOnce) {
      runs.mostAtOnce = runs.running;
    }
    final done = Completer<void>();
    clock.timer(const Duration(minutes: 3), () {
      runs.running--;
      done.complete();
    });
    return done.future;
  }
}

/// What the generator writes for `Jobs` (annotatedMethods only).
BeanDefinition<Jobs> jobsDefinition(
  Jobs jobs,
  Map<String, List<Scheduled>> methods,
) => BeanDefinition<Jobs>(
  name: 'jobs',
  create: (_) => jobs,
  annotatedMethods: [
    for (final MapEntry(key: name, value: annotations) in methods.entries)
      IntrospectedMethod<Jobs>(
        name,
        invoke: (bean, arguments) => Function.apply(switch (name) {
          'refresh' => bean.refresh,
          'report' => bean.report,
          'twice' => bean.twice,
          'slow' => bean.slow,
          _ => throw ArgumentError(name),
        }, arguments),
        annotations: annotations,
      ),
  ],
);

/// A registry that records what is asked of its locks, over [delegate].
final class RecordingRegistry implements LockRegistry {
  RecordingRegistry(this.delegate);

  final LockRegistry delegate;
  final keys = <String>[];
  final calls = <String>[];

  @override
  DistributedLock obtain(String key) {
    keys.add(key);
    return _RecordingLock(delegate.obtain(key), calls);
  }
}

final class _RecordingLock implements DistributedLock {
  _RecordingLock(this._lock, this._calls);

  final DistributedLock _lock;
  final List<String> _calls;

  @override
  String get key => _lock.key;

  @override
  Future<bool> tryLock({
    required Duration lease,
    Duration wait = Duration.zero,
  }) {
    _calls.add('tryLock $key ${lease.inSeconds}s');
    return _lock.tryLock(lease: lease, wait: wait);
  }

  @override
  Future<void> renew(Duration lease) {
    _calls.add('renew $key ${lease.inSeconds}s');
    return _lock.renew(lease);
  }

  @override
  Future<void> unlock() {
    _calls.add('unlock $key');
    return _lock.unlock();
  }
}

// The modules of the starter as a test names them: the lock modules are
// in the build only with their switches. spring_boot_dart's module, which
// every application has, binds the lock properties.
ApplicationContextRunner _starter() => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(springBootStarterSchedulingAutoConfiguration)
    .withAutoConfiguration(springBootStarterSchedulingLockAutoConfiguration)
    .withAutoConfiguration(
      springBootStarterSchedulingLockMemoryAutoConfiguration,
    );

void main() {
  late FakeClock clock;
  late Runs runs;

  setUp(() {
    clock = FakeClock(start);
    runs = Runs();
  });

  // One node of the application: its own scheduler on the shared clock,
  // the jobs, and [registry] as the application's LockRegistry bean.
  ApplicationContextRunner node(
    String name,
    Map<String, List<Scheduled>> methods, {
    LockRegistry? registry,
    List<String> properties = const [],
  }) {
    final scheduler = TimerTaskScheduler(
      now: clock.now,
      createTimer: clock.timer,
    );
    return _starter()
        .withUserConfiguration(
          BeanModule('app', [
            BeanDefinition<TaskScheduler>(
              name: 'taskScheduler',
              create: (_) => scheduler,
            ),
            if (registry != null)
              BeanDefinition<LockRegistry>(
                name: 'lockRegistry',
                create: (_) => registry,
              ),
            jobsDefinition(Jobs(name, runs, clock), methods),
          ]),
        )
        .withPropertyValues([
          'spring.task.scheduling.lock.enabled=true',
          ...properties,
        ]);
  }

  Future<void> twoNodes(
    Map<String, List<Scheduled>> methods,
    Future<void> Function(
      AssertableApplicationContext first,
      AssertableApplicationContext second,
    )
    body, {
    List<String> properties = const [],
  }) async {
    final registry = DefaultLockRegistry(now: clock.now);
    await node(
      'first',
      methods,
      registry: registry,
      properties: properties,
    ).runAsync((first) async {
      expect(first.startupFailure, isNull);
      await node(
        'second',
        methods,
        registry: registry,
        properties: properties,
      ).runAsync((second) async {
        expect(second.startupFailure, isNull);
        await body(first, second);
      });
    });
  }

  group('two nodes on one registry', () {
    test('a cron task and a fixed-rate task run once per slot', () async {
      await twoNodes(
        {
          'report': [const Scheduled(cron: '0 */5 * * * *', zone: 'UTC')],
          'refresh': [const Scheduled(fixedRate: Duration(minutes: 1))],
        },
        (_, _) => clock.elapseAsync(const Duration(minutes: 30)),
      );
      expect(runs.of('report'), [
        for (var minute = 5; minute <= 30; minute += 5)
          start.add(Duration(minutes: minute)),
      ]);
      expect(runs.of('refresh'), [
        for (var minute = 0; minute <= 30; minute++)
          start.add(Duration(minutes: minute)),
      ]);
    });

    test('a run longer than the period is not overlapped by the other node: '
        'its lease is renewed while it runs', () async {
      await twoNodes(
        {
          'slow': [const Scheduled(fixedRate: Duration(minutes: 1))],
        },
        (_, _) => clock.elapseAsync(const Duration(minutes: 20)),
      );
      expect(runs.mostAtOnce, 1);
      // Every run on the node that took the lock first: the other one never
      // found it free.
      expect(runs.nodesOf('slow').toSet(), {'first'});
      expect(runs.of('slow').length, greaterThanOrEqualTo(6));
    });

    test('a node that stops keeps the lock until its lease runs out; then '
        'the other node runs the task', () async {
      await twoNodes(
        {
          'refresh': [const Scheduled(fixedRate: Duration(minutes: 10))],
        },
        (first, _) async {
          await clock.elapseAsync(const Duration(minutes: 5));
          // The first node goes away without giving the lock up.
          await first.context.closeAsync();
          await clock.elapseAsync(const Duration(minutes: 20));
        },
      );
      expect(runs.runs, [
        ('first', 'refresh', start),
        ('second', 'refresh', start.add(const Duration(minutes: 10))),
        ('second', 'refresh', start.add(const Duration(minutes: 20))),
      ]);
    });
  });

  group('the lock and its lease', () {
    final logs = captureLogs(level: SpringLogLevel.debug);

    Future<RecordingRegistry> recorded(
      Map<String, List<Scheduled>> methods,
      Duration elapse, {
      List<String> properties = const [],
    }) async {
      final registry = RecordingRegistry(DefaultLockRegistry(now: clock.now));
      await node(
        'only',
        methods,
        registry: registry,
        properties: properties,
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        await clock.elapseAsync(elapse);
      });
      return registry;
    }

    test('named after the bean and the method; a method with several '
        '@Scheduled has one lock for each', () async {
      final registry = await recorded({
        'refresh': [const Scheduled(fixedRate: Duration(minutes: 1))],
        'twice': [
          const Scheduled(fixedRate: Duration(minutes: 1)),
          const Scheduled(cron: '0 0 * * * *'),
        ],
      }, Duration.zero);
      expect(registry.keys, ['jobs.refresh', 'jobs.twice#1', 'jobs.twice#2']);
    });

    test('the lease lasts until the next run, at most max-hold', () async {
      final registry = await recorded(
        {
          'refresh': [const Scheduled(fixedRate: Duration(minutes: 2))],
          'report': [const Scheduled(cron: '0 0 * * * *', zone: 'UTC')],
          'twice': [const Scheduled(initialDelay: Duration(minutes: 1))],
        },
        const Duration(hours: 1),
        properties: ['spring.task.scheduling.lock.max-hold=15m'],
      );
      expect(
        registry.calls,
        containsAll([
          'tryLock jobs.refresh 120s',
          // An hour to the next run, at most a quarter of one.
          'tryLock jobs.report 900s',
          // A run with no next one.
          'tryLock jobs.twice 900s',
        ]),
      );
      expect(registry.calls, isNot(contains(startsWith('unlock'))));
    });

    test('max-hold: ten minutes by default', () async {
      final registry = await recorded({
        'report': [const Scheduled(cron: '0 0 * * * *', zone: 'UTC')],
      }, const Duration(hours: 1));
      expect(registry.calls, ['tryLock jobs.report 600s']);
    });

    test('a fixed-delay task keeps the lock for the delay after its run, so '
        'no node runs it sooner', () async {
      final registry = await recorded({
        'slow': [const Scheduled(fixedDelay: Duration(minutes: 5))],
      }, const Duration(minutes: 4));
      expect(registry.calls, [
        'tryLock jobs.slow 300s',
        // Renewed while the three-minute run went on (half the lease)...
        'renew jobs.slow 300s',
        // ...and kept until the next run, five minutes after the end.
        'renew jobs.slow 300s',
      ]);
    });

    test('a run the other node holds is skipped, logged at debug', () async {
      final registry = DefaultLockRegistry(now: clock.now);
      expect(
        await registry
            .obtain('jobs.refresh')
            .tryLock(lease: const Duration(hours: 1)),
        isTrue,
      );
      await node(
        'only',
        {
          'refresh': [const Scheduled(fixedRate: Duration(minutes: 1))],
        },
        registry: registry,
      ).runAsync((context) async {
        await clock.elapseAsync(const Duration(minutes: 3));
      });
      expect(runs.runs, isEmpty);
      expect(
        logs.atLevel(SpringLogLevel.debug).map((r) => r.message),
        contains(
          allOf(contains('Jobs.refresh'), contains('jobs.refresh')),
        ),
      );
    });
  });

  group('the registry', () {
    final logs = captureLogs();

    test("the application's own LockRegistry is used as is, whatever the "
        'property names', () async {
      final own = RecordingRegistry(DefaultLockRegistry(now: clock.now));
      await node(
        'only',
        {
          'refresh': [const Scheduled(fixedRate: Duration(minutes: 1))],
        },
        registry: own,
        properties: ['spring.task.scheduling.lock.registry=memory'],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBeanNamesForType<LockRegistry>(), ['lockRegistry']);
        await clock.elapseAsync(const Duration(minutes: 2));
      });
      expect(own.keys, ['jobs.refresh']);
      expect(runs.of('refresh'), hasLength(3));
    });

    test('memory: allowed when asked for, with a line at the start that '
        'the locks hold only within this process', () async {
      await node(
        'only',
        {
          'refresh': [const Scheduled(fixedRate: Duration(minutes: 1))],
        },
        properties: ['spring.task.scheduling.lock.registry=memory'],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBean<LockRegistry>(), isA<DefaultLockRegistry>());
        await clock.elapseAsync(const Duration(minutes: 1));
      });
      expect(runs.of('refresh'), hasLength(2));
      expect(
        logs.atLevel(SpringLogLevel.info).map((r) => r.message),
        contains(
          allOf(
            contains('spring.task.scheduling.lock.registry=memory'),
            contains('only within this process'),
          ),
        ),
      );
    });

    test('the locks off (the default): no lock, no registry', () async {
      final own = RecordingRegistry(DefaultLockRegistry(now: clock.now));
      await node(
        'only',
        {
          'refresh': [const Scheduled(fixedRate: Duration(minutes: 1))],
        },
        registry: own,
        properties: ['spring.task.scheduling.lock.enabled=false'],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        await clock.elapseAsync(const Duration(minutes: 1));
      });
      expect(own.keys, isEmpty);
      expect(runs.of('refresh'), hasLength(2));
    });
  });

  group('a start that cannot lock stops, saying what to set', () {
    Future<String> failure(
      ApplicationContextRunner runner, [
      List<String> properties = const [],
    ]) => runner.withPropertyValues(properties).runAsync((context) {
      expect(context.startupFailure, isNotNull);
      return '${context.startupFailure}';
    });

    final jobs = {
      'refresh': [const Scheduled(fixedRate: Duration(minutes: 1))],
    };

    test('locks on, and neither a registry nor a LockRegistry bean', () async {
      expect(
        await failure(node('only', jobs)),
        allOf(
          contains('spring.task.scheduling.lock.registry'),
          contains('LockRegistry'),
          contains('jdbc'),
          contains('memory'),
        ),
      );
    });

    test('a registry nothing in the application provides (supabase until '
        'its starter does)', () async {
      for (final name in ['supabase', 'jdbc', 'redis']) {
        expect(
          await failure(node('only', jobs), [
            'spring.task.scheduling.lock.registry=$name',
          ]),
          allOf(
            contains('spring.task.scheduling.lock.registry'),
            contains(name),
            contains('LockRegistry'),
          ),
          reason: name,
        );
      }
    });

    test('a max-hold that is not positive', () async {
      expect(
        await failure(node('only', jobs), [
          'spring.task.scheduling.lock.registry=memory',
          'spring.task.scheduling.lock.max-hold=0s',
        ]),
        contains('spring.task.scheduling.lock.max-hold'),
      );
    });

    test('locks on at run time, but their code left out of the build (the '
        'switch set only in a profile)', () async {
      final runner = const ApplicationContextRunner()
          .withAutoConfiguration(springBootStarterSchedulingAutoConfiguration)
          .withUserConfiguration(
            BeanModule('app', [
              BeanDefinition<TaskScheduler>(
                name: 'taskScheduler',
                create: (_) => TimerTaskScheduler(
                  now: clock.now,
                  createTimer: clock.timer,
                ),
              ),
              jobsDefinition(Jobs('only', runs, clock), jobs),
            ]),
          );
      expect(
        await failure(runner, ['spring.task.scheduling.lock.enabled=true']),
        allOf(
          contains('spring.task.scheduling.lock.enabled'),
          contains('without a profile'),
          contains('build_runner'),
        ),
      );
    });
  });

  group('the build switches', () {
    final source = _packageFile(
      'lib/spring_auto_configuration.dart',
    ).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');

    String annotation(String module) {
      final declaration = source.indexOf('final BeanModule $module ');
      expect(declaration, greaterThan(0), reason: module);
      final start = source.lastIndexOf(
        '@AutoConfigurationModule(',
        declaration,
      );
      return source.substring(start, declaration);
    }

    test('the lock code is in the build only with '
        'spring.task.scheduling.lock.enabled: true', () {
      expect(
        annotation('springBootStarterSchedulingLockAutoConfiguration'),
        contains('build: _locks,'),
      );
      expect(
        source,
        contains(
          'const _locks = AutoConfigurationBuild( '
          "'spring.task.scheduling.lock.enabled', "
          'whenMissing: BuildInclusion.never, );',
        ),
      );
    });

    test(
      'the memory registry only when '
      'spring.task.scheduling.lock.registry names it, without a profile or '
      'in one, and with the locks',
      () {
        expect(
          annotation('springBootStarterSchedulingLockMemoryAutoConfiguration'),
          allOf(
            contains(
              'AutoConfigurationBuild.named( '
              "'spring.task.scheduling.lock.registry', 'memory',",
            ),
            contains('whenMissing: BuildInclusion.never'),
            contains('parents: [_locks]'),
            contains('anyProfile: true'),
          ),
        );
      },
    );

    test("the example's application, without the switch, has none of the "
        'lock code', () {
      final generated = _packageFile(
        'example/spring_gen/example.spring.dart',
      ).readAsStringSync();
      expect(
        generated,
        contains('springBootStarterSchedulingAutoConfiguration'),
      );
      expect(generated, isNot(contains('LockAutoConfiguration')));
      expect(generated, isNot(contains('LockRegistry')));
    });
  });
}

// A file of this package, wherever the tests are run from.
File _packageFile(String path) => File.fromUri(
  Isolate.resolvePackageUriSync(
    Uri.parse(
      'package:spring_boot_starter_scheduling/spring_boot_starter_scheduling.dart',
    ),
  )!.resolve('../$path'),
);
