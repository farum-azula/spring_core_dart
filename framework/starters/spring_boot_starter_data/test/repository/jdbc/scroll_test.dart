// Windows of derived finds on the memory store and on SQLite: the
// scenarios of scroll_scenarios.dart, and the SQL a window is read with.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import 'scroll_scenarios.dart';
import 'support.dart';

void main() {
  setUpAll(() => SpringLog.handler = (_) {});

  group('memory', () {
    scrollScenarios((body) => withJdbc((jdbc) => body(jdbc.memoryPosts)));
  });

  group('SQLite', () {
    scrollScenarios((body) => withJdbc((jdbc) => body(jdbc.sqlPosts)));

    Future<List<String>> statements(Future<void> Function() action) async {
      final records = <SpringLogRecord>[];
      SpringLog.setLevel('spring.jdbc.core.JdbcTemplate', SpringLogLevel.debug);
      final stop = SpringLog.listen(records.add);
      try {
        await action();
      } finally {
        stop();
        SpringLog.resetLevels();
      }
      return [
        for (final r in records)
          if (r.loggerName == 'spring.jdbc.core.JdbcTemplate' &&
              r.message.contains('select'))
            r.message,
      ];
    }

    test('one direction is one comparison of row values, with one row more '
        'than the window', () {
      return withJdbc((jdbc) async {
        final posts = jdbc.sqlPosts;
        await posts.saveAll(seedPosts());
        final first = await posts.findFirst2ByOrderByScore(
          ScrollPosition.keyset(),
        );
        final sql = await statements(
          () => posts.findFirst2ByOrderByScore(first.positionAt(1)),
        );
        expect(
          sql.single.toLowerCase(),
          allOf(
            contains('where ("score", "id") > (?, ?)'),
            contains('order by "score" asc'),
            contains('limit 3'),
          ),
        );
      });
    });

    test('mixed directions (newest first, the id ascending as Spring Data '
        'appends it) are alternatives, the filter kept apart', () {
      return withJdbc((jdbc) async {
        final posts = jdbc.sqlPosts;
        await posts.saveAll(seedPosts());
        final first = await posts.findFirst3ByOrderByScoreAscCreatedAtDesc(
          ScrollPosition.keyset(),
        );
        final sql = await statements(
          () => posts.findFirst3ByOrderByScoreAscCreatedAtDesc(
            first.positionAt(2),
          ),
        );
        expect(
          sql.single.toLowerCase(),
          contains(
            'where ("score" > ? or ("score" = ? and "created_at" < ?) or '
            '("score" = ? and "created_at" = ? and "id" > ?))',
          ),
        );
        final ann = await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
          'ann',
          ScrollPosition.keyset(),
        );
        final filtered = await statements(
          () => posts.findFirst3ByAuthorOrderByCreatedAtDesc(
            'ann',
            ann.positionAt(2),
          ),
        );
        expect(
          filtered.single,
          contains(
            'where (("author" = ?)) and ("created_at" < ? or '
            '("created_at" = ? and "id" > ?))',
          ),
        );
      });
    });

    test('an offset scroll reads from the item after the position', () {
      return withJdbc((jdbc) async {
        final posts = jdbc.sqlPosts;
        await posts.saveAll(seedPosts());
        final sql = await statements(
          () => posts.findFirst3ByOrderByCreatedAtDesc(
            ScrollPosition.offset(2),
          ),
        );
        expect(
          sql.single.toLowerCase(),
          allOf(contains('limit 4'), contains('offset 3')),
        );
      });
    });
  });
}
