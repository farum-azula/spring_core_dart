import 'package:spring_boot_dart/spring_boot_dart.dart';
import 'package:spring_boot_starter_ai/spring_gen/src/session_jdbc/session_jdbc.spring.dart';

/// The JDBC session repository's module, scanned in this folder: in the
/// build only when `spring.ai.session.enabled` and
/// `spring.ai.session.repository.jdbc.enabled` are `true`.
@ComponentScan()
final BeanModule sessionJdbcBeans = $sessionJdbcBeans;
