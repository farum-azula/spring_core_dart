// The windows of a feed, the same calls on every store: the memory store,
// SQLite and PostgreSQL run these scenarios on the posts of `PostQueries`.
import 'dart:convert';

import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Runs a body on the posts repository of one store.
typedef PostsRun = Future<void> Function(Future<void> Function(PostQueries));

final _start = DateTime.utc(2026, 3, 1, 9);

/// The posts of the scenarios: two authors, an instant shared by two
/// posts, scores that repeat, summaries that may be null.
List<Post> seedPosts() => [
  for (var i = 0; i < 11; i++)
    Post(
      author: i.isEven ? 'ann' : 'bob',
      title: 'post $i',
      // Posts 4 and 5 were written in the same second.
      createdAt: _start.add(Duration(minutes: i == 5 ? 4 : i)),
      score: i % 3,
      summary: i % 4 == 0 ? null : 'summary $i',
    ),
];

/// [posts] ordered by [compare], then by id ascending (the key Spring Data
/// appends to an order that lacks it).
List<String> orderedTitles(
  List<Post> posts,
  int Function(Post a, Post b) compare,
) {
  final sorted = [...posts]
    ..sort((a, b) {
      final first = compare(a, b);
      return first != 0 ? first : a.id!.compareTo(b.id!);
    });
  return [for (final post in sorted) post.title];
}

int _newestFirst(Post a, Post b) => b.createdAt.compareTo(a.createdAt);

Future<List<String>> _scrolled(
  Future<Window<Post>> Function(ScrollPosition position) windows, [
  ScrollPosition? start,
]) async => [
  await for (final post in WindowIterator.of<Post>(
    windows,
  ).startingAt(start ?? ScrollPosition.keyset()))
    post.title,
];

