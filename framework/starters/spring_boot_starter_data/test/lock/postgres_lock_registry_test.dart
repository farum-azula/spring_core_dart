@Tags(['postgres'])
library;

// JdbcLockRegistry on a PostgreSQL server: the same checks as on SQLite,
// over pools of several connections.
import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

import '../postgres/support.dart';
import 'support.dart';

void main() {
  group('on PostgreSQL', skip: postgresServerSkip, () {
    usePostgresServer();

    late String schema;
    setUp(() async => schema = await newSchema());

    jdbcLockRegistryContract(
      () => postgresSource(schema, maxSize: 8),
      ddlFile: _shipped('lib/sql/lock/postgresql.sql').readAsStringSync(),
    );
  });
}

// The file of this package, wherever the tests are run from.
File _shipped(String path) => File.fromUri(
  Isolate.resolvePackageUriSync(
    Uri.parse('package:spring_boot_starter_data/spring_boot_starter_data.dart'),
  )!.resolve('../$path'),
);
