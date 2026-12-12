import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../mapping/support.dart';
import 'support/plain_store.dart';

// Methods with a store's own query annotation (one that carries
// @QueryAnnotation): the generated class gives a StoreQueryMethod for each
// and calls operations.storeQuery / storeQueryStream; the store runs the
// text with the arguments by the names of the parameters, and the rows are
// read as the rows of a @Query are.

/// The query annotation of the test's store; [expressions] are the SpEL
/// of its `:#{...}` places.
class DocQuery {
  const DocQuery(this.text, {this.expressions = const []});

  final String text;

  final List<String> expressions;
}

/// A store with a query language of its own: [DocQuery].
class DocStore extends PlainStore implements StoreQueryDataStore {
  DocStore(super.inner, {super.name = 'docs', this.problems = const []});

  /// What the store finds wrong with every method.
  final List<String> problems;

  /// The rows of a run; default: no row.
  List<Map<String, Object?>> Function(Map<String, Object?> arguments)? onRun;

  /// The runs made: the text and the arguments by name.
  final runs = <(String, Map<String, Object?>)>[];

  /// The values of the expressions of each run.
  final values = <List<Object?>>[];

  /// The window of each run.
  final windows = <StoreQueryWindow?>[];

  /// The arguments of each count, and what it answers.
  final counts = <Map<String, Object?>>[];
  int total = 0;

  @override
  bool runsStoreQuery(StoreQueryMethod method) => method.annotation is DocQuery;

  @override
  List<String> storeQueryProblems(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  ) => [for (final problem in problems) '$where: $problem'];

  @override
  List<String> storeQueryExpressions(StoreQueryMethod method) =>
      (method.annotation as DocQuery).expressions;

  @override
  Future<List<Map<String, Object?>>> runStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
    StoreQueryWindow? window,
  }) async {
    runs.add(((method.annotation as DocQuery).text, arguments));
    values.add(expressions);
    windows.add(window);
    return onRun?.call(arguments) ?? const [];
  }

  @override
  Future<int> countStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
  }) async {
    counts.add(arguments);
    return total;
  }
}

/// A [DocStore] whose queries scroll: every text has the order and the
/// size of [scroll].
class _ScrollingDocStore extends DocStore
    implements ScrollingStoreQueryDataStore {
  _ScrollingDocStore(super.inner, this.scroll);

  final StoreQueryScroll scroll;

  @override
  StoreQueryScroll storeQueryScroll(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
  }) => scroll;
}

const _bookRow = <String, Object?>{
  'id': 7,
  'title': 'Dune',
  'year': 1965,
  'genre': 'science',
  'price': 9,
  'available': 1,
  'version': 2,
};

const _byGenre = StoreQueryMethod(
  'byGenre',
  DocQuery('genre = :genre and year > :year'),
  store: 'docs',
  annotationName: 'DocQuery',
  parameters: ['genre', 'year'],
  element: ClassType<Book>(),
);
const _total = StoreQueryMethod(
  'total',
  DocQuery('count'),
  store: 'docs',
  annotationName: 'DocQuery',
  shape: QueryShape.single,
  element: ClassType<int>(),
);
const _titles = StoreQueryMethod(
  'titles',
  DocQuery('titles'),
  store: 'docs',
  annotationName: 'DocQuery',
  shape: QueryShape.set,
  element: ClassType<String>(),
);
const _streamed = StoreQueryMethod(
  'streamed',
  DocQuery('all'),
  store: 'docs',
  annotationName: 'DocQuery',
  shape: QueryShape.stream,
  element: ClassType<Book>(),
);
const List<StoreQueryMethod> _all = [_byGenre, _total, _titles, _streamed];

const _after = StoreQueryMethod(
  'after',
  DocQuery(
    'year > :#{#year + 1} and :#{#entityName} and :#{#methodName}',
    expressions: ['#year + 1', '#entityName', '#methodName'],
  ),
  store: 'docs',
  annotationName: 'DocQuery',
  parameters: ['year'],
  element: ClassType<Book>(),
);

Object? _doubled(SpelInput input) =>
    '${input.variables['entityName']}:${(input.arguments[0]! as int) * 2}';

const _compiled = StoreQueryMethod(
  'compiled',
  DocQuery(
    'year > :#{#year * 2} and :#{#p0}',
    expressions: ['#year * 2', '#p0'],
  ),
  store: 'docs',
  annotationName: 'DocQuery',
  parameters: ['year'],
  element: ClassType<Book>(),
  expressions: [_doubled, null],
);

