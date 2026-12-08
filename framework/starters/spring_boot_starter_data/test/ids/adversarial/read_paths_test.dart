// Adversarial tests of AfterConvert on the read paths the example does not
// reach: the @Query shapes on SQLite (a List, a Set, one, a Page, a Slice, a
// Stream, a scalar), a failure inside a @Query stream, @Procedure results,
// watch on the memory store. The operations come from a RepositoryFactory
// over the hand-written entities of ../../mapping/support.dart, with the
// callbacks and a publisher given in code.
import 'package:spring_boot_starter_data/spring_boot_starter_data.dart';
import 'package:test/test.dart';

import '../../mapping/support.dart';
import '../../repository/support/plain_store.dart';
import '../../schema/support.dart' show memorySource;

const _list = QueryMethod(
  'listAfter',
  Query('select * from books where year > :year order by id'),
  parameters: ['year'],
  element: ClassType<Book>(),
);
const _set = QueryMethod(
  'setAfter',
  Query('select * from books where year > :year order by id'),
  parameters: ['year'],
  shape: QueryShape.set,
  element: ClassType<Book>(),
);
const _one = QueryMethod(
  'one',
  Query('select * from books where id = :id'),
  parameters: ['id'],
  shape: QueryShape.single,
  element: ClassType<Book>(nullable: true),
);
const _page = QueryMethod(
  'pageAfter',
  Query('select * from books where year > :year order by id'),
  parameters: ['year', 'pageable'],
  pageable: 1,
  shape: QueryShape.page,
  element: ClassType<Book>(),
);
const _slice = QueryMethod(
  'sliceAfter',
  Query('select * from books where year > :year order by id'),
  parameters: ['year', 'pageable'],
  pageable: 1,
  shape: QueryShape.slice,
  element: ClassType<Book>(),
);
const _stream = QueryMethod(
  'streamAfter',
  Query('select * from books where year > :year order by id'),
  parameters: ['year'],
  shape: QueryShape.stream,
  element: ClassType<Book>(),
);
const _count = QueryMethod(
  'countAll',
  Query('select count(*) from books'),
  shape: QueryShape.single,
  element: ClassType<int>(),
);
const _titles = QueryMethod(
  'titles',
  Query('select title from books order by id'),
  element: ClassType<String>(),
);

const List<QueryMethod> _queries = [
  _list,
  _set,
  _one,
  _page,
  _slice,
  _stream,
  _count,
  _titles,
];

final class _Publisher implements ApplicationEventPublisher {
  final List<Object> published = [];
  Object? Function(Object event)? onEvent;

  @override
  void publishEvent<T extends Object>(T event) {
    published.add(event);
    onEvent?.call(event);
  }
}

final class _Boom implements Exception {
  @override
  String toString() => 'Boom';
}

