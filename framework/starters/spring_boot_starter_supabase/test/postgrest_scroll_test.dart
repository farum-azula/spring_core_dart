// Windows over the REST API: what a derived find and a @PostgrestQuery that
// take a ScrollPosition or a Pageable ask of PostgREST (the order with the
// id last, one row more than the window, the keys as filters, the offset),
// and the limit= of a Limit, on a fake transport. The stack runs the same
// against a real database (stack_scroll_test.dart).
@Tags(['supabase'])
library;

import 'dart:convert';

import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:spring_boot_starter_test/spring_boot_starter_test.dart';
import 'package:test/test.dart';

import 'app_support.dart';
import 'postgrest_injection_test.dart' show injectionProbes;

final _start = DateTime.utc(2026, 3, 1, 9);

// The one value of a query parameter.
List<String> _one(String value) => [value];

Map<String, Object?> _row(int id, {int minute = 0, int score = 0}) => {
  'id': id,
  'author': 'ann',
  'title': 'post $id',
  'created_at': _start.add(Duration(minutes: minute)).toIso8601String(),
  'score': score,
};

void main() {
  late MockHttpTransport transport;

  setUp(() => transport = MockHttpTransport());

  Future<void> withPosts(
    Future<void> Function(Posts posts, AssertableApplicationContext context)
    body,
  ) => appRunner(transport).runAsync((context) async {
    expect(context.startupFailure, isNull);
    await body(context.getBean<Posts>(), context);
  });

  void answer(List<Map<String, Object?>> rows) =>
      transport.when(HttpMethod.get, '/rest/v1/posts').respond(200, json: rows);

  Map<String, List<String>> asked() =>
      transport.lastRequest.url.queryParametersAll;

  group('a derived find', () {
    test('the first window: the order with the id last, one row more, no '
        'condition of keys', () async {
      answer([for (var i = 4; i >= 1; i--) _row(i, minute: i)]);
      await withPosts((posts, _) async {
        final window = await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
          'ann',
          ScrollPosition.keyset(),
        );
        expect([for (final post in window) post.id], [4, 3, 2]);
        expect(window.hasNext, isTrue);
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc,id.asc'],
          'limit': ['4'],
        });
        expect(
          window.positionAt(2),
          ScrollPosition.forward({
            'createdAt': _start.add(const Duration(minutes: 2)),
            'id': 2,
          }),
        );
      });
    });

    test('the next window: the rows after the keys, as alternatives of '
        'an or, the values quoted', () async {
      answer([_row(1, minute: 1)]);
      await withPosts((posts, _) async {
        final window = await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
          'ann',
          ScrollPosition.forward({
            'createdAt': _start.add(const Duration(minutes: 2)),
            'id': 2,
          }),
        );
        expect(window.hasNext, isFalse);
        expect(asked(), {
          'author': ['eq.ann'],
          'or': _one(
            '(created_at.lt."2026-03-01T09:02:00.000Z",'
            'and(created_at.eq."2026-03-01T09:02:00.000Z",id.gt.2))',
          ),
          'order': ['created_at.desc,id.asc'],
          'limit': ['4'],
        });
      });
    });

    test('mixed directions and ties: each key after the equal ones', () async {
      answer([]);
      await withPosts((posts, _) async {
        await posts.findFirst3ByAuthorOrderByScoreAscCreatedAtDesc(
          'ann',
          ScrollPosition.forward({'score': 1, 'createdAt': _start, 'id': 7}),
        );
        expect(
          asked()['or'],
          _one(
            '(score.gt.1,'
            'and(score.eq.1,created_at.lt."2026-03-01T09:00:00.000Z"),'
            'and(score.eq.1,created_at.eq."2026-03-01T09:00:00.000Z",'
            'id.gt.7))',
          ),
        );
        expect(asked()['order'], ['score.asc,created_at.desc,id.asc']);
      });
    });

    test('backward: the order reversed, the rows given back in the order '
        'of the query', () async {
      answer([_row(5, minute: 5), _row(6, minute: 6)]);
      await withPosts((posts, _) async {
        final window = await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
          'ann',
          ScrollPosition.backward({
            'createdAt': _start.add(const Duration(minutes: 4)),
            'id': 4,
          }),
        );
        expect([for (final post in window) post.id], [6, 5]);
        expect(asked()['order'], ['created_at.asc,id.desc']);
        expect(
          asked()['or'],
          _one(
            '(created_at.gt."2026-03-01T09:04:00.000Z",'
            'and(created_at.eq."2026-03-01T09:04:00.000Z",id.lt.4))',
          ),
        );
      });
    });

    test('offset: from the item after the position, no condition of '
        'keys', () async {
      answer([_row(3), _row(2)]);
      await withPosts((posts, _) async {
        final window = await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
          'ann',
          ScrollPosition.offset(5),
        );
        expect(window.positionAt(1), ScrollPosition.offset(7));
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc,id.asc'],
          'offset': ['6'],
          'limit': ['4'],
        });
      });
    });

    test('a projection selects the keys with what it reads', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/posts')
          .respond(
            200,
            json: [
              {
                'title': 'post 1',
                'createdAt': '2026-03-01T09:00:00Z',
                'id': 1,
              },
            ],
          );
      await withPosts((posts, _) async {
        final window = await posts.findFirst2ByAuthorOrderByCreatedAt(
          'ann',
          ScrollPosition.keyset(),
        );
        expect(window.single.title, 'post 1');
        expect(
          window.positionAt(0),
          ScrollPosition.forward({'createdAt': _start, 'id': 1}),
        );
        expect(asked()['select'], ['title,createdAt:created_at,id']);
      });
    });

    for (final probe in injectionProbes) {
      test('${jsonEncode(probe)} as a key is a quoted value of its '
          'condition', () async {
        answer([]);
        await withPosts((posts, _) async {
          await posts.findFirst2ByAuthorOrderByTitle(
            'ann',
            ScrollPosition.forward({'title': probe, 'id': 3}),
          );
          final quoted =
              '"${probe.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
          expect(asked()['or'], [
            '(title.gt.$quoted,and(title.eq.$quoted,id.gt.3))',
          ]);
          expect(asked().keys, {'author', 'or', 'order', 'limit'});
        });
      });
    }

    test('one key alone is one filter of its column', () async {
      await withPosts((_, context) async {
        final entity = context
            .getBean<RelationalMappingContext>()
            .getRequiredPersistentEntity<Post>();
        expect(
          const PostgrestCriteria().after(
            entity,
            KeysetCondition([const SortOrder.desc('id')], [5]),
          ),
          isA<MapEntry<String, String>>()
              .having((e) => e.key, 'key', 'id')
              .having((e) => e.value, 'value', 'lt.5'),
        );
        expect(
          () => const PostgrestCriteria().after(
            entity,
            KeysetCondition(
              [const SortOrder('title', ignoreCase: true)],
              ['a'],
            ),
          ),
          throwsA(isA<InvalidDataAccessApiUsageException>()),
        );
      });
    });
  });

  group('a @PostgrestQuery', () {
    test("the text's order and limit (a parameter) are the scroll's; the "
        'id is added, one row more is read', () async {
      answer([_row(3, minute: 3), _row(2, minute: 2), _row(1, minute: 1)]);
      await withPosts((posts, _) async {
        final window = await posts.feed('ann', 2, ScrollPosition.keyset());
        expect([for (final post in window) post.id], [3, 2]);
        expect(window.hasNext, isTrue);
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc,id.asc'],
          'limit': ['3'],
        });
        answer([_row(1, minute: 1)]);
        final next = await posts.feed('ann', 2, window.positionAt(1));
        expect(next.hasNext, isFalse);
        expect(
          asked()['or'],
          _one(
            '(created_at.lt."2026-03-01T09:02:00.000Z",'
            'and(created_at.eq."2026-03-01T09:02:00.000Z",id.gt.2))',
          ),
        );
        answer([]);
        await posts.feed('ann', 2, ScrollPosition.offset(1));
        expect(asked()['offset'], ['2']);
      });
    });

    test("a select of columns gets the keys' columns; the text's own or "
        'stays beside the one of the keys', () async {
      transport
          .when(HttpMethod.get, '/rest/v1/posts')
          .respond(
            200,
            json: [
              {
                'title': 'x1',
                'score': 1,
                'created_at': '2026-03-01T09:00:00Z',
                'id': 1,
              },
            ],
          );
      await withPosts((posts, _) async {
        final window = await posts.headlines(
          'ann',
          ScrollPosition.forward({'score': 0, 'createdAt': _start, 'id': 9}),
        );
        expect(window.single.title, 'x1');
        expect(
          window.positionAt(0),
          ScrollPosition.forward({'score': 1, 'createdAt': _start, 'id': 1}),
        );
        expect(asked()['select'], ['title,score,created_at,id']);
        const keys =
            '(score.gt.0,'
            'and(score.eq.0,created_at.lt."2026-03-01T09:00:00.000Z"),'
            'and(score.eq.0,created_at.eq."2026-03-01T09:00:00.000Z",'
            'id.gt.9))';
        expect(asked()['or'], ['(score.gt.0,title.like.*x*)', keys]);
        expect(asked()['limit'], ['4']);
      });
    });
  });

  group('a Window by a Pageable and a Limit', () {
    test('a derived Window by a Pageable: the offset of the page, its size '
        'and one row more, its order', () async {
      answer([_row(3, minute: 3), _row(2, minute: 2), _row(1, minute: 1)]);
      await withPosts((posts, _) async {
        final window = await posts.findByAuthor(
          'ann',
          PageRequest.of(
            1,
            2,
            const Sort([SortOrder.desc('createdAt'), SortOrder.asc('id')]),
          ),
        );
        expect([for (final post in window) post.id], [3, 2]);
        expect(window.hasNext, isTrue);
        expect(window.positionAt(0), ScrollPosition.offset(2));
        expect(window.positionAt(1), ScrollPosition.offset(3));
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc,id.asc'],
          'offset': ['2'],
          'limit': ['3'],
        });
      });
    });

    test('a derived Limit: limit=, none when unlimited', () async {
      answer([_row(2, minute: 2), _row(1, minute: 1)]);
      await withPosts((posts, _) async {
        final found = await posts.findByAuthorOrderByCreatedAtDesc(
          'ann',
          const Limit.of(2),
        );
        expect([for (final post in found) post.id], [2, 1]);
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc'],
          'limit': ['2'],
        });
        await posts.findByAuthorOrderByCreatedAtDesc(
          'ann',
          const Limit.unlimited(),
        );
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc'],
        });
      });
    });

    test('a derived Window of the size of a Limit', () async {
      answer([_row(1), _row(2), _row(3)]);
      await withPosts((posts, _) async {
        final window = await posts.findByAuthorOrderById(
          'ann',
          ScrollPosition.keyset(),
          const Limit.of(2),
        );
        expect([for (final post in window) post.id], [1, 2]);
        expect(window.hasNext, isTrue);
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['id.asc'],
          'limit': ['3'],
        });
      });
    });

    test("a @PostgrestQuery's Limit is its limit=, the text's order "
        'kept', () async {
      answer([_row(1)]);
      await withPosts((posts, _) async {
        await posts.latest('ann', const Limit.of(5));
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc'],
          'limit': ['5'],
        });
        await posts.latest('ann', const Limit.unlimited());
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc'],
        });
      });
    });

    test('a @PostgrestQuery Window by a Pageable: the order, offset and '
        'size of the page', () async {
      answer([_row(4, minute: 4), _row(3, minute: 3)]);
      await withPosts((posts, _) async {
        final window = await posts.paged(
          'ann',
          PageRequest.of(2, 2, const Sort([SortOrder.desc('createdAt')])),
        );
        expect([for (final post in window) post.id], [4, 3]);
        expect(window.hasNext, isFalse);
        expect(window.positionAt(1), ScrollPosition.offset(5));
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc,id.asc'],
          'offset': ['4'],
          'limit': ['3'],
        });
        await expectLater(
          posts.paged('ann', const Pageable.unpaged()),
          throwsA(isA<InvalidDataAccessApiUsageException>()),
        );
      });
    });

    test("a @PostgrestQuery Window of the size of its Limit, in the text's "
        'order with the id last', () async {
      answer([_row(3, minute: 3), _row(2, minute: 2)]);
      await withPosts((posts, _) async {
        final window = await posts.sized(
          'ann',
          ScrollPosition.keyset(),
          const Limit.of(2),
        );
        expect(window.hasNext, isFalse);
        expect(asked(), {
          'author': ['eq.ann'],
          'order': ['created_at.desc,id.asc'],
          'limit': ['3'],
        });
      });
    });
  });
}