void main() {
  late EntityConverter converter;
  late DocStore store;

  setUpAll(() => SpringLog.level = SpringLogLevel.off);
  setUp(() {
    converter = EntityConverter();
    store = DocStore(InMemoryDataStore(converter: converter));
  });

  RepositoryOperations<Book, int> create(
    DataStore store, {
    List<StoreQueryMethod> queries = _all,
  }) =>
      RepositoryFactory(
        mappingContext: testContext(),
        converter: converter,
        stores: [store],
      ).operations<Book, int>(
        'Books',
        annotations: [UseStore(store.name)],
        storeQueries: queries,
      );

  Matcher invalid(List<String> reasons) => throwsA(
    isA<StateError>().having(
      (e) => e.message,
      'message',
      allOf([
        startsWith('Invalid repository Books:'),
        for (final reason in reasons) contains(reason),
      ]),
    ),
  );

  test('the store gets the arguments by the names of the parameters; rows '
      'of the entity are read by the entity converter', () async {
    store.onRun = (_) => [
      _bookRow,
      {..._bookRow, 'id': 8, 'title': 'Emma'},
    ];
    final books = create(store);
    final found = await books.storeQuery<List<Book>>(_byGenre, [
      Genre.science,
      1960,
    ]);
    expect(found, isA<List<Book>>());
    expect([for (final book in found) book.title], ['Dune', 'Emma']);
    expect(found.first.genre, Genre.science);
    final (text, arguments) = store.runs.single;
    expect(text, 'genre = :genre and year > :year');
    expect(arguments, {'genre': Genre.science, 'year': 1960});
  });

  test('a single value from the single column, a Set of a simple '
      'type', () async {
    final books = create(store);
    store.onRun = (_) => [
      {'count': 3},
    ];
    expect(await books.storeQuery<int>(_total, const []), 3);
    store.onRun = (_) => [
      {'title': 'Dune'},
      {'title': 'Dune'},
      {'title': 'Emma'},
    ];
    expect(await books.storeQuery<Set<String>>(_titles, const []), {
      'Dune',
      'Emma',
    });
  });

  test('a stream runs when it is listened to', () async {
    store.onRun = (_) => [_bookRow];
    final books = create(store);
    final stream = books.storeQueryStream<Book>(_streamed, const []);
    expect(store.runs, isEmpty);
    expect([for (final book in await stream.toList()) book.id], [7]);
    expect(store.runs, hasLength(1));
  });

  test('a store error in a stream is a DataAccessException', () async {
    store.onRun = (_) => throw const FormatException('no such field');
    final books = create(store);
    await expectLater(
      books.storeQueryStream<Book>(_streamed, const []).toList(),
      throwsA(isA<DataAccessException>()),
    );
  });

  group('expressions', () {
    test('the starter interprets an expression the build left: the '
        'arguments by name, #entityName and #methodName', () async {
      final books = create(store, queries: const [_after]);
      await books.storeQuery<List<Book>>(_after, [1960]);
      expect(store.values.single, [1961, 'books', 'after']);
      expect(store.runs.single.$2, {'year': 1960});
    });

    test('a compiled expression is called with the arguments and the '
        'context; the others are interpreted', () async {
      final books = create(store, queries: const [_compiled]);
      await books.storeQuery<List<Book>>(_compiled, [1960]);
      expect(store.values.single, ['books:3920', 1960]);
    });

    test('an expression that fails is an InvalidDataAccessApiUsageException '
        'naming it', () async {
      const failing = StoreQueryMethod(
        'failing',
        DocQuery('year > :#{#year.nope()}', expressions: ['#year.nope()']),
        store: 'docs',
        annotationName: 'DocQuery',
        parameters: ['year'],
        element: ClassType<Book>(),
      );
      final books = create(store, queries: const [failing]);
      await expectLater(
        books.storeQuery<List<Book>>(failing, ['x']),
        throwsA(
          isA<InvalidDataAccessApiUsageException>().having(
            (e) => e.message,
            'message',
            contains('Books.failing: the expression :#{#year.nope()} failed'),
          ),
        ),
      );
      expect(store.runs, isEmpty);
    });

    test('an expression that does not parse, and compiled ones that do not '
        'match the places, are problems of the repository', () {
      expect(
        () => create(
          store,
          queries: const [
            StoreQueryMethod(
              'broken',
              DocQuery('x = :#{#year +}', expressions: ['#year +']),
              store: 'docs',
              annotationName: 'DocQuery',
              parameters: ['year'],
              element: ClassType<Book>(),
            ),
            StoreQueryMethod(
              'counted',
              DocQuery('x = :#{#year}', expressions: ['#year']),
              store: 'docs',
              annotationName: 'DocQuery',
              parameters: ['year'],
              element: ClassType<Book>(),
              expressions: [_doubled, _doubled],
            ),
          ],
        ),
        invalid([
          'Books.broken: the expression :#{#year +} is invalid',
          'Books.counted: the method has 2 compiled expression(s) for 1',
        ]),
      );
    });
  });

  group('problems of the repository', () {
    test('a repository on a store that does not run the annotation', () {
      expect(
        () => create(PlainStore(store.inner)),
        invalid([
          'Books.byGenre: @DocQuery is a query of the docs store',
          'and Books is on the rest store',
          "@UseStore('docs')",
          'Books.total: @DocQuery',
        ]),
      );
    });

    test('a Page, and what the store finds wrong', () {
      expect(
        () => create(
          DocStore(store.inner, problems: ['names :nope']),
          queries: const [
            _total,
            StoreQueryMethod(
              'paged',
              DocQuery('all'),
              store: 'docs',
              annotationName: 'DocQuery',
              shape: QueryShape.page,
              element: ClassType<Book>(),
            ),
          ],
        ),
        invalid([
          'Books.total: names :nope',
          'Books.paged: @DocQuery returns a page without a Pageable parameter',
        ]),
      );
    });

    test('a Pageable that names no parameter', () {
      expect(
        () => create(
          store,
          queries: const [
            StoreQueryMethod(
              'misnamed',
              DocQuery('all'),
              store: 'docs',
              annotationName: 'DocQuery',
              parameters: ['page'],
              shape: QueryShape.page,
              element: ClassType<Book>(),
              pageable: 'pageable',
            ),
          ],
        ),
        invalid([
          "Books.misnamed: the Pageable parameter 'pageable' is no parameter",
        ]),
      );
    });
  });

  group('a Pageable parameter', () {
    const paged = StoreQueryMethod(
      'paged',
      DocQuery('genre = :genre'),
      store: 'docs',
      annotationName: 'DocQuery',
      parameters: ['genre', 'page'],
      shape: QueryShape.page,
      element: ClassType<Book>(),
      pageable: 'page',
    );
    const sliced = StoreQueryMethod(
      'sliced',
      DocQuery('genre = :genre'),
      store: 'docs',
      annotationName: 'DocQuery',
      parameters: ['genre', 'page'],
      shape: QueryShape.slice,
      element: ClassType<Book>(),
      pageable: 'page',
    );
    const listed = StoreQueryMethod(
      'listed',
      DocQuery('genre = :genre'),
      store: 'docs',
      annotationName: 'DocQuery',
      parameters: ['genre', 'page'],
      element: ClassType<Book>(),
      pageable: 'page',
    );
    List<Map<String, Object?>> rows(int count) => [
      for (var i = 0; i < count; i++) {..._bookRow, 'id': i + 1},
    ];

    test('a Page: the window of the Pageable, and the count of the query '
        'without it', () async {
      store
        ..onRun = ((_) => rows(2))
        ..total = 7;
      final books = create(store, queries: const [paged]);
      final page = await books.storeQuery<Page<Book>>(paged, [
        Genre.science,
        PageRequest.of(1, 2, Sort.by(['title'])),
      ]);
      expect(page, isA<Page<Book>>());
      expect(page.totalElements, 7);
      expect([for (final book in page.content) book.id], [1, 2]);
      final window = store.windows.single!;
      expect(window.offset, 2);
      expect(window.limit, 2);
      expect(window.sort, Sort.by(['title']));
      expect(store.counts.single['genre'], Genre.science);
    });

    test('an unpaged Page counts what it read', () async {
      store.onRun = (_) => rows(3);
      final books = create(store, queries: const [paged]);
      final page = await books.storeQuery<Page<Book>>(paged, [
        Genre.science,
        const Pageable.unpaged(),
      ]);
      expect(page.totalElements, 3);
      expect(store.counts, isEmpty);
      expect(store.windows.single!.limit, isNull);
    });

    test('a Slice reads one row more to know whether another '
        'follows', () async {
      store.onRun = (_) => rows(3);
      final books = create(store, queries: const [sliced]);
      final slice = await books.storeQuery<Slice<Book>>(sliced, [
        Genre.science,
        PageRequest.of(0, 2),
      ]);
      expect(slice.hasNext, isTrue);
      expect(slice.content, hasLength(2));
      expect(store.windows.single!.limit, 3);
      store.onRun = (_) => rows(1);
      final last = await books.storeQuery<Slice<Book>>(sliced, [
        Genre.science,
        PageRequest.of(1, 2),
      ]);
      expect(last.hasNext, isFalse);
      expect(store.windows.last!.offset, 2);
      expect(store.counts, isEmpty);
    });

    test('a List gets the window; a null Pageable reads unpaged', () async {
      store.onRun = (_) => rows(1);
      final books = create(store, queries: const [listed]);
      await books.storeQuery<List<Book>>(listed, [
        Genre.science,
        PageRequest.of(3, 5),
      ]);
      expect(store.windows.single!.offset, 15);
      await books.storeQuery<List<Book>>(listed, [Genre.science, null]);
      expect(store.windows.last!.limit, isNull);
    });

    test('a method without one gives the store no window', () async {
      final books = create(store);
      await books.storeQuery<List<Book>>(_byGenre, [Genre.science, 1960]);
      expect(store.windows.single, isNull);
    });
  });

  group('a ScrollPosition parameter', () {
    const feed = StoreQueryMethod(
      'feed',
      DocQuery('genre = :genre order by title limit 2'),
      store: 'docs',
      annotationName: 'DocQuery',
      parameters: ['genre', 'position'],
      shape: QueryShape.window,
      element: ClassType<Book>(),
      scrollPosition: 'position',
    );
    List<Map<String, Object?>> rows(List<String> titles) => [
      for (final (i, title) in titles.indexed)
        {..._bookRow, 'id': i + 1, 'title': title},
    ];

    test('the store gives the order and the size of its text; the window '
        'reads one row more, with the id as the last key', () async {
      final scrolling = _ScrollingDocStore(
        store.inner,
        StoreQueryScroll(sort: Sort.by(['title']), size: 2),
      )..onRun = ((_) => rows(['a', 'b', 'c']));
      final books = create(scrolling, queries: const [feed]);
      final first = await books.storeQuery<Window<Book>>(feed, [
        Genre.science,
        ScrollPosition.keyset(),
      ]);
      expect([for (final book in first) book.title], ['a', 'b']);
      expect(first.hasNext, isTrue);
      expect(
        first.positionAt(1),
        ScrollPosition.forward(const {'title': 'b', 'id': 2}),
      );
      final window = scrolling.windows.single!;
      expect(window.limit, 3);
      expect(window.offset, 0);
      expect(window.keyset, isNull);
      expect(window.sort.orders.map((o) => o.property), ['title', 'id']);
      expect([for (final key in window.keys) key.name], ['title', 'id']);
      expect(scrolling.runs.single.$2['genre'], Genre.science);

      scrolling.onRun = (_) => rows(['c']);
      final next = await books.storeQuery<Window<Book>>(feed, [
        Genre.science,
        first.positionAt(1),
      ]);
      expect(next.hasNext, isFalse);
      expect(scrolling.windows.last!.keyset!.values, ['b', 2]);
    });

    test('backward: the order reversed, the rows given back in the '
        "query's order; offset: from the item after", () async {
      final scrolling = _ScrollingDocStore(
        store.inner,
        StoreQueryScroll(sort: Sort.by(['title']), size: 2),
      )..onRun = ((_) => rows(['d', 'c']));
      final books = create(scrolling, queries: const [feed]);
      final back = await books.storeQuery<Window<Book>>(feed, [
        Genre.science,
        ScrollPosition.backward(const {'title': 'e', 'id': 9}),
      ]);
      expect([for (final book in back) book.title], ['c', 'd']);
      final read = scrolling.windows.single!;
      expect(read.sort.orders.map((o) => o.direction), [
        Direction.desc,
        Direction.desc,
      ]);
      expect(read.keyset!.values, ['e', 9]);
      await books.storeQuery<Window<Book>>(feed, [
        Genre.science,
        ScrollPosition.offset(4),
      ]);
      expect(scrolling.windows.last!.offset, 5);
      expect(scrolling.windows.last!.keyset, isNull);
    });

    test("a Window by a Pageable: the page's offset, size and sort; an "
        'unpaged one is refused; a Limit reaches the store as an '
        'argument', () async {
      const paged = StoreQueryMethod(
        'paged',
        DocQuery('genre = :genre'),
        store: 'docs',
        annotationName: 'DocQuery',
        parameters: ['genre', 'page'],
        shape: QueryShape.window,
        element: ClassType<Book>(),
        pageable: 'page',
      );
      const capped = StoreQueryMethod(
        'capped',
        DocQuery('genre = :genre'),
        store: 'docs',
        annotationName: 'DocQuery',
        parameters: ['genre', 'cap'],
        element: ClassType<Book>(),
        limit: 'cap',
      );
      final scrolling = _ScrollingDocStore(
        store.inner,
        StoreQueryScroll(sort: Sort.by(['year']), size: 9),
      )..onRun = ((_) => rows(['c', 'd']));
      final books = create(scrolling, queries: const [paged, capped]);
      final window = await books.storeQuery<Window<Book>>(paged, [
        Genre.science,
        PageRequest.of(1, 2, Sort.by(['title'])),
      ]);
      expect([for (final book in window) book.title], ['c', 'd']);
      expect(window.hasNext, isFalse);
      expect(window.positionAt(0), ScrollPosition.offset(2));
      final read = scrolling.windows.single!;
      expect(read.offset, 2);
      expect(read.limit, 3);
      expect(read.sort.orders.map((o) => o.property), ['title', 'id']);
      await expectLater(
        books.storeQuery<Window<Book>>(paged, [
          Genre.science,
          const Pageable.unpaged(),
        ]),
        throwsA(isA<InvalidDataAccessApiUsageException>()),
      );
      await books.storeQuery<List<Book>>(capped, [
        Genre.science,
        const Limit.of(5),
      ]);
      expect(scrolling.runs.last.$2['cap'], const Limit.of(5));
    });

    test('a null position is refused', () async {
      final scrolling = _ScrollingDocStore(
        store.inner,
        StoreQueryScroll(sort: Sort.by(['title'])),
      );
      final books = create(scrolling, queries: const [feed]);
      await expectLater(
        books.storeQuery<Window<Book>>(feed, [Genre.science, null]),
        throwsA(isA<InvalidDataAccessApiUsageException>()),
      );
    });

    test('a store that cannot scroll, a Window without a position or a '
        'Pageable, a position for a List, a Limit beside a Pageable or '
        'that is no parameter: one report', () {
      expect(
        () => create(
          store,
          queries: const [
            feed,
            StoreQueryMethod(
              'unplaced',
              DocQuery('all'),
              store: 'docs',
              annotationName: 'DocQuery',
              shape: QueryShape.window,
              element: ClassType<Book>(),
            ),
            StoreQueryMethod(
              'listed',
              DocQuery('all'),
              store: 'docs',
              annotationName: 'DocQuery',
              parameters: ['position', 'page'],
              element: ClassType<Book>(),
              scrollPosition: 'position',
              pageable: 'page',
            ),
            StoreQueryMethod(
              'capped',
              DocQuery('all'),
              store: 'docs',
              annotationName: 'DocQuery',
              parameters: ['page'],
              element: ClassType<Book>(),
              pageable: 'page',
              limit: 'cap',
            ),
          ],
        ),
        invalid([
          'Books.feed: the docs store cannot scroll the rows of its queries',
          'a Window without a ScrollPosition or a Pageable parameter',
          "Books.listed: the ScrollPosition parameter 'position' scrolls",
          "Books.capped: the Limit parameter 'cap' is no parameter",
          "Books.capped: the Limit 'cap' and the Pageable 'page' both cut",
        ]),
      );
    });
  });

  test('the parts of the query reach the store with it', () async {
    const updated = StoreQueryMethod(
      'updated',
      DocQuery('genre = :genre'),
      store: 'docs',
      annotationName: 'DocQuery',
      parameters: ['genre'],
      shape: QueryShape.single,
      element: ClassType<int>(),
      parts: [DocQuery('set available = 0')],
    );
    StoreQueryMethod? seen;
    store.onRun = (_) => [
      {'count': 2},
    ];
    final books = create(
      _RecordingStore(store, (method) => seen = method),
      queries: const [updated],
    );
    expect(await books.storeQuery<int>(updated, [Genre.science]), 2);
    expect((seen!.parts.single as DocQuery).text, 'set available = 0');
  });
}

// [DocStore] that tells [onMethod] each method it runs.
class _RecordingStore extends DocStore {
  _RecordingStore(DocStore store, this.onMethod) : super(store.inner) {
    onRun = store.onRun;
  }

  final void Function(StoreQueryMethod method) onMethod;

  @override
  Future<List<Map<String, Object?>>> runStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments, {
    List<Object?> expressions = const [],
    StoreQueryWindow? window,
  }) {
    onMethod(method);
    return super.runStoreQuery(
      method,
      entity,
      arguments,
      expressions: expressions,
      window: window,
    );
  }
}
