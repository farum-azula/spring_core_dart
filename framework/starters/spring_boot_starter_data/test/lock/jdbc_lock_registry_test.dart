// JdbcLockRegistry on SQLite (a file several pools share, as servers share
// a database), and the registry an application with
// spring.task.scheduling.lock.registry=jdbc gets.
import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_starter_data/spring_auto_configuration.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../sqlite/support.dart';
import 'support.dart';

final class _OwnRegistry implements LockRegistry {
  @override
  DistributedLock obtain(String key) => throw UnimplementedError();
}

void main() {
  late Directory directory;

  setUp(() => directory = newTemp());
  tearDown(() => deleteTemp(directory));

  group('on SQLite', () {
    jdbcLockRegistryContract(
      () async {
        final source = PooledDataSource(
          name: 'sqlite',
          driver: await startDriver(),
          settings: fileSettings(directory, 'locks.db'),
          pool: const PoolSettings(maxSize: 4),
        );
        addTearDown(source.close);
        return source;
      },
      ddlFile: _shipped('lib/sql/lock/sqlite.sql').readAsStringSync(),
    );
  });

  group('the registry itself', () {
    test('a table name that is no name is refused', () async {
      final source = PooledDataSource(
        name: 'sqlite',
        driver: await startDriver(),
        settings: memorySettings(),
      );
      addTearDown(source.close);
      expect(
        () => JdbcLockRegistry(source, table: 'locks; drop table x'),
        throwsArgumentError,
      );
      expect(() => JdbcLockRegistry(source).obtain(''), throwsArgumentError);
    });
  });

  group('auto-configuration', () {
    late JdbcDriver driver;

    setUp(() async => driver = await startDriver());

    ApplicationContextRunner application(List<String> properties) =>
        const ApplicationContextRunner()
            .withAutoConfiguration(springBootStarterDataAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterDataLockRegistryAutoConfiguration,
              const AutoConfigurationModule(
                after: ['springBootStarterDataAutoConfiguration'],
              ),
            )
            .withPropertyValues([
              'spring.task.scheduling.lock.enabled=true',
              'spring.task.scheduling.lock.registry=jdbc',
              ...properties,
            ])
            .withBean<JdbcDriver>(() => driver);

    const memory = [
      'spring.datasource.url=sqlite::memory:',
      'spring.datasource.pool.max-size=1',
    ];

    test('the registry on the primary DataSource, its table created on an '
        'embedded database', () async {
      await application(memory).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final registry = context.getBean<LockRegistry>();
        expect(registry, isA<JdbcLockRegistry>());
        final jdbc = registry as JdbcLockRegistry;
        expect(jdbc.dataSource, same(context.getBean<DataSource>()));
        expect(jdbc.table, 'spring_lock');
        final lock = registry.obtain('report');
        expect(await lock.tryLock(lease: const Duration(minutes: 1)), isTrue);
        await lock.unlock();
      });
    });

    test('spring.data.jdbc.lock-registry.*: the defaults, and each one '
        'bound', () async {
      await application(memory).runAsync((context) async {
        final initializer = context
            .getBean<JdbcLockRegistrySchemaInitializer>();
        expect(initializer.mode, SqlInitMode.embedded);
        expect(initializer.table, 'spring_lock');
      });
      await application([
        'spring.datasource.url=sqlite:file:${directory.path}/locks.db',
        'spring.data.jdbc.lock-registry.table=job_locks',
        'spring.data.jdbc.lock-registry.initialize-schema=always',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final initializer = context
            .getBean<JdbcLockRegistrySchemaInitializer>();
        expect(initializer.mode, SqlInitMode.always);
        expect(initializer.table, 'job_locks');
        expect(
          (context.getBean<LockRegistry>() as JdbcLockRegistry).table,
          'job_locks',
        );
      });
    });

    test('a database the initializer may not touch and no table: the start '
        'fails, saying what to run or set', () async {
      for (final properties in [
        // Not embedded: a file.
        ['spring.datasource.url=sqlite:file:${directory.path}/locks.db'],
        [...memory, 'spring.data.jdbc.lock-registry.initialize-schema=never'],
      ]) {
        await application(properties).runAsync((context) async {
          expect(
            '${context.startupFailure}',
            allOf(
              contains('spring_lock'),
              contains('spring.data.jdbc.lock-registry.initialize-schema'),
              contains('sql/lock/'),
            ),
            reason: '$properties',
          );
        });
      }
    });

    test('jdbc without a primary DataSource: the start fails naming '
        'spring.datasource.url', () async {
      await application(const []).runAsync((context) async {
        expect(
          '${context.startupFailure}',
          allOf(
            contains('spring.task.scheduling.lock.registry'),
            contains('spring.datasource.url'),
          ),
        );
      });
    });

    test("the application's own LockRegistry: no JDBC registry", () async {
      final own = _OwnRegistry();
      await application(
        memory,
      ).withBean<LockRegistry>(() => own).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBeanNamesForType<JdbcLockRegistry>(), isEmpty);
        expect(
          context.getBeanNamesForType<JdbcLockRegistrySchemaInitializer>(),
          isEmpty,
        );
        expect(context.getBean<LockRegistry>(), same(own));
      });
    });

    test('another registry asked for, or the locks off: none', () async {
      for (final properties in [
        [...memory, 'spring.task.scheduling.lock.registry=memory'],
        [...memory, 'spring.task.scheduling.lock.enabled=false'],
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
    test(
      'the module is in the build only when '
      'spring.task.scheduling.lock.registry names jdbc, without a profile '
      'or in one, with the locks on',
      () {
        final source = _shipped(
          'lib/spring_auto_configuration.dart',
        ).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
        final declaration = source.indexOf(
          'final BeanModule springBootStarterDataLockRegistryAutoConfiguration',
        );
        expect(declaration, greaterThan(0));
        final annotation = source.substring(
          source.lastIndexOf('@AutoConfigurationModule(', declaration),
          declaration,
        );
        expect(
          annotation,
          allOf(
            contains(
              'AutoConfigurationBuild.named( '
              "'spring.task.scheduling.lock.registry', 'jdbc',",
            ),
            contains('whenMissing: BuildInclusion.never'),
            contains(
              "AutoConfigurationBuild( 'spring.task.scheduling.lock.enabled', "
              'whenMissing: BuildInclusion.never',
            ),
            contains('anyProfile: true'),
          ),
        );
      },
    );

    test("the example's application, without the switch, has none of it", () {
      final generated = _shipped(
        'example/spring_gen/example.spring.dart',
      ).readAsStringSync();
      expect(generated, contains('springBootStarterDataAutoConfiguration'));
      expect(generated, isNot(contains('LockRegistry')));
    });
  });
}

// The file of this package, wherever the tests are run from.
File _shipped(String path) => File.fromUri(
  Isolate.resolvePackageUriSync(
    Uri.parse('package:spring_boot_starter_data/spring_boot_starter_data.dart'),
  )!.resolve('../$path'),
);
