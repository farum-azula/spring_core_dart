import 'package:spring_boot_starter_scheduling/spring_boot_starter_scheduling.dart';
import 'package:spring_boot_starter_supabase/src/config/supabase_properties.dart';
import 'package:spring_boot_starter_supabase/src/config/supabase_scheduling_properties.dart';
import 'package:spring_boot_starter_supabase/src/scheduling/pg_cron_scheduled_task_endpoint.dart';
import 'package:spring_boot_starter_supabase/src/scheduling/pg_cron_task_scheduler.dart';
import 'package:spring_web_dart/spring_web_dart.dart' show HandlerMapping;

const _source =
    'package:spring_boot_starter_supabase#SupabaseSchedulingAutoConfiguration';

const _log = SpringLog('spring.supabase.scheduling');

const _modeProperty = 'spring.supabase.scheduling.mode';

const _enabled = ConditionalOnProperty(
  'spring.task.scheduling.enabled',
  matchIfMissing: true,
);

const _pgCron = ConditionalOnProperty(_modeProperty, havingValue: 'pg-cron');

/// The bean name of the endpoint pg_cron calls.
const pgCronScheduledTaskEndpointName = 'pgCronScheduledTaskEndpoint';

/// The beans of `spring.supabase.scheduling.mode: pg-cron`, in the build
/// only when the mode is set so without a profile, and only while
/// `spring.task.scheduling.enabled` is not `false`:
///
/// - `taskScheduler`, a [PgCronTaskScheduler]: the `@Scheduled` methods
///   wait for pg_cron's calls, and no timer starts; unless the application
///   declares a `TaskScheduler`, which fails the start;
/// - `pgCronScheduledTaskEndpoint`, the [PgCronScheduledTaskEndpoint]
///   pg_cron calls, with `spring.supabase.scheduling.*`. Its start fails,
///   saying what to set, without `spring.supabase.scheduling.secret` (or
///   with one shorter than 32 characters), without a `LockRegistry` the
///   instances share, and with the `memory` registry or a
///   `DefaultLockRegistry` bean of the application's (one instance only).
///   On an Edge Function of Supabase whose anon key is a publishable key
///   (`sb_publishable_...`), a warning says that the function must have
///   `verify_jwt = false`.
final supabaseSchedulingAutoConfiguration = <BeanDefinition<Object>>[
  BeanDefinition<PgCronTaskScheduler>(
    name: 'taskScheduler',
    // A @Bean method: its bean conditions are decided when it is read.
    factoryMethodName: 'taskScheduler',
    types: const [
      PgCronTaskScheduler,
      ExternallyTriggeredScheduler,
      TaskScheduler,
    ],
    source: _source,
    conditions: const [
      ConditionGroup('$_source.taskScheduler', [
        _enabled,
        _pgCron,
        ConditionalOnMissingBean(TaskScheduler),
      ]),
    ],
    create: (r) => PgCronTaskScheduler(
      // The only (or primary) ErrorHandler bean; none when ambiguous.
      errorHandler: r.provider<ErrorHandler>().getIfUnique(),
    ),
  ),
  BeanDefinition<PgCronScheduledTaskEndpoint>(
    name: pgCronScheduledTaskEndpointName,
    types: const [PgCronScheduledTaskEndpoint, HandlerMapping, Ordered],
    source: _source,
    conditions: const [
      ConditionGroup(_source, [_enabled, _pgCron]),
    ],
    create: (r) {
      final properties = r.dependency<SupabaseSchedulingProperties>();
      final environment = r.dependency<Environment>();
      final endpoint = PgCronScheduledTaskEndpoint(
        tasks: _scheduler(r),
        secret: _secret(properties.secret),
        locks: _locks(r, environment),
        work:
            r.provider<BackgroundWorkTracker>().getIfUnique() ??
            const UnawaitedWorkTracker(),
        path: _path(properties.path),
        window: _positive(properties.window, 'window'),
        clockSkew: properties.clockSkew.isNegative
            ? throw StateError(
                'spring.supabase.scheduling.clock-skew must not be negative',
              )
            : properties.clockSkew,
        maxHold: _maxHold(environment),
      );
      _warnAboutTheGateway(r.dependency<SupabaseProperties>(), environment);
      return endpoint;
    },
  ),
];

const _pgCronSet = '$_modeProperty is pg-cron';

