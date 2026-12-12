@Tags(['postgres'])
library;

// Windows of derived finds on PostgreSQL: the scenarios the memory store and
// SQLite run (../repository/jdbc/scroll_scenarios.dart), on timestamptz
// keys and the server's collation.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../repository/jdbc/scroll_scenarios.dart';
import '../repository/jdbc/support.dart';
import 'support.dart';

void main() => group('PostgreSQL', () {
  usePostgresServer();
  setUpAll(() => SpringLog.handler = (_) {});
  scrollScenarios(
    (body) => withJdbc(postgres: true, (jdbc) => body(jdbc.sqlPosts)),
  );
}, skip: postgresServerSkip);
