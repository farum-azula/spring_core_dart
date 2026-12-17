@Tags(['supabase'])
library;

// @Scheduled on Supabase through pg_cron (spring.supabase.scheduling.mode:
// pg-cron), as an application starts: the tasks wait for pg_cron's calls
// instead of timers, and every way of getting the setup wrong stops the
// start with what to set. The running application never writes the
// database's setup: no request at all leaves it to set pg_cron or Vault up,
// and its code has no statement that would.
import 'dart:async';
import 'dart:io';

import 'package:spring_boot_starter_supabase/spring_auto_configuration.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app_support.dart';
import 'support.dart';

const _secret = '0123456789abcdef0123456789abcdef';

class Jobs {
  final calls = <String>[];

  void report() => calls.add('report');
}

// A registry the instances share, as far as the start can tell: the memory
// registry under another class (a shared store's is in the tests of the
// endpoint and the registry).
final class SharedLocks implements LockRegistry {
  final _locks = DefaultLockRegistry();

  @override
  DistributedLock obtain(String key) => _locks.obtain(key);
}

BeanDefinition<Jobs> _jobs(Jobs jobs, List<Scheduled> scheduled) =>
    BeanDefinition<Jobs>(
      name: 'jobs',
      create: (_) => jobs,
      annotatedMethods: [
        IntrospectedMethod<Jobs>(
          'report',
          invoke: (bean, arguments) => Function.apply(bean.report, arguments),
          annotations: scheduled,
        ),
      ],
    );

// The scheduling starter and the Supabase starter's module of pg_cron, as
// the generator orders them (pg_cron's before the scheduler's, whose
// taskScheduler then backs off).
ApplicationContextRunner _runner() => const ApplicationContextRunner()
    .withAutoConfiguration(springBootAutoConfiguration)
    .withAutoConfiguration(
      springBootStarterSupabaseSchedulingAutoConfiguration,
      const AutoConfigurationModule(
        before: ['springBootStarterSchedulingAutoConfiguration'],
      ),
    )
    .withAutoConfiguration(springBootStarterSchedulingAutoConfiguration)
    .withAutoConfiguration(springBootStarterSchedulingLockAutoConfiguration)
    .withAutoConfiguration(
      springBootStarterSchedulingLockMemoryAutoConfiguration,
    );

