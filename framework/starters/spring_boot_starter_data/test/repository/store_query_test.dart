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
  }) async {
    runs.add(((method.annotation as DocQuery).text, arguments));
    values.add(expressions);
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

Object? _doubled(List<Object?> arguments, QueryExpressionContext context) =>
    '${context.entityName}:${(arguments[0]! as int) * 2}';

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
          'Books.paged: @DocQuery cannot return a page',
        ]),
      );
    });
  });
}
