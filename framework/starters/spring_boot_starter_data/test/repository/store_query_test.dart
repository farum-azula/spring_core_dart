import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../mapping/support.dart';
import 'support/plain_store.dart';

// Methods with a store's own query annotation (one that carries
// @QueryAnnotation): the generated class gives a StoreQueryMethod for each
// and calls operations.storeQuery / storeQueryStream; the store runs the
// text with the arguments by the names of the parameters, and the rows are
// read as the rows of a @Query are.

/// The query annotation of the test's store.
class DocQuery {
  const DocQuery(this.text);

  final String text;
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

  @override
  bool runsStoreQuery(StoreQueryMethod method) => method.annotation is DocQuery;

  @override
  List<String> storeQueryProblems(
    String where,
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
  ) => [for (final problem in problems) '$where: $problem'];

  @override
  Future<List<Map<String, Object?>>> runStoreQuery(
    StoreQueryMethod method,
    PersistentEntity<Object> entity,
    Map<String, Object?> arguments,
  ) async {
    runs.add(((method.annotation as DocQuery).text, arguments));
    return onRun?.call(arguments) ?? const [];
  }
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
          'Books.paged: @DocQuery cannot return a page',
        ]),
      );
    });
  });
}
