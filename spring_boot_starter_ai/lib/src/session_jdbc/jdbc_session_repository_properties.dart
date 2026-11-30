import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart'
    show SqlInitMode;

/// The `spring.ai.session.repository.jdbc.*` properties: the sessions on
/// the application's SQL database (PostgreSQL or SQLite).
///
/// ```yaml
/// spring:
///   ai:
///     session:
///       enabled: true
///       repository:
///         jdbc:
///           enabled: true
///           initialize-schema: always
///           indexed-attributes: [agentName]
/// ```
///
/// Spring AI (Java): `JdbcSessionRepositoryProperties`
/// (`DatabaseInitializationProperties`: `initialize-schema`, `schema`,
/// `platform`, `continue-on-error`). `enabled` is this starter's build
/// switch: Spring adds the jar instead.
@ConfigurationProperties('spring.ai.session.repository.jdbc')
class JdbcSessionRepositoryProperties {
  /// Whether the JDBC session repository's module is in the build and
  /// makes the `jdbcSessionRepository` bean (with `spring.ai.session.
  /// enabled`). Default: `false`.
  bool enabled = false;

  /// When the schema is created: `embedded` (an in-memory database only),
  /// `always`, `never`. Default: `embedded`.
  SqlInitMode initializeSchema = SqlInitMode.embedded;

  /// The location of a schema script of the application's own
  /// (`resources:session-@@platform@@.sql`). Default: the schema of the
  /// database's dialect.
  String? schema;

  /// The platform of `@@platform@@` in [schema]. Default: the database's
  /// (`postgresql`, `sqlite`).
  String? platform;

  /// Whether a failed statement of the schema is logged and skipped.
  /// Default: `true`.
  bool continueOnError = true;

  /// The metadata keys indexed for `findByMetadata`, besides the
  /// principal (always indexed). Default: none.
  List<String> indexedAttributes = [];
}
