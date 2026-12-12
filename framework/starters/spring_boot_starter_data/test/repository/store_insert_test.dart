import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../mapping/support.dart';
import 'store_query_test.dart' show DocQuery, DocStore;

// Store queries that insert (StoreQueryMethod.inserts, from a query
// annotation marked @QueryAnnotation(inserts: true)): the repository puts
// each aggregate given through the steps of an insert, the store writes
// them in one request and answers the rows it wrote, and only those get
// the AfterSave event and callbacks. What the method returns of them is
// decided by its type.

const _insertAll = StoreQueryMethod(
  'insertAll',
  DocQuery('insert'),
  store: 'docs',
  annotationName: 'DocQuery',
  parameters: ['books'],
  element: ClassType<Book>(),
  inserts: 'books',
);
const _insertAllCounted = StoreQueryMethod(
  'insertAllCounted',
  DocQuery('insert'),
  store: 'docs',
  annotationName: 'DocQuery',
  parameters: ['books'],
  shape: QueryShape.single,
  element: ClassType<int>(),
  inserts: 'books',
);
const _insertAllQuietly = StoreQueryMethod(
  'insertAllQuietly',
  DocQuery('insert'),
  store: 'docs',
  annotationName: 'DocQuery',
  parameters: ['books'],
  shape: QueryShape.single,
  inserts: 'books',
);
const _insertOne = StoreQueryMethod(
  'insertOne',
  DocQuery('insert'),
  store: 'docs',
  annotationName: 'DocQuery',
  parameters: ['book'],
  shape: QueryShape.single,
  element: ClassType<Book>(nullable: true),
  inserts: 'book',
);
const _insertedAny = StoreQueryMethod(
  'insertedAny',
  DocQuery('insert'),
  store: 'docs',
  annotationName: 'DocQuery',
  parameters: ['book'],
  shape: QueryShape.single,
  element: ClassType<bool>(),
  inserts: 'book',
);
const List<StoreQueryMethod> _inserting = [
  _insertAll,
  _insertAllCounted,
  _insertAllQuietly,
  _insertOne,
  _insertedAny,
];

/// The auditor of the inserts.
final class _Importer implements AuditorAware<Object> {
  const _Importer();

  @override
  String getCurrentAuditor() => 'importer';
}

/// Records the events of the aggregates.
final class _Events implements ApplicationEventPublisher {
  final log = <String>[];

  @override
  void publishEvent<T extends Object>(T event) {
    if (event case final RelationalEvent<Object> relational) {
      log.add(
        '${'${relational.runtimeType}'.split('<').first} '
        '${(relational.entity as Book?)?.title}',
      );
    }
  }
}

