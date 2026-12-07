import 'dart:async';

import 'package:spring_boot_dart/spring_boot_dart.dart'
    show InitializingBean, ResourceLoader, SpringLog;
import 'package:spring_boot_starter_ai/src/session/jdbc/jdbc_session_repository_dialect.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show
        DataSource,
        JdbcTemplate,
        ScriptDatabaseInitializer,
        ScriptUtils,
        SqlInitMode;

/// Creates the tables of a `JdbcSessionRepository`: the dialect's schema,
/// or the script at [schema] (`@@platform@@` in it replaced by the
/// platform), as [mode] says: on an embedded (in-memory) database only by
/// default, `always`, or `never`. Every statement is `IF NOT EXISTS`, so
/// it runs at every start; with [continueOnError] a failed statement is
/// logged and skipped.
///
/// [ready] runs it once (again after a failure); the repository waits for
/// it before its first statement, and as a bean it runs at the start
/// ([afterPropertiesSet]), where a failure stops the start.
///
/// Spring AI (Java): `JdbcSessionRepositorySchemaInitializer`, a
/// `DataSourceScriptDatabaseInitializer` of
/// `spring.ai.session.repository.jdbc.*`.
final class JdbcSessionRepositorySchemaInitializer implements InitializingBean {
  /// The initializer of [dataSource]'s schema; the [dialect] is the
  /// database's unless given, a [schema] location is read through
  /// [resourceLoader].
  JdbcSessionRepositorySchemaInitializer(
    this.dataSource, {
    this.mode = SqlInitMode.embedded,
    this.schema,
    this.platform,
    this.continueOnError = true,
    JdbcSessionRepositoryDialect? dialect,
    this.resourceLoader,
  }) : dialect = dialect ?? JdbcSessionRepositoryDialect.from(dataSource);

  static const _log = SpringLog('spring.ai.session.jdbc');

  /// The database.
  final DataSource dataSource;

  /// When the script runs.
  final SqlInitMode mode;

  /// The location of a script of the application's own; `null` for the
  /// dialect's schema.
  final String? schema;

  /// The platform of `@@platform@@`; `null` for the dialect's.
  final String? platform;

  /// Whether a failed statement is logged and skipped.
  final bool continueOnError;

  /// The database's statements and schema.
  final JdbcSessionRepositoryDialect dialect;

  /// What reads [schema].
  final ResourceLoader? resourceLoader;

  Future<void>? _ready;

  /// Whether [mode] lets the script run on [dataSource].
  bool get isEnabled => switch (mode) {
    SqlInitMode.never => false,
    SqlInitMode.always => true,
    SqlInitMode.embedded => ScriptDatabaseInitializer.isEmbedded(dataSource),
  };

  /// Completes when the tables are there (the script ran, or was not to
  /// run); fails with the reason when it could not run.
  Future<void> get ready => _ready ??= _initialize().catchError((
    Object error,
    StackTrace stackTrace,
  ) {
    _ready = null;
    Error.throwWithStackTrace(error, stackTrace);
  });

  @override
  Future<void> afterPropertiesSet() => ready;

  Future<void> _initialize() async {
    if (!isEnabled) {
      return;
    }
    final location = schema?.replaceAll(
      '@@platform@@',
      platform ?? dialect.platform,
    );
    final script = location == null ? dialect.schema : await _read(location);
    final description = location ?? 'the ${dialect.platform} session schema';
    _log.info('Executing SQL script from $description');
    await JdbcTemplate(dataSource).executeWithConnection(
      (connection) => ScriptUtils.executeSqlScript(
        connection,
        script,
        description: description,
        continueOnError: continueOnError,
      ),
    );
  }

  Future<String> _read(String location) {
    final loader =
        resourceLoader ??
        (throw StateError(
          'spring.ai.session.repository.jdbc.schema is $location: a '
          'ResourceLoader is needed to read it',
        ));
    return loader.getResource(location).readAsString();
  }
}
