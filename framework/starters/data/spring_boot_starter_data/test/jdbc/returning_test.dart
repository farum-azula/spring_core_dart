// SqlDialect.returning: the RETURNING clause the key holder's key column
// adds to a change goes after its last token, whatever follows it (a `;`, a
// comment, blanks), and quotes, comments and literals in the statement are
// skipped as text.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

void main() {
  const sqlite = SqliteDialect();
  const postgres = PostgresDialect();

  group('the clause goes after the last token', () {
    final cases = {
      'INSERT INTO t (a) VALUES (?)': 'INSERT INTO t (a) VALUES (?)',
      'INSERT INTO t (a) VALUES (?);': 'INSERT INTO t (a) VALUES (?)',
      'INSERT INTO t (a) VALUES (?) ;\n  ': 'INSERT INTO t (a) VALUES (?)',
      'INSERT INTO t (a) VALUES (?) -- the first':
          'INSERT INTO t (a) VALUES (?)',
      'INSERT INTO t (a) VALUES (?); -- the first\n':
          'INSERT INTO t (a) VALUES (?)',
      'INSERT INTO t (a) VALUES (?) /* the first */':
          'INSERT INTO t (a) VALUES (?)',
      'INSERT INTO t (a) /* inside */ VALUES (?)':
          'INSERT INTO t (a) /* inside */ VALUES (?)',
      "INSERT INTO t (a) VALUES ('a -- b; c')":
          "INSERT INTO t (a) VALUES ('a -- b; c')",
      "INSERT INTO t (a) VALUES ('it''s')":
          "INSERT INTO t (a) VALUES ('it''s')",
      'INSERT INTO "odd -- table" (a) VALUES (?)':
          'INSERT INTO "odd -- table" (a) VALUES (?)',
      'INSERT INTO t (a) VALUES (?)\n-- one\n/* two */;':
          'INSERT INTO t (a) VALUES (?)',
    };
    for (final MapEntry(key: sql, value: statement) in cases.entries) {
      test(sql.replaceAll('\n', r'\n'), () {
        expect(sqlite.returning(sql, 'id'), '$statement RETURNING "id"');
        expect(postgres.returning(sql, 'id'), '$statement RETURNING "id"');
      });
    }
  });

  test(r'a $tag$ literal is text', () {
    const sql = r"INSERT INTO t (a) VALUES ($x$ -- ; ' $x$);";
    expect(
      postgres.returning(sql, 'id'),
      r"INSERT INTO t (a) VALUES ($x$ -- ; ' $x$) RETURNING "
      '"id"',
    );
  });

  test("a backslash escapes in an E'...' string, not in a plain one", () {
    expect(
      postgres.returning(r"INSERT INTO t (a) VALUES (E'it\'s') -- c", 'id'),
      r"INSERT INTO t (a) VALUES (E'it\'s') RETURNING "
      '"id"',
    );
    expect(
      postgres.returning(r"INSERT INTO t (a) VALUES ('C:\') -- c", 'id'),
      r"INSERT INTO t (a) VALUES ('C:\') RETURNING "
      '"id"',
    );
  });

  test('without a column, every column; a column name is quoted', () {
    expect(
      postgres.returning('INSERT INTO t DEFAULT VALUES;', null),
      'INSERT INTO t DEFAULT VALUES RETURNING *',
    );
    expect(
      sqlite.returning('INSERT INTO t DEFAULT VALUES', 'a"b'),
      'INSERT INTO t DEFAULT VALUES RETURNING "a""b"',
    );
  });
}
