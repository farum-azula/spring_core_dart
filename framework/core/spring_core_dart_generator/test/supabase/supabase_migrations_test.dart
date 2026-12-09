// Where the build finds the schema of a package's Supabase project: the
// nearest supabase/config.toml in the package's directory or above it, up
// to the repository's root; its migrations in the order of their names,
// its declarative schemas apart.
import 'dart:io';

import 'package:spring_core_dart_generator/src/supabase/supabase_migrations.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('supabase_project'));
  tearDown(() => root.deleteSync(recursive: true));

  void write(String path, [String content = '']) => File('${root.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  Uri directory(String path) =>
      (Directory('${root.path}/$path')..createSync(recursive: true)).uri;

  test('the project beside the package: its migrations in the order of '
      'their names, its schemas apart', () {
    write('supabase/config.toml');
    write('supabase/migrations/20260102_b.sql', 'b');
    write('supabase/migrations/20260101_a.sql', 'a');
    write('supabase/migrations/notes.txt', 'not sql');
    write('supabase/schemas/books.sql', 'books');
    write('supabase/seed.sql', 'insert');
    expect(SupabaseMigrations.find(directory('app')), [
      ['a', 'b'],
      ['books'],
    ]);
  });

  test('the nearest project wins', () {
    write('supabase/config.toml');
    write('supabase/migrations/1_outer.sql', 'outer');
    write('app/supabase/config.toml');
    write('app/supabase/migrations/1_inner.sql', 'inner');
    expect(SupabaseMigrations.find(directory('app')), [
      ['inner'],
    ]);
  });

  test('no project above the root of the repository, none without a '
      'config.toml, none without a directory', () {
    write('supabase/config.toml');
    write('supabase/migrations/1_a.sql', 'a');
    write('repo/.git/HEAD');
    expect(SupabaseMigrations.find(directory('repo/app')), isEmpty);
    write('other/supabase/migrations/1_a.sql', 'a');
    write('other/.git');
    expect(SupabaseMigrations.find(directory('other/app')), isEmpty);
    expect(SupabaseMigrations.find(null), isEmpty);
  });
}
