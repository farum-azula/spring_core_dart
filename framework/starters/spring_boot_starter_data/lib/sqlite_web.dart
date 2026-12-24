/// SQLite in a browser: what the code generator writes against, for an
/// application compiled for the web that lists `sqlite3`.
///
/// Applications do not import it: they set `spring.datasource.url` and use
/// their repositories, templates and `@Transactional` methods as on any
/// other platform. The generated module imports it on the web only, so a
/// native build has none of it.
///
/// The generated code gives a [SqliteWebBinding] over
/// `package:sqlite3/wasm.dart` to a [SqliteWebJdbcDriver], which does the
/// rest: it reads the module (`sqlite3.wasm`), locks the database for this
/// tab, keeps its file in IndexedDB and completes a commit once it is there.
library;

import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_web_binding.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_web_jdbc_driver.dart';

export 'src/jdbc/sqlite/web/sqlite_file_locks.dart';
export 'src/jdbc/sqlite/web/sqlite_web_binding.dart';
export 'src/jdbc/sqlite/web/sqlite_web_databases.dart' show SqliteWebDatabases;
export 'src/jdbc/sqlite/web/sqlite_web_jdbc_driver.dart';
export 'src/jdbc/sqlite/web/web_page.dart';
