// What the browser tests share: the driver bean the generator wired into
// ../app/sqlite_app.spring.dart, data sources of their own names, and a look at
// what IndexedDB holds that no connection of the page takes part in.
import 'dart:math';
import 'dart:typed_data';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:spring_boot_starter_data/sqlite_web.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';

import '../../spring_gen/sqlite/app/sqlite_app.spring.dart';

/// The driver of the started application.
Future<SqliteWebJdbcDriver> webDriver() async {
  late SqliteWebJdbcDriver driver;
  await const ApplicationContextRunner()
      .withUserConfiguration($application)
      .runAsync((context) async {
        if (context.startupFailure case final failure?) {
          throw StateError('The application did not start: $failure');
        }
        driver = context.getBean<JdbcDriver>(
          qualifier: 'sqlite3JdbcDriver',
        ) as SqliteWebJdbcDriver;
      });
  return driver;
}

final _random = Random();

/// The name of a database no other test has.
String newName() => 'test-${_random.nextInt(1 << 31)}.db';

/// The settings of the database [name].
ConnectionSettings settingsOf(
  String name, {
  String query = '',
  Map<String, String> properties = const {},
}) => ConnectionSettings(
  url: Uri.parse('sqlite:file:$name$query'),
  properties: {'busy-timeout': '300', ...properties},
);

/// A pool of [size] connections to the database [name].
PooledDataSource poolOf(JdbcDriver driver, String name, {int size = 1}) =>
    PooledDataSource(
      name: name,
      driver: driver,
      settings: settingsOf(name),
      pool: PoolSettings(maxSize: size),
    );

/// The rows of [sql] in the database [name] as IndexedDB holds it now: read
/// by a module and a copy of the files of its own, past every connection
/// and lock of the page.
Future<List<List<Object?>>> stored(
  SqliteWebBinding binding,
  String name,
  String sql,
) async {
  final module = await binding.load(await moduleBytes());
  final files = await module.openFiles('sqlite:$name', SqliteFileLocks());
  final database = files.open('/$name', mode: SqliteOpenMode.readOnly);
  try {
    return database.select(sql).rows;
  } finally {
    database.close();
    await files.close();
  }
}

/// The module beside the page.
Future<Uint8List> moduleBytes() async {
  final address = WebPage.current.address!.resolve('sqlite3.wasm');
  return Uint8List.fromList(
    await DefaultResourceLoader().getResource('$address').readAsBytes(),
  );
}

/// What [action] throws, which the test expects.
Future<Object> failureOf(Future<Object?> Function() action) async {
  try {
    await action();
  } on Object catch (error) {
    return error;
  }
  throw StateError('The action did not fail');
}
