// The JdbcSessionRepository on SQLite in memory (the driver of the glue
// the generator wrote into the test application): the contract of every
// SessionRepository, the schema and its initialization, the dialects, and
// the module of `spring.ai.session.repository.jdbc.*` with the
// SessionService on it. PostgreSQL's dialect is the same code with its own
// statements; no PostgreSQL server is reached here.
import 'package:spring_boot_starter_ai/spring_auto_configuration.dart';
import 'package:spring_boot_starter_ai/spring_boot_starter_ai.dart';
import 'package:spring_boot_starter_ai/src/session_jdbc/jdbc_session_repository_properties.dart';
import 'package:spring_boot_starter_data/spring_auto_configuration.dart'
    show springBootStarterDataAutoConfiguration;
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show
        ConnectionSettings,
        DataSource,
        JdbcDriver,
        JdbcTemplate,
        PoolSettings,
        PooledDataSource,
        SqlInitMode;
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import '../spring_gen/app/tools_app.spring.dart';
import 'session_repository_contract.dart';

Future<JdbcDriver> _sqliteDriver() async {
  late JdbcDriver driver;
  await const ApplicationContextRunner()
      .withAutoConfiguration(springBootAutoConfiguration)
      .withAutoConfiguration(springBootStarterRestclientAutoConfiguration)
      .withUserConfiguration($application)
      .withPropertyValues(['spring.ai.chat.client.enabled=false'])
      .withBean<HttpTransport>(MockHttpTransport.new)
      .runAsync((context) async {
        if (context.startupFailure case final failure?) {
          throw StateError('The application did not start: $failure');
        }
        driver = context.getBean<JdbcDriver>(qualifier: 'sqlite3JdbcDriver');
      });
  return driver;
}

PooledDataSource _memory(JdbcDriver driver) => PooledDataSource(
  name: 'sessions',
  driver: driver,
  settings: ConnectionSettings(url: Uri.parse('sqlite::memory:')),
  pool: const PoolSettings(maxSize: 1),
);

Future<List<String>> _tables(DataSource dataSource) =>
    JdbcTemplate(dataSource).queryForList<String>(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name LIKE 'AI_%' ORDER BY name",
    );

