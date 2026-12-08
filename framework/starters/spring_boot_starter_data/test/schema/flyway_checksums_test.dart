// The migrations' checksums against Flyway's own: the contents and
// checksums of test/vectors/flyway_checksums.json were written by Flyway
// (the version Spring Boot manages) in tool/security_reference
// (FlywayChecksums), so a history Flyway wrote goes on here.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

File _packageFile(String path) => File.fromUri(
  Isolate.resolvePackageUriSync(
    Uri.parse('package:spring_boot_starter_data/'),
  )!.resolve('../$path'),
);

void main() {
  final vectors = (jsonDecode(
    _packageFile(
      'test/vectors/flyway_checksums.json',
    ).readAsStringSync(),
  ) as List).cast<Map<String, Object?>>();

  test('the vectors cover what they should', () {
    expect(vectors.length, greaterThanOrEqualTo(15));
    expect(vectors.any((v) => (v['checksum']! as int) < 0), isTrue);
  });

  for (final vector in vectors) {
    test("${vector['name']}: Flyway's checksum", () {
      expect(
        ResolvedMigration.checksumOf(vector['content']! as String),
        vector['checksum'],
      );
    });
  }
}
