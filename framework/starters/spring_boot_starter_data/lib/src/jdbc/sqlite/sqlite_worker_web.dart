import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_binding.dart';
import 'package:spring_boot_starter_data/src/jdbc/sqlite/sqlite_engine.dart';

/// Opens the database of [request] in place: the web has no isolates, so a
/// connection that asks for a worker runs as one that does not.
Future<SqliteEngine> startSqliteWorker(
  SqliteBinding binding,
  SqliteOpenRequest request,
) async => LocalSqliteEngine(binding, request);
