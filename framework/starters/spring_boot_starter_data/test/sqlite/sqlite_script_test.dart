// How the browser's SQLite driver cuts a script into statements, which it
// runs one by one.
import 'package:spring_boot_starter_data/src/jdbc/sqlite/web/sqlite_script.dart';
import 'package:test/test.dart';

void main() {
  test('a script is cut after each semicolon, whitespace and all', () {
    expect(sqliteStatements("SELECT 1; INSERT INTO t VALUES ('a');\n"), [
      'SELECT 1;',
      " INSERT INTO t VALUES ('a');",
    ]);
    expect(sqliteStatements('BEGIN;SELECT 1'), ['BEGIN;', 'SELECT 1']);
  });

  test('nothing but semicolons, spaces and comments is no statement', () {
    expect(sqliteStatements(''), isEmpty);
    expect(sqliteStatements(' ;; -- a\n /* b; */ ; '), isEmpty);
    expect(sqliteStatements(';SELECT 1;; -- the end'), ['SELECT 1;']);
  });

  test('a semicolon in a string, a name or a comment cuts nothing', () {
    for (final statement in [
      "SELECT 'a;b', 'it''s; c'",
      'SELECT "a;b", `c;d`, [e;f] FROM t',
      'SELECT 1 /* ; */ + 2 -- ; three\n + 3',
      'SELECT 4 / 2 - 1 -- the end;',
      "SELECT 'open; to the end",
      'SELECT 1 /* open; to the end',
    ]) {
      expect(sqliteStatements(statement), [statement]);
      expect(sqliteStatements('BEGIN;$statement'), ['BEGIN;', statement]);
    }
  });

  test('a trigger is one statement, up to the semicolon after its END', () {
    for (final create in [
      'CREATE TRIGGER',
      'create temp trigger',
      'CREATE /* a */ TEMPORARY TRIGGER IF NOT EXISTS',
      'EXPLAIN QUERY PLAN CREATE TRIGGER',
    ]) {
      final trigger =
          '$create log AFTER UPDATE ON notes BEGIN '
          "UPDATE log SET end = CASE WHEN new.a THEN 'x' ELSE 'y' END; "
          'DELETE FROM drafts; '
          'END;';
      expect(sqliteStatements('$trigger SELECT 1;'), [trigger, ' SELECT 1;']);
    }
  });

  test('BEGIN and END of a transaction, and other CREATEs, are cut', () {
    expect(
      sqliteStatements('BEGIN; CREATE TABLE trigger_log (a); END; SELECT 1'),
      ['BEGIN;', ' CREATE TABLE trigger_log (a);', ' END;', ' SELECT 1'],
    );
  });

  test('a script of many statements is cut in no time', () {
    final script = "INSERT INTO notes VALUES ('milk; bread');" * 20000;
    final watch = Stopwatch()..start();
    expect(sqliteStatements(script), hasLength(20000));
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