/// The scenarios, on the store [run] gives.
void scrollScenarios(PostsRun run) {
  test('keyset scrolled to the end is the table in its order, the id '
      'breaking the tie of an instant', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final first = await posts.findFirst3ByOrderByCreatedAtDesc(
        ScrollPosition.keyset(),
      );
      expect(first.size, 3);
      expect(first.hasNext, isTrue);
      expect(
        await _scrolled(posts.findFirst3ByOrderByCreatedAtDesc),
        orderedTitles(saved, _newestFirst),
      );
    });
  });

  test('posts written at the head between windows bring no duplicate and '
      'no gap', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final seen = <String>[];
      ScrollPosition position = ScrollPosition.keyset();
      var written = 0;
      while (true) {
        final window = await posts.findFirst3ByOrderByCreatedAtDesc(position);
        seen.addAll([for (final post in window) post.title]);
        await posts.save(
          Post(
            author: 'cy',
            title: 'new ${written++}',
            createdAt: _start.add(Duration(days: 1, minutes: written)),
          ),
        );
        if (!window.hasNext) {
          break;
        }
        position = window.positionAt(window.size - 1);
      }
      expect(seen, orderedTitles(saved, _newestFirst));
    });
  });

  test('mixed directions: score ascending, newest first in a score', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      expect(
        await _scrolled(posts.findFirst3ByOrderByScoreAscCreatedAtDesc),
        orderedTitles(saved, (a, b) {
          final score = a.score.compareTo(b.score);
          return score != 0 ? score : b.createdAt.compareTo(a.createdAt);
        }),
      );
    });
  });

  test('ties of the only key are broken by the id', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      expect(
        await _scrolled(posts.findFirst2ByOrderByScore),
        orderedTitles(saved, (a, b) => a.score.compareTo(b.score)),
      );
    });
  });

  test('a filter, and the window of every row the filter leaves', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final ann = [
        for (final post in saved)
          if (post.author == 'ann') post,
      ];
      expect(
        await _scrolled(
          (position) =>
              posts.findFirst3ByAuthorOrderByCreatedAtDesc('ann', position),
        ),
        orderedTitles(ann, _newestFirst),
      );
      final all = await posts.findByAuthorOrderById(
        'bob',
        ScrollPosition.keyset(),
      );
      expect(all.hasNext, isFalse);
      expect([for (final post in all) post.author], everyElement('bob'));
      expect(all.size, saved.length - ann.length);
    });
  });

  test('backward from a window gives the one before it, in the order of '
      'the query', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final ordered = orderedTitles(saved, _newestFirst);
      final first = await posts.findFirst3ByOrderByCreatedAtDesc(
        ScrollPosition.keyset(),
      );
      final second = await posts.findFirst3ByOrderByCreatedAtDesc(
        first.positionAt(2),
      );
      expect([for (final p in second) p.title], ordered.sublist(3, 6));
      final back = await posts.findFirst3ByOrderByCreatedAtDesc(
        (second.positionAt(0) as KeysetScrollPosition).backward(),
      );
      expect([for (final p in back) p.title], ordered.sublist(0, 3));
      expect(back.hasNext, isFalse);
      final last = await posts.findFirst3ByOrderByCreatedAtDesc(
        ScrollPosition.backward(const {}),
      );
      expect(
        [for (final p in last) p.title],
        ordered.sublist(ordered.length - 3),
      );
      expect(
        await _scrolled(
          posts.findFirst3ByOrderByCreatedAtDesc,
          ScrollPosition.backward(const {}),
        ),
        ordered.reversed.toList(),
      );
    });
  });

  test('offset scrolling: the same rows, positions by index', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final ordered = orderedTitles(saved, _newestFirst);
      final first = await posts.findFirst3ByOrderByCreatedAtDesc(
        ScrollPosition.offset(),
      );
      expect(first.positionAt(2), ScrollPosition.offset(2));
      expect(
        await _scrolled(
          posts.findFirst3ByOrderByCreatedAtDesc,
          ScrollPosition.offset(),
        ),
        ordered,
      );
      final fromFive = await posts.findFirst3ByOrderByCreatedAtDesc(
        ScrollPosition.offset(4),
      );
      expect([for (final p in fromFive) p.title], ordered.sublist(5, 8));
    });
  });

  test('an OffsetScrollPosition orders by a property that may be null', () {
    return run((posts) async {
      await posts.saveAll(seedPosts());
      final titles = <String>[];
      var position = ScrollPosition.offset();
      while (true) {
        final window = await posts.findFirst2ByOrderBySummary(position);
        titles.addAll([for (final p in window) p.title]);
        if (!window.hasNext) {
          break;
        }
        position = window.positionAt(window.size - 1) as OffsetScrollPosition;
      }
      expect(titles, hasLength(11));
      expect(titles.toSet(), hasLength(11));
    });
  });

  test('a projection: the keys are read with it, though it has none', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final ann = [
        for (final post in saved)
          if (post.author == 'ann') post,
      ];
      final titles = <String>[];
      ScrollPosition position = ScrollPosition.keyset();
      while (true) {
        final window = await posts.findFirst2ByAuthorOrderByCreatedAt(
          'ann',
          position,
        );
        titles.addAll([for (final card in window) card.title]);
        if (!window.hasNext) {
          break;
        }
        final next = window.positionAt(window.size - 1);
        expect((next as KeysetScrollPosition).keys.keys, [
          'createdAt',
          'id',
        ]);
        position = next;
      }
      expect(
        titles,
        orderedTitles(ann, (a, b) => a.createdAt.compareTo(b.createdAt)),
      );
    });
  });

  test('a Sort parameter gives the order; a key that may be null is '
      'refused for keyset, fine by offset', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final scored = [
        for (final post in saved)
          if (post.score >= 1) post,
      ];
      expect(
        await _scrolled(
          (position) => posts.findFirst2ByScoreGreaterThanEqual(
            1,
            const Sort([SortOrder.desc('createdAt')]),
            position,
          ),
        ),
        orderedTitles(scored, _newestFirst),
      );
      await expectLater(
        posts.findFirst2ByScoreGreaterThanEqual(
          1,
          Sort.by(['summary']),
          ScrollPosition.keyset(),
        ),
        throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (e) => e.message,
            'message',
            contains(
              'keyset scrolling needs sort keys that are never null, and '
              'Post.summary is String?',
            ),
          ),
        ),
      );
      final byOffset = await posts.findFirst2ByScoreGreaterThanEqual(
        1,
        Sort.by(['summary']),
        ScrollPosition.offset(),
      );
      expect(byOffset.size, 2);
    });
  });

  test('a position kept as JSON continues where it was', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final ordered = orderedTitles(saved, _newestFirst);
      final first = await posts.findFirst3ByOrderByCreatedAtDesc(
        ScrollPosition.keyset(),
      );
      final kept = jsonEncode(first.positionAt(2).toJson());
      final read = ScrollPosition.fromJson(
        jsonDecode(kept) as Map<String, Object?>,
      );
      final second = await posts.findFirst3ByOrderByCreatedAtDesc(read);
      expect([for (final p in second) p.title], ordered.sublist(3, 6));
      final offset = ScrollPosition.fromJson(
        jsonDecode(jsonEncode(ScrollPosition.offset(2).toJson()))
            as Map<String, Object?>,
      );
      final third = await posts.findFirst3ByOrderByCreatedAtDesc(offset);
      expect([for (final p in third) p.title], ordered.sublist(3, 6));
    });
  });

  test('a position whose keys are not those of the order is refused, a key '
      'of another type too: never a value of the query', () {
    return run((posts) async {
      await posts.saveAll(seedPosts());
      final refused = throwsA(isA<InvalidDataAccessApiUsageException>());
      await expectLater(
        posts.findFirst3ByOrderByCreatedAtDesc(
          ScrollPosition.forward(const {'id': 3}),
        ),
        refused,
      );
      await expectLater(
        posts.findFirst3ByOrderByCreatedAtDesc(
          ScrollPosition.forward(const {'createdAt': null, 'id': 3}),
        ),
        refused,
      );
      await expectLater(
        posts.findFirst3ByOrderByCreatedAtDesc(
          ScrollPosition.forward(const {
            'createdAt': "x') or 1=1 --",
            'id': 3,
          }),
        ),
        refused,
      );
    });
  });

  test('text keys are values: quotes, commas, parentheses and operators', () {
    return run((posts) async {
      final saved = await posts.saveAll([
        for (final (i, author) in [
          "o'brien",
          'a,b',
          '(x)',
          'or=(id.gt.0)',
          '"q"',
          r'back\slash',
          "x') or 1=1 --",
          'm.eq.n',
        ].indexed)
          Post(
            author: author,
            title: 'odd $i',
            createdAt: _start.add(Duration(minutes: i)),
          ),
      ]);
      final byAuthor = await _scrolled(posts.findFirst2ByOrderByAuthor);
      expect(byAuthor, hasLength(saved.length));
      expect(byAuthor.toSet(), hasLength(saved.length));
      // The database's collation orders the text: the keyset comparisons
      // follow it, as the order by index does.
      expect(
        await _scrolled(
          posts.findFirst2ByOrderByAuthor,
          ScrollPosition.offset(),
        ),
        byAuthor,
      );
    });
  });

  // ------------------------------------------- a Window by a Pageable

  test('a Window by a Pageable: at the offset of the page, of its size, in '
      'its order, as Spring Data reads it; the pages walked to the end are '
      'the table in its order', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final ann = [
        for (final post in saved)
          if (post.author == 'ann') post,
      ];
      final ordered = orderedTitles(ann, _newestFirst);
      const sort = Sort([SortOrder.desc('createdAt'), SortOrder.asc('id')]);
      final page = PageRequest.of(1, 2, sort);
      final window = await posts.findByAuthor('ann', page);
      expect([for (final post in window) post.title], ordered.sublist(2, 4));
      expect(window.hasNext, isTrue);
      expect(window.positionAt(0), ScrollPosition.offset(2));
      expect(window.positionAt(1), ScrollPosition.offset(3));
      // The last position is where the next page starts.
      expect(window.positionAt(1), page.next().toScrollPosition());
      final titles = <String>[];
      Pageable next = PageRequest.of(0, 2, sort);
      while (true) {
        final each = await posts.findByAuthor('ann', next);
        titles.addAll([for (final post in each) post.title]);
        if (!each.hasNext) {
          break;
        }
        next = next.next();
      }
      expect(titles, ordered);
      final past = await posts.findByAuthor('ann', PageRequest.of(5, 2, sort));
      expect(past.isEmpty, isTrue);
      expect(past.hasNext, isFalse);
    });
  });

  test('a Window by a Pageable as a projection', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final low = [
        for (final post in saved)
          if (post.score < 2) post,
      ];
      final ordered = orderedTitles(low, _newestFirst);
      const sort = Sort([SortOrder.desc('createdAt'), SortOrder.asc('id')]);
      final window = await posts.findByScoreLessThan(
        2,
        PageRequest.of(1, 3, sort),
      );
      expect([for (final card in window) card.title], ordered.sublist(3, 6));
      expect(window.positionAt(2), ScrollPosition.offset(5));
      expect(window.hasNext, isTrue);
    });
  });

  test('First/Top beside a Pageable: the windows of the pages reach no '
      'further than the name allows', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final ordered = orderedTitles(saved, _newestFirst);
      final sizes = <int>[];
      final titles = <String>[];
      Pageable page = PageRequest.of(0, 2);
      while (true) {
        final window = await posts.findTop5ByOrderByCreatedAtDesc(page);
        sizes.add(window.size);
        titles.addAll([for (final post in window) post.title]);
        if (!window.hasNext) {
          break;
        }
        page = page.next();
      }
      expect(sizes, [2, 2, 1]);
      expect(titles, ordered.take(5));
      final past = await posts.findTop5ByOrderByCreatedAtDesc(
        PageRequest.of(3, 2),
      );
      expect(past.isEmpty, isTrue);
      expect(past.hasNext, isFalse);
    });
  });

  test('a ScrollPosition beside a Pageable: the position says where, the '
      'page how many and in what order', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final byId = [for (final post in saved) post.title];
      final keyset = <String>[];
      ScrollPosition position = ScrollPosition.keyset();
      while (true) {
        final window = await posts.findByTitleStartingWithOrderById(
          'post',
          position,
          PageRequest.of(7, 4),
        );
        expect(window.size, lessThanOrEqualTo(4));
        keyset.addAll([for (final post in window) post.title]);
        if (!window.hasNext) {
          break;
        }
        position = window.positionAt(window.size - 1);
      }
      expect(keyset, byId);
      final fromThree = await posts.findByTitleStartingWithOrderById(
        'post',
        ScrollPosition.offset(2),
        PageRequest.of(0, 3),
      );
      expect([for (final post in fromThree) post.title], byId.sublist(3, 6));
      final rest = await posts.findByTitleStartingWithOrderById(
        'post',
        ScrollPosition.offset(7),
        const Pageable.unpaged(),
      );
      expect([for (final post in rest) post.title], byId.sublist(8));
      expect(rest.hasNext, isFalse);
    });
  });

  test('an unpaged Pageable has no offset to read a Window at', () {
    return run((posts) async {
      await posts.saveAll(seedPosts());
      await expectLater(
        posts.findByAuthor('ann', const Pageable.unpaged()),
        throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (error) => error.message,
            'message',
            contains('an unpaged Pageable has no offset to read a Window at'),
          ),
        ),
      );
    });
  });

  // --------------------------------------------------------------- Limit

  test('a Limit: the first rows of a list, in the order of the name or of '
      'a Sort; unlimited, or null, reads them all', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final ann = [
        for (final post in saved)
          if (post.author == 'ann') post,
      ];
      final newest = orderedTitles(ann, _newestFirst);
      List<String> titles(List<Post> found) => [
        for (final post in found) post.title,
      ];
      expect(
        titles(
          await posts.findByAuthorOrderByCreatedAtDesc(
            'ann',
            const Limit.of(2),
          ),
        ),
        newest.take(2),
      );
      expect(
        titles(
          await posts.findByAuthorOrderByCreatedAtDesc(
            'ann',
            const Limit.unlimited(),
          ),
        ),
        newest,
      );
      expect(
        titles(await posts.findByAuthorOrderByCreatedAtDesc('ann', null)),
        newest,
      );
      expect(
        await posts.findByAuthorOrderByCreatedAtDesc('ann', const Limit.of(0)),
        isEmpty,
      );
      final scored = [
        for (final post in saved)
          if (post.score >= 1) post,
      ];
      expect(
        titles(
          await posts.findByScoreGreaterThanEqual(
            1,
            const Sort([SortOrder.desc('createdAt'), SortOrder.asc('id')]),
            const Limit.of(3),
          ),
        ),
        orderedTitles(scored, _newestFirst).take(3),
      );
    });
  });

  test('a negative Limit is refused', () {
    return run((posts) async {
      await expectLater(
        posts.findByAuthorOrderByCreatedAtDesc('ann', const Limit.of(-1)),
        throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (error) => error.message,
            'message',
            contains('a Limit of -1 results: a limit is zero or more'),
          ),
        ),
      );
    });
  });

  test('a Limit is the size of a Window: scrolled to the end, the table in '
      'its order; unlimited is one window of every row', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final ordered = orderedTitles(saved, _newestFirst);
      final sizes = <int>[];
      final titles = <String>[];
      ScrollPosition position = ScrollPosition.keyset();
      while (true) {
        final window = await posts.findByOrderByCreatedAtDesc(
          position,
          const Limit.of(4),
        );
        sizes.add(window.size);
        titles.addAll([for (final post in window) post.title]);
        if (!window.hasNext) {
          break;
        }
        position = window.positionAt(window.size - 1);
      }
      expect(sizes, [4, 4, 3]);
      expect(titles, ordered);
      final byOffset = await posts.findByOrderByCreatedAtDesc(
        ScrollPosition.offset(3),
        const Limit.of(2),
      );
      expect([for (final post in byOffset) post.title], ordered.sublist(4, 6));
      final all = await posts.findByOrderByCreatedAtDesc(
        ScrollPosition.keyset(),
        const Limit.unlimited(),
      );
      expect([for (final post in all) post.title], ordered);
      expect(all.hasNext, isFalse);
      final none = await posts.findByOrderByCreatedAtDesc(
        ScrollPosition.keyset(),
        const Limit.of(0),
      );
      expect(none.isEmpty, isTrue);
      expect(none.hasNext, isFalse);
    });
  });

  test('a Limit on a Slice (its first slice), a single result and a '
      'stream', () {
    return run((posts) async {
      final saved = await posts.saveAll(seedPosts());
      final slice = await posts.findByScoreOrderByTitle(0, const Limit.of(2));
      expect(
        [for (final post in slice.content) post.title],
        [
          'post 0',
          'post 3',
        ],
      );
      expect(slice.hasNext, isTrue);
      expect((slice.number, slice.size), (0, 2));
      final whole = await posts.findByScoreOrderByTitle(
        0,
        const Limit.unlimited(),
      );
      expect(whole.content, hasLength(4));
      expect(whole.hasNext, isFalse);
      final ann = [
        for (final post in saved)
          if (post.author == 'ann') post,
      ];
      final newest = await posts.findOneByAuthorOrderByCreatedAtDesc(
        'ann',
        const Limit.of(1),
      );
      expect(newest?.title, orderedTitles(ann, _newestFirst).first);
      final bob = [
        for (final post in saved)
          if (post.author == 'bob') post,
      ];
      expect(
        await posts
            .findByAuthorOrderByCreatedAt('bob', const Limit.of(2))
            .map((card) => card.title)
            .toList(),
        orderedTitles(
          bob,
          (a, b) => a.createdAt.compareTo(b.createdAt),
        ).take(2),
      );
    });
  });
}