PgCronTaskScheduler _scheduler(DependencyResolver r) {
  if (r.provider<PgCronTaskScheduler>().getIfUnique() case final tasks?) {
    return tasks;
  }
  throw StateError(
    'The application declares its own TaskScheduler bean, but $_pgCronSet: '
    'its @Scheduled methods would run on that scheduler, not on pg_cron '
    'calls. Remove the TaskScheduler bean, or set $_modeProperty: timers',
  );
}

String _secret(String? secret) {
  final value = secret?.trim() ?? '';
  if (value.isEmpty) {
    throw StateError(
      'spring.supabase.scheduling.secret is not set, but $_pgCronSet: '
      'pg_cron signs every call with it (the deploy puts the same value into '
      'Vault as spring_schedule_<function>_secret), and the application runs '
      'only calls signed with it. Set it from the environment '
      r'(spring.supabase.scheduling.secret: ${SPRING_SCHEDULE_SECRET}); '
      '`openssl rand -hex 32` makes one',
    );
  }
  if (value.length < 32) {
    throw StateError(
      'spring.supabase.scheduling.secret has ${value.length} characters; it '
      'needs at least 32 to sign the calls of pg_cron (`openssl rand -hex 32` '
      'makes one)',
    );
  }
  return value;
}

LockRegistry _locks(DependencyResolver r, Environment environment) {
  const registry = ConditionalOnLockRegistry.registryProperty;
  const enabled = ConditionalOnLockRegistry.enabledProperty;
  final asked = environment.getProperty(registry)?.trim().toLowerCase();
  if (asked == 'memory') {
    throw StateError(
      "$registry is 'memory', but $_pgCronSet: pg_cron's call reaches any "
      'instance of the application, and the memory registry holds its locks '
      'in one instance only, so a call sent again would run the task again. '
      'Name a registry the instances share: supabase or jdbc',
    );
  }
  if (r.getBeanNamesForType(LockRegistry).isNotEmpty) {
    final locks = r.dependency<LockRegistry>();
    if (locks is DefaultLockRegistry) {
      throw StateError(
        'The LockRegistry bean is a DefaultLockRegistry, but $_pgCronSet: '
        "pg_cron's call reaches any instance of the application, and a "
        'DefaultLockRegistry holds its locks in one instance only, so a call '
        'sent again would run the task again. Remove the bean and set '
        '$enabled: true and $registry: supabase (or jdbc), or declare a '
        'registry the instances share',
      );
    }
    return locks;
  }
  throw StateError(
    '$_pgCronSet, but there is no LockRegistry to run each slot of a task '
    'once: set $enabled: true and $registry: supabase (or jdbc) in '
    'application.yml without a profile and run build_runner, or declare a '
    'bean that implements LockRegistry',
  );
}

String _path(String path) {
  final value = path.trim();
  if (!PgCronScheduledTaskEndpoint.pathPattern.hasMatch(value)) {
    throw StateError(
      "spring.supabase.scheduling.path is '$path': "
      '${PgCronScheduledTaskEndpoint.pathRule}',
    );
  }
  return value;
}

Duration _positive(Duration value, String name) {
  if (value <= Duration.zero) {
    throw StateError(
      'spring.supabase.scheduling.$name must be positive, it is $value',
    );
  }
  return value;
}

Duration _maxHold(Environment environment) {
  const property = 'spring.task.scheduling.lock.max-hold';
  final text = environment.getProperty(property)?.trim() ?? '';
  final value = text.isEmpty
      ? const Duration(minutes: 10)
      : DurationStyle.parse(text);
  if (value <= Duration.zero) {
    throw StateError('$property must be positive, it is $text');
  }
  return value;
}

// A publishable key (sb_publishable_...) is no JWT: the gateway of Edge
// Functions refuses it unless the function has verify_jwt = false.
void _warnAboutTheGateway(
  SupabaseProperties supabase,
  Environment environment,
) {
  final key = supabase.anonKey?.trim() ?? '';
  if (environment.getProperty('spring.edge.runtime')?.trim() != 'supabase' ||
      !key.startsWith('sb_publishable_')) {
    return;
  }
  final contextPath = environment.getProperty('server.context-path') ?? '';
  final segments = contextPath.split('/').where((s) => s.isNotEmpty);
  final function = segments.isEmpty ? '<function>' : segments.last;
  _log.warning(
    "pg_cron calls this function with the project's anon key, which is a "
    'publishable key (sb_publishable_...) and no JWT: the gateway of Edge '
    'Functions lets the calls through only when the function has '
    'verify_jwt = false ([functions.$function] in supabase/config.toml, or '
    'supabase functions deploy --no-verify-jwt). The application checks '
    "each call's signature itself",
  );
}
