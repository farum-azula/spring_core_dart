@Tags(['supabase', 'supabase-stack'])
library;

// Level 4, windows of a feed through the gateway as a signed-in user with
// row-level security: a feed scrolled to its end is the table in its
// order, posts written at the head between windows bring no duplicate and
// no gap, mixed directions and ties of a key, backward, by offset, the
// keys of a projection and of a @PostgrestQuery that selects its columns,
// a Window by a Pageable and a Limit, and keys that hold the syntax of the
// REST API are only data.
import 'package:spring_boot_starter_supabase/spring_boot_starter_supabase.dart';
import 'package:test/test.dart';

import 'postgrest_injection_test.dart' show injectionProbes;
import 'stack_support.dart';

final _start = DateTime.utc(2026, 3, 1, 9);

void main() {
  group('windows of a feed', skip: Stack.skip, () {
    late StackApp ada;
    late StackApp bob;

    setUpAll(() async {
      Stack.require();
      ada = await StackApp.start();
      bob = await StackApp.start();
      await ada.signInAsNewUser();
      await bob.signInAsNewUser();
    });

    tearDownAll(() async {
      for (final app in [ada, bob]) {
        await app.credentials.asServiceRole(
          () => app.rest(
            HttpMethod.delete,
            '/posts',
            query: {'user_id': 'eq.${app.userId}'},
          ),
        );
        await app.close();
      }
    });

    Posts postsOf(StackApp app) => app.bean<Posts>();

    // [count] posts of a new author, a minute apart (two in the same
    // minute), scores that repeat; saved as [app]'s user.
    Future<(String, List<Post>)> seed(StackApp app, int count) async {
      final author = Stack.unique('author');
      final saved = await app.run(
        () => postsOf(app).saveAll([
          for (var i = 0; i < count; i++)
            Post(
              author: author,
              title: 'post $i',
              createdAt: _start.add(Duration(minutes: i == 5 ? 4 : i)),
              score: i % 3,
            ),
        ]),
      );
      return (author, saved);
    }

    List<int> idsOrdered(List<Post> posts, int Function(Post, Post) compare) {
      final sorted = [...posts]
        ..sort((a, b) {
          final first = compare(a, b);
          return first != 0 ? first : a.id!.compareTo(b.id!);
        });
      return [for (final post in sorted) post.id!];
    }

    int newestFirst(Post a, Post b) => b.createdAt.compareTo(a.createdAt);

    Future<List<int>> scrolled<T>(
      StackApp app,
      Future<Window<T>> Function(ScrollPosition) windows,
      int Function(T) idOf, [
      ScrollPosition? start,
    ]) => app.run(
      () async => [
        await for (final item in WindowIterator.of<T>(
          windows,
        ).startingAt(start ?? ScrollPosition.keyset()))
          idOf(item),
      ],
    );

    test('scrolled to the end, the feed is the table in its order; an '
        "instant's tie is broken by the id", () async {
      final (author, saved) = await seed(ada, 11);
      expect(
        await scrolled(
          ada,
          (p) => postsOf(ada).findFirst3ByAuthorOrderByCreatedAtDesc(author, p),
          (Post post) => post.id!,
        ),
        idsOrdered(saved, newestFirst),
      );
    });

    test('posts written at the head between windows bring no duplicate '
        'and no gap', () async {
      final (author, saved) = await seed(ada, 10);
      final seen = <int>[];
      await ada.run(() async {
        ScrollPosition position = ScrollPosition.keyset();
        var written = 0;
        while (true) {
          final window = await postsOf(
            ada,
          ).findFirst3ByAuthorOrderByCreatedAtDesc(author, position);
          seen.addAll([for (final post in window) post.id!]);
          await postsOf(ada).save(
            Post(
              author: author,
              title: 'new ${written++}',
              createdAt: _start.add(Duration(days: 1, minutes: written)),
            ),
          );
          if (!window.hasNext) {
            break;
          }
          position = window.positionAt(window.size - 1);
        }
      });
      expect(seen, idsOrdered(saved, newestFirst));
    });

    test('mixed directions, and ties of the only key', () async {
      final (author, saved) = await seed(ada, 11);
      expect(
        await scrolled(
          ada,
          (p) => postsOf(
            ada,
          ).findFirst3ByAuthorOrderByScoreAscCreatedAtDesc(author, p),
          (Post post) => post.id!,
        ),
        idsOrdered(saved, (a, b) {
          final score = a.score.compareTo(b.score);
          return score != 0 ? score : b.createdAt.compareTo(a.createdAt);
        }),
      );
      expect(
        await scrolled(
          ada,
          (p) => postsOf(ada).findFirst2ByAuthorOrderByScore(author, p),
          (Post post) => post.id!,
        ),
        idsOrdered(saved, (a, b) => a.score.compareTo(b.score)),
      );
    });

    test('backward: the window before, in the order of the query; from the '
        'end, the whole feed reversed', () async {
      final (author, saved) = await seed(ada, 9);
      final ordered = idsOrdered(saved, newestFirst);
      await ada.run(() async {
        final posts = postsOf(ada);
        final first = await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
          author,
          ScrollPosition.keyset(),
        );
        final second = await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
          author,
          first.positionAt(2),
        );
        expect([for (final p in second) p.id], ordered.sublist(3, 6));
        final back = await posts.findFirst3ByAuthorOrderByCreatedAtDesc(
          author,
          (second.positionAt(0) as KeysetScrollPosition).backward(),
        );
        expect([for (final p in back) p.id], ordered.sublist(0, 3));
      });
      expect(
        await scrolled(
          ada,
          (p) => postsOf(ada).findFirst3ByAuthorOrderByCreatedAtDesc(author, p),
          (Post post) => post.id!,
          ScrollPosition.backward(const {}),
        ),
        ordered.reversed.toList(),
      );
    });

    test('by offset: the same feed', () async {
      final (author, saved) = await seed(ada, 7);
      expect(
        await scrolled(
          ada,
          (p) => postsOf(ada).findFirst3ByAuthorOrderByCreatedAtDesc(author, p),
          (Post post) => post.id!,
          ScrollPosition.offset(),
        ),
        idsOrdered(saved, newestFirst),
      );
    });

    test('a projection and a @PostgrestQuery that selects its columns: the '
        'keys are read with them', () async {
      final (author, saved) = await seed(ada, 9);
      final titles = <String>[];
      await ada.run(() async {
        ScrollPosition position = ScrollPosition.keyset();
        while (true) {
          final window = await postsOf(
            ada,
          ).findFirst2ByAuthorOrderByCreatedAt(author, position);
          titles.addAll([for (final card in window) card.title]);
          if (!window.hasNext) {
            break;
          }
          position = window.positionAt(window.size - 1);
        }
      });
      final byId = {for (final post in saved) post.id!: post};
      expect(titles, [
        for (final id in idsOrdered(
          saved,
          (a, b) => a.createdAt.compareTo(b.createdAt),
        ))
          byId[id]!.title,
      ]);

      // The text's own `or` and the one of the keys: both hold.
      final headlines = <String>[];
      await ada.run(() async {
        ScrollPosition position = ScrollPosition.keyset();
        while (true) {
          final window = await postsOf(ada).headlines(author, position);
          headlines.addAll([for (final card in window) card.title]);
          if (!window.hasNext) {
            break;
          }
          position = window.positionAt(window.size - 1);
        }
      });
      final expected = [
        for (final id in idsOrdered(saved, (a, b) {
          final score = a.score.compareTo(b.score);
          return score != 0 ? score : b.createdAt.compareTo(a.createdAt);
        }))
          if (byId[id]!.score > 0) byId[id]!.title,
      ];
      expect(headlines, expected);
    });

    test('a @PostgrestQuery with the size as a parameter', () async {
      final (author, saved) = await seed(ada, 8);
      expect(
        await scrolled(
          ada,
          (p) => postsOf(ada).feed(author, 3, p),
          (Post post) => post.id!,
        ),
        idsOrdered(saved, newestFirst),
      );
    });

    test('a Window by a Pageable, page after page to the end, is the table '
        'in its order', () async {
      final (author, saved) = await seed(ada, 8);
      final seen = <int>[];
      await ada.run(() async {
        Pageable page = PageRequest.of(
          0,
          3,
          const Sort([SortOrder.desc('createdAt'), SortOrder.asc('id')]),
        );
        while (true) {
          final window = await postsOf(ada).findByAuthor(author, page);
          seen.addAll([for (final post in window) post.id!]);
          if (!window.hasNext) {
            break;
          }
          page = page.next();
        }
      });
      expect(seen, idsOrdered(saved, newestFirst));
      final paged = await ada.run(
        () => postsOf(ada).paged(
          author,
          PageRequest.of(1, 3, const Sort([SortOrder.desc('createdAt')])),
        ),
      );
      expect([for (final post in paged) post.id], hasLength(3));
    });

    test('a Limit: the newest rows of a list, the size of a window', () async {
      final (author, saved) = await seed(ada, 6);
      final ordered = idsOrdered(saved, newestFirst);
      final latest = await ada.run(
        () => postsOf(
          ada,
        ).findByAuthorOrderByCreatedAtDesc(author, const Limit.of(2)),
      );
      // The two newest share their minute, and a list is not a window: no id
      // is added to its order, so the two come in the database's order.
      expect(
        [for (final post in latest) post.id],
        unorderedEquals(ordered.sublist(0, 2)),
      );
      final all = await ada.run(
        () => postsOf(
          ada,
        ).findByAuthorOrderByCreatedAtDesc(author, const Limit.unlimited()),
      );
      expect(all, hasLength(6));
      expect(
        await scrolled(
          ada,
          (p) =>
              postsOf(ada).findByAuthorOrderById(author, p, const Limit.of(4)),
          (Post post) => post.id!,
        ),
        idsOrdered(saved, (a, b) => 0),
      );
      final text = await ada.run(
        () => postsOf(ada).latest(author, const Limit.of(3)),
      );
      final ids = [for (final post in text) post.id];
      expect(ids.sublist(0, 2), unorderedEquals(ordered.sublist(0, 2)));
      expect(ids[2], ordered[2]);
    });

    test("row-level security: another user's feed is empty", () async {
      final (author, _) = await seed(ada, 3);
      final window = await bob.run(
        () =>
            postsOf(
              bob,
            ).findFirst3ByAuthorOrderByCreatedAtDesc(
              author,
              ScrollPosition.keyset(),
            ),
      );
      expect(window.isEmpty, isTrue);
      expect(window.hasNext, isFalse);
    });

    test('titles that hold the syntax of the REST API are keys like any '
        'other: every post once, in the order of the database', () async {
      final author = Stack.unique('author');
      final saved = await ada.run(
        () => postsOf(ada).saveAll([
          for (final (i, probe) in injectionProbes.indexed)
            Post(
              author: author,
              title: probe,
              createdAt: _start.add(Duration(minutes: i)),
            ),
        ]),
      );
      final ordered = await ada.run(() => postsOf(ada).byTitle(author));
      expect(
        await scrolled(
          ada,
          (p) => postsOf(ada).findFirst2ByAuthorOrderByTitle(author, p),
          (Post post) => post.id!,
        ),
        [for (final post in ordered) post.id],
      );
      expect(ordered, hasLength(saved.length));
    });
  });
}