void main() {
  late Jobs jobs;

  setUp(() => jobs = Jobs());

  // An application with the task [scheduled] in pg-cron mode, with the
  // secret and a LockRegistry of its own unless told otherwise.
  ApplicationContextRunner app({
    List<Scheduled> scheduled = const [
      Scheduled(cron: '0 */5 * * * *', zone: 'UTC'),
    ],
    List<String> properties = const [],
    bool secret = true,
    bool registry = true,
    List<BeanDefinition<Object>> more = const [],
  }) => _runner()
      .withUserConfiguration(
        BeanModule('app', [
          _jobs(jobs, scheduled),
          if (registry)
            BeanDefinition<LockRegistry>(
              name: 'lockRegistry',
              create: (_) => SharedLocks(),
            ),
          ...more,
        ]),
      )
      .withPropertyValues([
        'spring.supabase.scheduling.mode=pg-cron',
        if (secret) 'spring.supabase.scheduling.secret=$_secret',
        ...properties,
      ]);

  Matcher failure(List<String> parts) => isA<Object>().having(
    (e) => '$e',
    'message',
    allOf([for (final part in parts) contains(part)]),
  );

  group('pg-cron mode', () {
    test('the tasks wait for pg_cron: no timer runs them, and the endpoint '
        'knows them', () async {
      await app(
        scheduled: const [Scheduled(fixedRate: Duration(seconds: 1))],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBean<TaskScheduler>(), isA<PgCronTaskScheduler>());
        final endpoint = context.getBean<PgCronScheduledTaskEndpoint>();
        expect(
          endpoint.tasks.task('jobs.report')!.schedule.expression,
          '1 seconds',
        );
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        expect(jobs.calls, isEmpty);
      });
    });

    test('the endpoint is under spring.supabase.scheduling.path', () async {
      await app(
        properties: ['spring.supabase.scheduling.path=/internal/cron'],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final endpoint = context.getBean<PgCronScheduledTaskEndpoint>();
        final request = MockServerHttpRequest(
          HttpMethod.post,
          '/internal/cron/jobs.report',
        );
        final slot = ScheduledTaskSignature.slotText(
          DateTime.now().toUtc().copyWith(
            second: 0,
            millisecond: 0,
            microsecond: 0,
          ),
        );
        request.headers
          ..set(PgCronScheduledTaskEndpoint.slotHeader, slot)
          ..set(
            PgCronScheduledTaskEndpoint.signatureHeader,
            ScheduledTaskSignature(_secret).sign('jobs.report', slot),
          );
        expect(await endpoint.getHandler(request), isNotNull);
      });
    });

    test('a path of other characters than letters, digits and / _ . - fails '
        'the start, naming spring.supabase.scheduling.path', () async {
      for (final path in ["/cron'; select 1; --", '/a b', r'/a$job$']) {
        await app(
          properties: ['spring.supabase.scheduling.path=$path'],
        ).runAsync((context) async {
          expect(
            context.startupFailure,
            failure(['spring.supabase.scheduling.path', 'letters, digits']),
            reason: path,
          );
        });
      }
    });

    test('a schedule made in code fails the start: timers do not live '
        'there', () async {
      await app(
        more: [
          BeanDefinition<Object>(
            name: 'poller',
            create: (r) => r.dependency<TaskScheduler>().scheduleAtFixedRate(
              () {},
              const Duration(minutes: 1),
            ),
          ),
        ],
      ).runAsync((context) async {
        expect(
          context.startupFailure,
          failure([
            'spring.supabase.scheduling.mode is pg-cron',
            'no timers',
            '@Scheduled',
          ]),
        );
      });
    });

    test('a @Scheduled pg_cron cannot run fails the start, naming the method '
        'and the fix', () async {
      await app(
        scheduled: const [Scheduled(fixedDelay: Duration(minutes: 5))],
      ).runAsync((context) async {
        expect(
          context.startupFailure,
          failure(['@Scheduled Jobs.report', 'fixedDelay', 'fixedRate']),
        );
      });
    });

    test('an expression from a property is checked at the start, with the '
        'same words as the build', () async {
      await app(
        scheduled: const [Scheduled(cron: r'${jobs.cron}')],
        properties: ['jobs.cron=30 0 * * * *'],
      ).runAsync((context) async {
        expect(
          context.startupFailure,
          failure(['@Scheduled Jobs.report', 'second', 'whole minutes']),
        );
      });
    });

    test('without the secret the start fails, naming it', () async {
      await app(secret: false).runAsync((context) async {
        expect(
          context.startupFailure,
          failure(['spring.supabase.scheduling.secret', 'Vault']),
        );
      });
    });

    test('a secret shorter than 32 characters fails the start', () async {
      await app(
        secret: false,
        properties: ['spring.supabase.scheduling.secret=short'],
      ).runAsync((context) async {
        expect(
          context.startupFailure,
          failure(['spring.supabase.scheduling.secret', '32']),
        );
      });
    });

    test(
      'without a LockRegistry the start fails, naming the property',
      () async {
        await app(registry: false).runAsync((context) async {
          expect(
            context.startupFailure,
            failure([
              'spring.supabase.scheduling.mode is pg-cron',
              'spring.task.scheduling.lock.registry',
            ]),
          );
        });
      },
    );

    test("the memory registry fails the start: pg_cron's calls reach any "
        'instance', () async {
      await app(
        registry: false,
        properties: [
          'spring.task.scheduling.lock.enabled=true',
          'spring.task.scheduling.lock.registry=memory',
        ],
      ).runAsync((context) async {
        expect(
          context.startupFailure,
          failure(['memory', 'one instance', 'supabase', 'jdbc']),
        );
      });
    });

    test("an application's own DefaultLockRegistry bean fails the start, as "
        'the memory registry does', () async {
      await app(
        registry: false,
        more: [
          BeanDefinition<LockRegistry>(
            name: 'lockRegistry',
            create: (_) => DefaultLockRegistry(),
          ),
        ],
      ).runAsync((context) async {
        expect(
          context.startupFailure,
          failure([
            'DefaultLockRegistry',
            'one instance',
            'spring.supabase.scheduling.mode is pg-cron',
            'supabase',
          ]),
        );
      });
    });

    test("an application's own TaskScheduler fails the start", () async {
      await app(
        more: [
          BeanDefinition<TaskScheduler>(
            name: 'taskScheduler',
            create: (_) => TimerTaskScheduler(),
          ),
        ],
      ).runAsync((context) async {
        expect(
          context.startupFailure,
          failure(['TaskScheduler', 'spring.supabase.scheduling.mode']),
        );
      });
    });
  });

  group('the warning about the gateway', () {
    final logs = captureLogs();

    List<String> warnings() => [
      for (final record in logs.atLevel(SpringLogLevel.warning)) record.message,
    ];

    test('a publishable key (sb_publishable_...) in a Supabase function: '
        'the function must have verify_jwt = false, named', () async {
      await app(
        properties: [
          'spring.edge.runtime=supabase',
          'spring.supabase.anon-key=sb_publishable_abc',
          'server.context-path=/functions/v1/reports',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
      });
      expect(
        warnings(),
        contains(
          allOf(
            contains('verify_jwt = false'),
            contains('[functions.reports]'),
            contains('sb_publishable_'),
          ),
        ),
      );
    });

    test('a legacy anon key (a JWT): no warning', () async {
      await app(
        properties: [
          'spring.edge.runtime=supabase',
          'spring.supabase.anon-key=${unsignedToken({'role': 'anon'})}',
          'server.context-path=/functions/v1/reports',
        ],
      ).runAsync((context) async {
        expect(context.startupFailure, isNull);
      });
      expect(warnings(), isNot(contains(contains('verify_jwt'))));
    });
  });

  group('other modes', () {
    test('timers (the default): the scheduler of the scheduling starter, no '
        'endpoint, no secret needed', () async {
      await _runner()
          .withUserConfiguration(
            BeanModule('app', [
              _jobs(jobs, const [Scheduled(cron: '0 */5 * * * *')]),
            ]),
          )
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            expect(context.getBean<TaskScheduler>(), isA<TimerTaskScheduler>());
            expect(
              context.getBeanNamesForType<PgCronScheduledTaskEndpoint>(),
              isEmpty,
            );
          });
    });

    test(
      'scheduling switched off: neither the endpoint nor its checks',
      () async {
        await app(
          secret: false,
          registry: false,
          properties: ['spring.task.scheduling.enabled=false'],
        ).runAsync((context) async {
          expect(context.startupFailure, isNull);
          expect(
            context.getBeanNamesForType<PgCronScheduledTaskEndpoint>(),
            isEmpty,
          );
        });
      },
    );
  });

  group("the running application never writes the database's setup", () {
    test('no request leaves it, at the start or for a run', () async {
      final transport = MockHttpTransport();
      await supabaseRunner(
            BeanModule('app', [
              _jobs(jobs, const [
                Scheduled(cron: '0 */5 * * * *'),
              ]),
            ]),
          )
          .withAutoConfiguration(
            springBootStarterSupabaseSchedulingAutoConfiguration,
            const AutoConfigurationModule(
              before: ['springBootStarterSchedulingAutoConfiguration'],
            ),
          )
          .withAutoConfiguration(springBootStarterSchedulingAutoConfiguration)
          .withPropertyValues([
            'spring.supabase.url=$projectUrl',
            'spring.supabase.anon-key=anon-key',
            'spring.supabase.service-role-key=service-key',
            'spring.supabase.scheduling.mode=pg-cron',
            'spring.supabase.scheduling.secret=$_secret',
          ])
          .withBean<HttpTransport>(() => transport)
          .withBean<LockRegistry>(SharedLocks.new)
          .runAsync((context) async {
            expect(context.startupFailure, isNull);
            final endpoint = context.getBean<PgCronScheduledTaskEndpoint>();
            final slot = ScheduledTaskSignature.slotText(
              DateTime.now().toUtc().copyWith(
                second: 0,
                millisecond: 0,
                microsecond: 0,
              ),
            );
            final request =
                MockServerHttpRequest(
                    HttpMethod.post,
                    '/_spring/scheduled/jobs.report',
                  )
                  ..headers.set(PgCronScheduledTaskEndpoint.slotHeader, slot)
                  ..headers.set(
                    PgCronScheduledTaskEndpoint.signatureHeader,
                    ScheduledTaskSignature(_secret).sign('jobs.report', slot),
                  );
            final handler = await endpoint.getHandler(request);
            await handler!.handle(request, MockServerHttpResponse());
            await Future<void>.delayed(const Duration(milliseconds: 50));
            expect(jobs.calls, ['report']);
          });
      expect(transport.requests, isEmpty);
    });

    test('its code has no statement that sets pg_cron, Vault or grants '
        'up', () {
      // The code of the running application's pg_cron mode; the command
      // that writes the migration (command/) is a tool run at deploy time.
      final directory = Directory('lib/src/scheduling');
      final files = [
        for (final entity in directory.listSync(recursive: true))
          if (entity is File &&
              entity.path.endsWith('.dart') &&
              !entity.path.contains('${Platform.pathSeparator}command'))
            entity,
      ];
      expect(files, isNotEmpty);
      final forbidden = RegExp(
        r'cron\.(schedule|unschedule|alter_job)|vault\.|\bgrant\b|'
        r'security\s+definer|create\s+extension|create\s+role|'
        r'alter\s+role|/database/query|/rest/v1/rpc',
        caseSensitive: false,
      );
      for (final file in files) {
        final code = file.readAsStringSync();
        // Doc comments may name what the deploy does; the code may not.
        final statements = code
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');
        expect(
          forbidden.hasMatch(statements),
          isFalse,
          reason: '${file.path}: ${forbidden.firstMatch(statements)?[0]}',
        );
      }
    });
  });
}