void main() {
  setUpAll(() => SpringLog.handler = (_) {});

  group('@Query on SQLite', () {
    late RepositoryOperations<Book, int> books;
    late _Publisher publisher;
    late bool failing;

    setUp(() async {
      failing = false;
      publisher = _Publisher();
      final mapping = testContext();
      final db = await memorySource();
      await SchemaCreator(db).create([
        mapping.getRequiredPersistentEntity<Author>(),
        mapping.getRequiredPersistentEntity<Book>(),
      ]);
      final factory = RepositoryFactory(
        mappingContext: mapping,
        converter: EntityConverter(),
        jdbcDataSources: {RepositoryFactory.primaryDataSource: db},
        environment: StandardEnvironment(systemEnvironment: const {}),
        callbacks: EntityCallbacks.from([
          AfterConvertCallback<Book>(
            (book) => failing
                ? throw _Boom()
                : (book..title = book.title.toUpperCase()),
          ),
        ]),
        events: EntityLifecycleEventDelegate(() => publisher),
      );
      books = factory.operations<Book, int>(
        'Books',
        annotations: const [UseStore('jdbc')],
        queries: _queries,
      );
      await books.saveAll([
        for (final (title, year) in [
          ('dune', 1965),
          ('neuromancer', 1984),
          ('snow crash', 1992),
          ('cryptonomicon', 1999),
        ])
          Book(title: title, year: year),
      ]);
      publisher.published.clear();
    });

    int converted() =>
        publisher.published.whereType<AfterConvertEvent<Book>>().length;

    test('a List, a Set and one entity: converted, one event each', () async {
      final list = await books.query<List<Book>>(_list, [1980]);
      expect(list.map((b) => b.title), [
        'NEUROMANCER',
        'SNOW CRASH',
        'CRYPTONOMICON',
      ]);
      final set = await books.query<Set<Book>>(_set, [1990]);
      expect(set.map((b) => b.title), {'SNOW CRASH', 'CRYPTONOMICON'});
      expect((await books.query<Book?>(_one, [1]))!.title, 'DUNE');
      expect(await books.query<Book?>(_one, [99]), isNull);
      expect(converted(), 6);
    });

    test('a scalar and a column of strings are not entities: as they are, no '
        'event', () async {
      expect(await books.query<int>(_count, const []), 4);
      expect(await books.query<List<String>>(_titles, const []), [
        'dune',
        'neuromancer',
        'snow crash',
        'cryptonomicon',
      ]);
      expect(converted(), 0);
    });

    test('a stream: each row converted, one event each', () async {
      final titles = await books
          .queryStream<Book>(_stream, [1980])
          .map((b) => b.title)
          .toList();
      expect(titles, ['NEUROMANCER', 'SNOW CRASH', 'CRYPTONOMICON']);
      expect(converted(), 3);
    });

    test(
      'a Page of the entity: its content converted, one event each',
      () async {
        final page = await books.query<Page<Book>>(_page, [
          1960,
          PageRequest.of(0, 2),
        ]);
        expect(page.content.map((b) => b.title), ['DUNE', 'NEUROMANCER']);
        expect(page.totalElements, 4);
        expect(converted(), 2);
      },
    );

    test(
      'a Slice of the entity: its content converted, one event each',
      () async {
        final slice = await books.query<Slice<Book>>(_slice, [
          1960,
          PageRequest.of(1, 2),
        ]);
        expect(slice.content.map((b) => b.title), [
          'SNOW CRASH',
          'CRYPTONOMICON',
        ]);
        expect(converted(), 2);
      },
    );

    test(
      'a failing AfterConvertCallback in a @Query stream: the stream fails '
      'with the error itself',
      () async {
        failing = true;
        await expectLater(
          books.queryStream<Book>(_stream, [1980]).toList(),
          throwsA(isA<_Boom>()),
        );
      },
    );

    test(
      'a failing AfterConvertEvent listener in a @Query stream: the stream '
      'fails with the error itself',
      () async {
        publisher.onEvent = (event) =>
            event is AfterConvertEvent ? throw _Boom() : null;
        await expectLater(
          books.queryStream<Book>(_stream, [1980]).toList(),
          throwsA(isA<_Boom>()),
        );
      },
    );

    test('a failing AfterConvertCallback in a @Query Future: the error '
        'itself', () async {
      failing = true;
      await expectLater(
        books.query<List<Book>>(_list, [1980]),
        throwsA(isA<_Boom>()),
      );
    });
  });

  group('@Procedure', () {
    const byGenre = ProcedureMethod(
      'byGenre',
      Procedure('books_of'),
      parameters: ['genre'],
      element: ClassType<Book>(),
    );
    const streamed = ProcedureMethod(
      'streamed',
      Procedure('books_of'),
      parameters: ['genre'],
      shape: QueryShape.stream,
      element: ClassType<Book>(),
    );

    test(
      'the entities a function returns are converted, as every aggregate '
      'read',
      () async {
        final publisher = _Publisher();
        final converter = EntityConverter();
        final store = FunctionStore(
          InMemoryDataStore(converter: converter),
          onCall: (_, _) => [
            {
              'id': 7,
              'title': 'dune',
              'year': 1965,
              'genre': 'science',
              'price': 9,
              'available': 1,
              'version': 2,
            },
          ],
        );
        final books =
            RepositoryFactory(
              mappingContext: testContext(),
              converter: converter,
              stores: [store],
              callbacks: EntityCallbacks.from([
                AfterConvertCallback<Book>(
                  (book) => book..title = book.title.toUpperCase(),
                ),
              ]),
              events: EntityLifecycleEventDelegate(() => publisher),
            ).operations<Book, int>(
              'Books',
              annotations: [UseStore(store.name)],
              functions: const [byGenre, streamed],
            );
        final found = await books.procedure<List<Book>>(byGenre, [
          Genre.science,
        ]);
        expect(found.single.title, 'DUNE');
        final streamedTitles = await books
            .procedureStream<Book>(streamed, [Genre.science])
            .map((b) => b.title)
            .toList();
        expect(streamedTitles, ['DUNE']);
        expect(
          publisher.published.whereType<AfterConvertEvent<Book>>(),
          hasLength(2),
        );
      },
    );
  });

  group('watch on the memory store', () {
    test('every list emitted is converted', () async {
      final converter = EntityConverter();
      final books = RepositoryFactory(
        mappingContext: testContext(),
        converter: converter,
        callbacks: EntityCallbacks.from([
          AfterConvertCallback<Book>(
            (book) => book..title = book.title.toUpperCase(),
          ),
        ]),
      ).operations<Book, int>('Books');
      const everything = PartTree('watchAllBy', []);
      await books.save(Book(title: 'dune', year: 1965));
      final emitted = <List<String>>[];
      final subscription = books
          .watch(everything, const [])
          .listen((rows) => emitted.add([for (final b in rows) b.title]));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await books.save(Book(title: 'emma', year: 1815));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await subscription.cancel();
      expect(emitted.first, ['DUNE']);
      expect(emitted.last, unorderedEquals(['DUNE', 'EMMA']));
    });
  });
}
