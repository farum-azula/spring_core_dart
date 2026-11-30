import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/src/session/jdbc/jdbc_session_repository.dart';
import 'package:spring_boot_starter_ai/src/session/jdbc/jdbc_session_repository_schema_initializer.dart';
import 'package:spring_boot_starter_ai/src/session/session_repository.dart';
import 'package:spring_boot_starter_ai/src/session_jdbc/jdbc_session_repository_properties.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show
        DataSource,
        DataSourceTransactionManager,
        JdbcTemplate,
        PlatformTransactionManager;

/// The `SessionRepository` on the application's single `DataSource`
/// (PostgreSQL or SQLite), with its tables created as
/// `spring.ai.session.repository.jdbc.*` says; an application's own
/// `SessionRepository` replaces it. The `SessionService` of the session
/// module is built on it.
///
/// Spring AI (Java): `JdbcSessionRepositoryAutoConfiguration`.
@Configuration()
@ConditionalOnProperty(
  'spring.ai.session.repository.jdbc.enabled',
  havingValue: 'true',
)
class JdbcSessionRepositoryConfiguration {
  /// The tables, created at the start (on an embedded database only, by
  /// default).
  @Bean()
  @ConditionalOnSingleCandidate(DataSource)
  @ConditionalOnMissingBean()
  JdbcSessionRepositorySchemaInitializer jdbcSessionRepositorySchemaInitializer(
    DataSource dataSource,
    JdbcSessionRepositoryProperties properties,
    ResourceLoader resourceLoader,
  ) => JdbcSessionRepositorySchemaInitializer(
    dataSource,
    mode: properties.initializeSchema,
    schema: properties.schema,
    platform: properties.platform,
    continueOnError: properties.continueOnError,
    resourceLoader: resourceLoader,
  );

  /// The repository, through the context's `JdbcTemplate` and transaction
  /// manager when they are of [dataSource], so its writes join the
  /// application's transactions.
  @Bean()
  @ConditionalOnSingleCandidate(DataSource)
  @ConditionalOnMissingBean(SessionRepository)
  JdbcSessionRepository jdbcSessionRepository(
    DataSource dataSource,
    JdbcSessionRepositoryProperties properties,
    JdbcTemplate? jdbcTemplate,
    PlatformTransactionManager? transactionManager,
    JdbcSessionRepositorySchemaInitializer? schemaInitializer,
  ) => JdbcSessionRepository(
    dataSource,
    jdbcTemplate: identical(jdbcTemplate?.dataSource, dataSource)
        ? jdbcTemplate
        : null,
    transactionManager: managesDataSource(transactionManager, dataSource)
        ? transactionManager
        : null,
    indexedAttributes: {...properties.indexedAttributes},
    schemaInitializer: schemaInitializer,
  );

  /// Whether [manager] runs the transactions of [dataSource].
  static bool managesDataSource(
    PlatformTransactionManager? manager,
    DataSource dataSource,
  ) =>
      manager is DataSourceTransactionManager &&
      identical(manager.dataSource, dataSource);
}