void main() {
  late EntityConverter converter;
  late DocStore store;
  late _Events events;
  late List<String> log;

  setUpAll(() => SpringLog.level = SpringLogLevel.off);
  setUp(() {
    converter = EntityConverter();
    store = DocStore(InMemoryDataStore(converter: converter));
    events = _Events();
    log = [];
  });

  RepositoryOperations<Book, int> create({
    List<StoreQueryMethod> queries = _inserting,
    List<EntityCallback<Object>> callbacks = const [],
  }) =>
      RepositoryFactory(
        mappingContext: testContext(),
        converter: converter,
        stores: [store],
        auditing: AuditingHandler(
          converter: converter,
          auditorAware: const _Importer(),
        ),
        callbacks: EntityCallbacks.from(callbacks),
        events: EntityLifecycleEventDelegate(() => events),
      ).operations<Book, int>(
        'Books',
        annotations: [UseStore(store.name)],
        storeQueries: queries,
      );

  // The store writes the books whose title does not start with "old" (those
  // are already there), each as the row of a book with an id.
  void writesNew() {
    store.onRun = (arguments) {
      final given = arguments.values.single;
      final books = given is Book ? [given] : given! as List<Book>;
      return [
        for (final (index, book) in books.indexed)
          if (!book.title.startsWith('old'))
            {
              ...converter.write(
                testContext().getRequiredPersistentEntity<Book>(),
                book,
              ),
              'id': index + 1,
            },
      ];
    };
  }

  final callbacks = <EntityCallback<Object>>[
    BeforeConvertCallback<Book>((book) {
      log.add('BeforeConvert ${book.title}');
      return book;
    }),
    BeforeSaveCallback<Book>((book) {
      log.add('BeforeSave ${book.title}');
      return book..price = 1;
    }),
    AfterSaveCallback<Book>((book) {
      log.add('AfterSave ${book.title}');
      return book..note = 'saved';
    }),
  ];

  test('every aggregate given goes through the steps before the write, '
      'the store gets them all at once, and only those it wrote get the '
      'AfterSave event and callbacks', () async {
    writesNew();
    final books = create(callbacks: callbacks);
    final written = await books.storeQuery<List<Book>>(_insertAll, [
      [Book(title: 'Dune'), Book(title: 'old Emma'), Book(title: 'Ubik')],
    ]);
    expect(written, isA<List<Book>>());
    expect([for (final book in written) book.title], ['Dune', 'Ubik']);
    expect([for (final book in written) book.id], [1, 3]);
    expect([for (final book in written) book.note], ['saved', 'saved']);
    expect(log, [
      'BeforeConvert Dune',
      'BeforeSave Dune',
      'BeforeConvert old Emma',
      'BeforeSave old Emma',
      'BeforeConvert Ubik',
      'BeforeSave Ubik',
      'AfterSave Dune',
      'AfterSave Ubik',
    ]);
    expect(events.log, [
      'BeforeConvertEvent Dune',
      'BeforeSaveEvent Dune',
      'BeforeConvertEvent old Emma',
      'BeforeSaveEvent old Emma',
      'BeforeConvertEvent Ubik',
      'BeforeSaveEvent Ubik',
      'AfterSaveEvent Dune',
      'AfterSaveEvent Ubik',
    ]);
    // The store got the aggregates as the steps left them: audited as
    // created, with the BeforeSave callback's change.
    final sent = store.runs.single.$2['books']! as List<Book>;
    expect(sent, hasLength(3));
    expect([for (final book in sent) book.price], [1, 1, 1]);
    expect([for (final book in sent) book.createdBy], everyElement('importer'));
    expect([for (final book in sent) book.createdAt], everyElement(isNotNull));
  });

  test('the result follows the type: the number written, nothing, the one '
      'written or null, whether it was written', () async {
    writesNew();
    final books = create();
    expect(
      await books.storeQuery<int>(_insertAllCounted, [
        [Book(title: 'Dune'), Book(title: 'old Emma')],
      ]),
      1,
    );
    await books.storeQuery<void>(_insertAllQuietly, [
      {Book(title: 'Dune')},
    ]);
    expect(
      (await books.storeQuery<Book?>(_insertOne, [Book(title: 'Dune')]))?.id,
      1,
    );
    expect(
      await books.storeQuery<Book?>(_insertOne, [Book(title: 'old Dune')]),
      isNull,
    );
    expect(
      await books.storeQuery<bool>(_insertedAny, [Book(title: 'Dune')]),
      isTrue,
    );
    expect(
      await books.storeQuery<bool>(_insertedAny, [Book(title: 'old Dune')]),
      isFalse,
    );
    // One aggregate reaches the store as it is, not in a list.
    expect(store.runs.last.$2['book'], isA<Book>());
    expect(store.runs, hasLength(6));
  });

  test('no aggregate is no request, and no step', () async {
    writesNew();
    final books = create(callbacks: callbacks);
    expect(
      await books.storeQuery<List<Book>>(_insertAll, [<Book>[]]),
      isEmpty,
    );
    expect(
      await books.storeQuery<int>(_insertAllCounted, [<Book>[]]),
      0,
    );
    await books.storeQuery<void>(_insertAllQuietly, [<Book>[]]);
    expect(store.runs, isEmpty);
    expect(log, isEmpty);
    expect(events.log, isEmpty);
  });

  test('what is neither an aggregate nor an Iterable of them is refused '
      'before any step', () async {
    final books = create(callbacks: callbacks);
    await expectLater(
      books.storeQuery<List<Book>>(_insertAll, ['Dune']),
      throwsA(
        isA<InvalidDataAccessApiUsageException>().having(
          (e) => e.message,
          'message',
          'Books.insertAll: books is a String, not a Book or an Iterable of '
              'them',
        ),
      ),
    );
    await expectLater(
      books.storeQuery<List<Book>>(_insertAll, [
        [Book(title: 'Dune'), null],
      ]),
      throwsA(
        isA<InvalidDataAccessApiUsageException>().having(
          (e) => e.message,
          'message',
          'Books.insertAll: books holds null, not a Book',
        ),
      ),
    );
    expect(store.runs, isEmpty);
    expect(log, isEmpty);
  });

  test('what the store throws reaches the caller as it is', () async {
    store.onRun = (_) => throw DuplicateKeyException('duplicate key');
    final books = create();
    await expectLater(
      books.storeQuery<List<Book>>(_insertAll, [
        [Book(title: 'Dune')],
      ]),
      throwsA(isA<DuplicateKeyException>()),
    );
  });

  test('a method that inserts and returns what it cannot, names no '
      'parameter or takes a Pageable is a problem of the repository', () {
    expect(
      () => create(
        queries: const [
          StoreQueryMethod(
            'asSet',
            DocQuery('insert'),
            store: 'docs',
            annotationName: 'DocQuery',
            parameters: ['books'],
            shape: QueryShape.set,
            element: ClassType<Book>(),
            inserts: 'books',
          ),
          StoreQueryMethod(
            'notNull',
            DocQuery('insert'),
            store: 'docs',
            annotationName: 'DocQuery',
            parameters: ['book'],
            shape: QueryShape.single,
            element: ClassType<Book>(),
            inserts: 'book',
          ),
          StoreQueryMethod(
            'titles',
            DocQuery('insert'),
            store: 'docs',
            annotationName: 'DocQuery',
            parameters: ['books'],
            element: ClassType<String>(),
            inserts: 'books',
          ),
          StoreQueryMethod(
            'misnamed',
            DocQuery('insert'),
            store: 'docs',
            annotationName: 'DocQuery',
            parameters: ['books'],
            inserts: 'rows',
            shape: QueryShape.single,
          ),
          StoreQueryMethod(
            'paged',
            DocQuery('insert'),
            store: 'docs',
            annotationName: 'DocQuery',
            parameters: ['books', 'page'],
            inserts: 'books',
            shape: QueryShape.single,
            pageable: 'page',
          ),
        ],
      ),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          allOf([
            contains(
              'Books.asSet: @DocQuery inserts, and returns Future<void> '
              '(nothing), Future<List<Book>> (the rows written), '
              'Future<Book?> (the row written, null when it was not), '
              'Future<int> (how many were written) or Future<bool> '
              '(whether any was)',
            ),
            contains('Books.notNull: @DocQuery inserts, and returns'),
            contains('Books.titles: @DocQuery inserts, and returns'),
            contains(
              "Books.misnamed: @DocQuery inserts the parameter 'rows', which "
              'is no parameter of the method (its parameters: books)',
            ),
            contains(
              "Books.paged: @DocQuery inserts and takes no Pageable ('page')",
            ),
          ]),
        ),
      ),
    );
  });
}
