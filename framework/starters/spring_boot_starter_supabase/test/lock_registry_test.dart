@Tags(['supabase'])
library;

// SupabaseLockRegistry: the contract of every shared LockRegistry (the
// data starter's, run here over the fake PostgREST), the calls it makes
// (two database functions and a delete, as the service role, whoever
// asks), the errors that say what to do, the registry an application with
// spring.task.scheduling.lock.registry=supabase gets, and its build switch.
import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_auto_configuration.dart';
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../../spring_boot_starter_data/test/lock/lock_registry_contract.dart';
import 'app_support.dart';
import 'fake_postgrest.dart';
import 'stores_support.dart';

final class _OwnRegistry implements LockRegistry {
  @override
  DistributedLock obtain(String key) => throw UnimplementedError();
}

const _minute = Duration(minutes: 1);

void main() {
  group('on the REST API', () {
    late FakePostgrest db;

    setUp(() => db = lockDatabase());

    lockRegistryContract(
      () async => SupabaseLockRegistry(
        http: storeHttp(db, serviceCredentials()),
        credentials: serviceCredentials(),
        idleBetweenTries: const Duration(milliseconds: 20),
      ),
    );
  });

  group('the calls', () {
    late FakePostgrest db;
    late SupabaseLockRegistry registry;

    setUp(() {
      db = lockDatabase();
      final credentials = serviceCredentials();
      registry = SupabaseLockRegistry(
        http: storeHttp(db, credentials),
        credentials: credentials,
      );
    });

    test('taking, renewing and giving up a lock are one call each, as the '
        'service role whoever asks', () async {
      final lock = registry.obtain('report:monthly');
      final taken = await asUser(
        'ada',
        () => lock.tryLock(lease: const Duration(seconds: 90)),
      );
      expect(taken, isTrue);
      await lock.renew(_minute);
      await lock.unlock();

      final [acquire, renew, release] = db.requests;
      for (final request in db.requests) {
        expect(request.headers['apikey'], 'service-key');
        expect(request.headers['Authorization'], 'Bearer service-key');
      }
      expect(acquire.method, HttpMethod.post);
      expect(acquire.resource, 'rpc/spring_lock_acquire');
      final arguments = jsonDecode(acquire.body!) as Map<String, Object?>;
      expect(arguments, {
        'p_key': 'report:monthly',
        'p_holder': matches(RegExp(r'^[0-9a-f]{32}$')),
        'p_lease': 90,
      });
      expect(renew.resource, 'rpc/spring_lock_renew');
      expect(jsonDecode(renew.body!), {
        'p_key': 'report:monthly',
        'p_holder': arguments['p_holder'],
        'p_lease': 60,
      });
      expect(release.method, HttpMethod.delete);
      expect(release.resource, 'spring_lock');
      expect(release.parameters, [
        'lock_key=eq.report:monthly',
        'holder=eq.${arguments['p_holder']}',
      ]);
      expect(release.prefers('count=exact'), isTrue);
      expect(db.table('spring_lock').rows, isEmpty);
    });

    test('a key with the syntax of the REST API is data', () async {
      for (final key in [
        'a,b',
        'x)or(1.eq.1',
        'k&holder=eq.x',
        'name.eq.y',
        'emoji 😀',
      ]) {
        final lock = registry.obtain(key);
        expect(await lock.tryLock(lease: _minute), isTrue, reason: key);
        expect(await registry.obtain(key).tryLock(lease: _minute), isFalse);
        await lock.unlock();
      }
      expect(db.table('spring_lock').rows, isEmpty);
    });

    test('another table: its functions are named after it', () async {
      final other = lockDatabase(table: 'job_locks');
      final credentials = serviceCredentials();
      final jobs = SupabaseLockRegistry(
        http: storeHttp(other, credentials),
        credentials: credentials,
        table: 'job_locks',
      );
      expect(jobs.acquireFunction, 'job_locks_acquire');
      expect(jobs.renewFunction, 'job_locks_renew');
      final lock = jobs.obtain('report');
      expect(await lock.tryLock(lease: _minute), isTrue);
      await lock.unlock();
      expect(
        [for (final r in other.requests) r.resource],
        ['rpc/job_locks_acquire', 'job_locks'],
      );
    });

    test('a table name that is no name is refused', () {
      for (final table in ['locks; drop table x', 'a.b.c', '', '1locks']) {
        expect(
          () => SupabaseLockRegistry(
            http: storeHttp(db, serviceCredentials()),
            credentials: serviceCredentials(),
            table: table,
          ),
          throwsArgumentError,
          reason: table,
        );
      }
    });

    test('a project without the migration: the error names the table, the '
        'function and the command that writes the migration', () async {
      final empty = FakePostgrest();
      final credentials = serviceCredentials();
      final locks = SupabaseLockRegistry(
        http: storeHttp(empty, credentials),
        credentials: credentials,
      );
      await expectLater(
        locks.obtain('report').tryLock(lease: _minute),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('spring_lock_acquire'),
              contains('dart run spring_boot_starter_supabase:migrations'),
              contains('spring.task.scheduling.lock.registry'),
            ),
          ),
        ),
      );
    });

    test('a lock given up by its holder while another holds it: the loss is '
        'reported and the other keeps it', () async {
      final mine = registry.obtain('report');
      expect(
        await mine.tryLock(lease: const Duration(milliseconds: 100)),
        isTrue,
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final theirs = registry.obtain('report');
      expect(await theirs.tryLock(lease: _minute), isTrue);
      await expectLater(mine.unlock(), throwsA(isA<LockLostException>()));
      expect(db.table('spring_lock').rows, hasLength(1));
      await theirs.unlock();
    });
  });

  group('auto-configuration', () {
    late FakePostgrest db;

    setUp(() => db = lockDatabase());

    ApplicationContextRunner application(List<String> properties) =>
        baseRunner()
            .withAutoConfiguration(
              springBootStarterSupabaseLockRegistryAutoConfiguration,
              const AutoConfigurationModule(
                after: ['springBootStarterSupabaseAutoConfiguration'],
              ),
            )
            .withPropertyValues([
              'spring.task.scheduling.lock.enabled=true',
              'spring.task.scheduling.lock.registry=supabase',
              ...properties,
            ])
            .withBean<HttpTransport>(() => db);

    const project = [
      'spring.supabase.url=https://abcd.supabase.co',
      'spring.supabase.anon-key=anon-key',
      'spring.supabase.service-role-key=service-key',
    ];

    test('the registry over the REST API of the project, as the service '
        'role', () async {
      await application(project).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final registry = context.getBean<LockRegistry>();
        expect(registry, isA<SupabaseLockRegistry>());
        expect((registry as SupabaseLockRegistry).table, 'spring_lock');
        final lock = registry.obtain('report');
        expect(await lock.tryLock(lease: _minute), isTrue);
        await lock.unlock();
        expect(db.requests.first.headers['apikey'], 'service-key');
      });
    });

    test('spring.supabase.lock-registry.table names the table', () async {
      db = lockDatabase(table: 'job_locks');
      await application([
        ...project,
        'spring.supabase.lock-registry.table=job_locks',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final registry = context.getBean<SupabaseLockRegistry>();
        expect(registry.table, 'job_locks');
        expect(
          await registry.obtain('report').tryLock(lease: _minute),
          isTrue,
        );
      });
    });

    test('spring.supabase.db.schema: the functions and the table of that '
        'schema', () async {
      db = FakePostgrest(
        tables: lockTables(),
        functions: lockFunctions(),
        schemas: const ['jobs'],
      );
      await application([
        ...project,
        'spring.supabase.db.schema=jobs',
      ]).runAsync((context) async {
        final lock = context.getBean<LockRegistry>().obtain('report');
        expect(await lock.tryLock(lease: _minute), isTrue);
        await lock.unlock();
        expect(db.requests.first.headers['Content-Profile'], 'jobs');
        expect(db.requests.last.headers['Content-Profile'], 'jobs');
      });
    });

    test('without the service role key the start fails naming '
        'spring.supabase.service-role-key', () async {
      await application([
        'spring.supabase.url=https://abcd.supabase.co',
        'spring.supabase.anon-key=anon-key',
      ]).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          allOf(
            contains('spring.supabase.service-role-key'),
            contains('spring.task.scheduling.lock.registry'),
          ),
        );
      });
    });

    test('without the project the start fails naming '
        'spring.supabase.url', () async {
      await application(const []).runAsync((context) async {
        expect('${context.startupFailure}', contains('spring.supabase.url'));
      });
    });

    test("the application's own LockRegistry: no Supabase registry", () async {
      final own = _OwnRegistry();
      await application(
        project,
      ).withBean<LockRegistry>(() => own).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBeanNamesForType<SupabaseLockRegistry>(), isEmpty);
        expect(context.getBean<LockRegistry>(), same(own));
      });
    });

    test('another registry asked for, or the locks off: none', () async {
      for (final properties in [
        [...project, 'spring.task.scheduling.lock.registry=memory'],
        [...project, 'spring.task.scheduling.lock.enabled=false'],
      ]) {
        await application(properties).runAsync((context) async {
          expect(context.startupFailure, isNull);
          expect(
            context.getBeanNamesForType<LockRegistry>(),
            isEmpty,
            reason: '$properties',
          );
        });
      }
    });
  });

  group('the build switch', () {
    test('the module is in the build only when '
        'spring.task.scheduling.lock.registry names supabase, without a '
        'profile or in one, with the locks on', () {
      final annotation = moduleAnnotation(
        'springBootStarterSupabaseLockRegistryAutoConfiguration',
      );
      expect(
        annotation,
        allOf(
          contains(
            'AutoConfigurationBuild.named( '
            "'spring.task.scheduling.lock.registry', 'supabase',",
          ),
          contains('whenMissing: BuildInclusion.never'),
          contains(
            "AutoConfigurationBuild( 'spring.task.scheduling.lock.enabled', "
            'whenMissing: BuildInclusion.never',
          ),
          contains('anyProfile: true'),
        ),
      );
    });

    test("the example's application, without the switch, has none of it", () {
      final generated = shipped('example/spring_gen/example.spring.dart');
      expect(generated, contains('springBootStarterSupabaseAutoConfiguration'));
      expect(generated, isNot(contains('LockRegistry')));
    });
  });
}