void main() {
  late JdbcDriver driver;

  setUpAll(() async => driver = await _sqliteDriver());

  group('JdbcSessionRepository on SQLite', () {
    sessionRepositoryContract(
      () {
        final dataSource = _memory(driver);
        return JdbcSessionRepository(
          dataSource,
          schemaInitializer: JdbcSessionRepositorySchemaInitializer(
            dataSource,
          ),
        );
      },
      dispose: (repository) =>
          (repository as JdbcSessionRepository).dataSource.close(),
    );
  });

  group('the schema', () {
    test('created once on an embedded database, before the first '
        'statement, and again harmlessly', () async {
      final dataSource = _memory(driver);
      final initializer = JdbcSessionRepositorySchemaInitializer(dataSource);
      expect(initializer.isEnabled, isTrue);
      final repository = JdbcSessionRepository(
        dataSource,
        schemaInitializer: initializer,
      );
      expect(await repository.findById('none'), isNull);
      expect(await _tables(dataSource), [
        'AI_SESSION',
        'AI_SESSION_EVENT',
        'AI_SESSION_INDEX',
      ]);
      await JdbcSessionRepositorySchemaInitializer(
        dataSource,
        mode: SqlInitMode.always,
      ).ready;
      expect(await _tables(dataSource), hasLength(3));
      await dataSource.close();
    });

    test('never: no tables, and the repository fails clearly', () async {
      final dataSource = _memory(driver);
      final initializer = JdbcSessionRepositorySchemaInitializer(
        dataSource,
        mode: SqlInitMode.never,
      );
      expect(initializer.isEnabled, isFalse);
      await initializer.ready;
      expect(await _tables(dataSource), isEmpty);
      await expectLater(
        JdbcSessionRepository(dataSource).findById('x'),
        throwsA(isA<Exception>()),
      );
      await dataSource.close();
    });

    test(
      'a file database is not embedded: by default nothing is created',
      () async {
        final dataSource = PooledDataSource(
          name: 'file',
          driver: driver,
          settings: ConnectionSettings(url: Uri.parse('sqlite:file:x.db')),
        );
        expect(
          JdbcSessionRepositorySchemaInitializer(dataSource).isEnabled,
          isFalse,
        );
        expect(
          JdbcSessionRepositorySchemaInitializer(
            dataSource,
            mode: SqlInitMode.always,
          ).isEnabled,
          isTrue,
        );
      },
    );
  });

  group('the dialects', () {
    test("by the data source's database: PostgreSQL and SQLite; another is "
        'refused, naming them', () {
      expect(
        JdbcSessionRepositoryDialect.from(_memory(driver)),
        isA<SqliteJdbcSessionRepositoryDialect>(),
      );
      expect(JdbcSessionRepositoryDialect.known.keys, [
        'postgresql',
        'sqlite',
      ]);
      const postgres = PostgresJdbcSessionRepositoryDialect();
      expect(postgres.platform, 'postgresql');
      expect(postgres.schema, contains('GENERATED BY DEFAULT AS IDENTITY'));
      expect(postgres.upsertSessionSql, contains('ON CONFLICT (id) DO UPDATE'));
      expect(postgres.instant(DateTime.utc(2026)), DateTime.utc(2026));
    });

    test('a keyword is matched as text: its wildcards escaped', () {
      const dialect = SqliteJdbcSessionRepositoryDialect();
      expect(dialect.toKeywordParameter('100%_!'), '%100!%!_!!%');
    });

    test("SQLite's instants: UTC text of a fixed width, so they compare as "
        'text', () {
      const dialect = SqliteJdbcSessionRepositoryDialect();
      expect(
        dialect.instant(DateTime.utc(2026, 3, 1, 10, 15, 30, 123)),
        '2026-03-01T10:15:30.123000Z',
      );
      expect(
        dialect.instant(DateTime.utc(2026, 3, 1, 10, 15, 30, 123, 456)),
        '2026-03-01T10:15:30.123456Z',
      );
      expect(
        dialect.instant(DateTime.utc(2026, 3, 1, 10, 15, 30)),
        '2026-03-01T10:15:30.000000Z',
      );
      final earlier = dialect.instant(DateTime.utc(2026, 3, 1, 10, 15, 30, 1));
      final later = dialect.instant(
        DateTime.utc(2026, 3, 1, 10, 15, 30, 0, 999),
      );
      expect('$later'.compareTo('$earlier'), lessThan(0));
    });
  });

  group('auto-configuration', () {
    ApplicationContextRunner sessions(List<String> properties) =>
        const ApplicationContextRunner()
            .withAutoConfiguration(springBootAutoConfiguration)
            .withAutoConfiguration(springBootStarterDataAutoConfiguration)
            .withAutoConfiguration(springBootStarterAiAutoConfiguration)
            .withAutoConfiguration(
              springBootStarterAiSessionJdbcAutoConfiguration,
              const AutoConfigurationModule(
                after: [
                  'springBootStarterAiAutoConfiguration',
                  'springBootStarterDataAutoConfiguration',
                ],
                before: ['springBootStarterAiSessionAutoConfiguration'],
              ),
            )
            .withAutoConfiguration(springBootStarterAiSessionAutoConfiguration)
            .withPropertyValues([
              'spring.datasource.url=sqlite::memory:',
              'spring.datasource.pool.max-size=1',
              'spring.ai.chat.client.enabled=false',
              ...properties,
            ])
            .withBean<JdbcDriver>(() => driver);

    test("the repository on the application's DataSource, its tables "
        'created, and the SessionService on it', () async {
      await sessions([
        'spring.ai.session.enabled=true',
        'spring.ai.session.repository.jdbc.enabled=true',
        'spring.ai.session.repository.jdbc.indexed-attributes=agentName',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final repository = context.getBean<SessionRepository>();
        expect(repository, isA<JdbcSessionRepository>());
        final jdbc = repository as JdbcSessionRepository;
        expect(jdbc.dataSource, same(context.getBean<DataSource>()));
        expect(jdbc.indexedAttributes, {
          SessionAttributes.principalName,
          SessionAttributes.agentName,
        });
        final service = context.getBean<SessionService>();
        final session = await service.create(
          CreateSessionRequest(
            metadata: {SessionAttributes.agentName: 'librarian'},
          ),
        );
        expect(
          [
            for (final s in await repository.findByMetadata(
              SessionAttributes.agentName,
              'librarian',
            ))
              s.id,
          ],
          [session.id],
        );
        expect(await _tables(jdbc.dataSource), hasLength(3));
      });
    });

    test('the properties: Spring AI defaults, and each one bound', () async {
      await sessions([
        'spring.ai.session.enabled=true',
        'spring.ai.session.repository.jdbc.enabled=true',
      ]).runAsync((context) async {
        final properties = context.getBean<JdbcSessionRepositoryProperties>();
        expect(properties.initializeSchema, SqlInitMode.embedded);
        expect(properties.schema, isNull);
        expect(properties.platform, isNull);
        expect(properties.continueOnError, isTrue);
        expect(properties.indexedAttributes, isEmpty);
      });
      await sessions([
        'spring.ai.session.enabled=true',
        'spring.ai.session.repository.jdbc.enabled=true',
        'spring.ai.session.repository.jdbc.initialize-schema=never',
        'spring.ai.session.repository.jdbc.schema=resources:s-@@platform@@.sql',
        'spring.ai.session.repository.jdbc.platform=lite',
        'spring.ai.session.repository.jdbc.continue-on-error=false',
      ]).runAsync((context) async {
        expect(context.startupFailure, isNull);
        final initializer = context
            .getBean<JdbcSessionRepositorySchemaInitializer>();
        expect(initializer.mode, SqlInitMode.never);
        expect(initializer.schema, 'resources:s-@@platform@@.sql');
        expect(initializer.platform, 'lite');
        expect(initializer.continueOnError, isFalse);
      });
    });

    test('no JDBC repository: switched off, or the application has its '
        'own', () async {
      await sessions(['spring.ai.session.enabled=true']).runAsync((
        context,
      ) async {
        expect(context.startupFailure, isNull);
        expect(context.getBeanNamesForType<JdbcSessionRepository>(), isEmpty);
      });
      final own = InMemorySessionRepository();
      await sessions([
        'spring.ai.session.enabled=true',
        'spring.ai.session.repository.jdbc.enabled=true',
      ]).withBean<SessionRepository>(() => own).runAsync((context) async {
        expect(context.startupFailure, isNull);
        expect(context.getBeanNamesForType<JdbcSessionRepository>(), isEmpty);
        expect(context.getBean<SessionRepository>(), same(own));
      });
    });
  });
}
